#!/bin/bash
#SBATCH --job-name=its2_prep
#SBATCH --cpus-per-task=4
#SBATCH --mem=4G
#SBATCH --time=02:00:00
#SBATCH --output=slurm_logs/%x_%A_%a.out
#
# One array task = one study. Submit through submit_by_primerset.sh (it sets SET and the array range).
# Removes the fwd/rev primers (and anything 5' of them) with cutadapt, plus read-through of the
# opposite primer at the 3' end. No merging: that is left to DADA2.
# Output mirrors the raw_data layout, one folder per study, and keeps the original file names/suffixes.
#
# Needs cutadapt, from the conda env its2_prep (conda create -n its2_prep -c bioconda -c conda-forge cutadapt)
source "$HOME/miniforge3/etc/profile.d/conda.sh"
conda activate its2_prep
set -euo pipefail

TSV=${TSV:?set TSV to studies_by_primerset.tsv}
SET=${SET:?set SET, e.g. set1}
OUTROOT=${OUTROOT:-$HOME/thesis/preprocessed}
MIN_LEN=${MIN_LEN:-50}          # drop reads shorter than this after primer removal
THREADS=${SLURM_CPUS_PER_TASK:-4}
N=${SLURM_ARRAY_TASK_ID:?run as an array job}

revcomp() { echo "$1" | rev | tr 'ACGTRYKMBDHVWSN' 'TGCAYRMKVHDBWSN'; }

line=$(tr -d '\r' < "$TSV" | awk -F'\t' -v s="$SET" -v n="$N" 'NR>1 && $1==s {i++; if(i==n){print; exit}}')
[[ -n "$line" ]] || { echo "No row $N in $SET"; exit 1; }
IFS=$'\t' read -r pset study dir fwd rev r1s r2s <<< "$line"

fwd_rc=$(revcomp "$fwd"); rev_rc=$(revcomp "$rev")
out="$OUTROOT/$study"
mkdir -p "$out/logs"
summary="$out/logs/summary.tsv"
[[ -s "$summary" ]] || printf 'sample\tpairs_in\tpairs_after_primer_removal\n' > "$summary"

echo "[$(date)] $study ($pset) fwd=$fwd rev=$rev"
shopt -s nullglob
nfail=0
rm -f "$out/logs/failed_samples.txt"
files=("$dir"/*"$r1s")
(( ${#files[@]} > 0 )) || { echo "No files matching *$r1s in $dir"; exit 1; }

for r1 in "${files[@]}"; do
  sample=$(basename "$r1" "$r1s")
  r2="$dir/${sample}${r2s}"
  [[ -f "$r2" ]] || { echo "WARNING: missing R2 for $sample, skipping"; continue; }
  # output is always gzipped, even if the input was plain .fastq
  o1="$out/${sample}${r1s}"; o2="$out/${sample}${r2s}"
  [[ "$o1" == *.gz ]] || o1="$o1.gz"; [[ "$o2" == *.gz ]] || o2="$o2.gz"
  [[ -s "$o1" && -s "$o2" ]] && { echo "skip $sample (done)"; continue; }

  # --match-read-wildcards: N calls in reads (common at the start of R2) match any base instead of counting as mismatches
  # linked adapters: primer at 5' (required) ... reverse complement of the other primer at 3' (optional, read-through)
  if ! cutadapt -j "$THREADS" -e 0.1 -O 10 --match-read-wildcards \
    -g "${fwd};required...${rev_rc};optional" \
    -G "${rev};required...${fwd_rc};optional" \
    --discard-untrimmed -m "$MIN_LEN" \
    -o "$o1.tmp.gz" -p "$o2.tmp.gz" "$r1" "$r2" > "$out/logs/${sample}.cutadapt.log" 2> "$out/logs/${sample}.cutadapt.err"; then
    echo "FAILED: $sample (see $out/logs/${sample}.cutadapt.err)"
    rm -f "$o1.tmp.gz" "$o2.tmp.gz"
    echo "$sample" >> "$out/logs/failed_samples.txt"
    nfail=$((nfail+1))
    continue
  fi
  mv "$o1.tmp.gz" "$o1"; mv "$o2.tmp.gz" "$o2"

  pin=$(awk '/Total read pairs processed/{gsub(",","",$NF); print $NF}' "$out/logs/${sample}.cutadapt.log")
  pout=$(awk '/Pairs written \(passing filters\)/{gsub(",","",$5); print $5}' "$out/logs/${sample}.cutadapt.log")
  printf '%s\t%s\t%s\n' "$sample" "$pin" "$pout" >> "$summary"
done
echo "[$(date)] done $study ($nfail failed samples)"
(( nfail == 0 )) || exit 1
