#!/bin/bash
#SBATCH --job-name=its2_ends
#SBATCH --cpus-per-task=4
#SBATCH --mem=4G
#SBATCH --time=02:00:00
#SBATCH --output=slurm_logs/%x_%j.out
#
# For studies whose reads do NOT start with the primers but END with the reverse complement of
# the opposite primer (read-through), e.g. DS029.1 / DS029.2.
# Trims only those 3' ends:  R1 ends with revcomp(fwd primer), R2 ends with revcomp(rev primer).
# That means R1 holds the reverse-strand read and R2 the forward-strand read, so the OUTPUT FILES ARE SWAPPED:
#   <sample>_1  = trimmed R2 (forward strand)     <sample>_2  = trimmed R1 (reverse strand)
# so that DADA2 can treat _1 as forward and _2 as reverse in the usual way. No merging here.
#
# Run one study at a time:
#   sbatch --export=ALL,TSV=studies_by_primerset.tsv,STUDY=DS029.1 preprocess_ends_only.sbatch
source "$HOME/miniforge3/etc/profile.d/conda.sh"
conda activate its2_prep
set -euo pipefail

TSV=${TSV:?set TSV to studies_by_primerset.tsv}
STUDY=${STUDY:?set STUDY, e.g. DS029.1}
OUTROOT=${OUTROOT:-$HOME/thesis/preprocessed}
MIN_LEN=${MIN_LEN:-50}
THREADS=${SLURM_CPUS_PER_TASK:-4}

revcomp() { echo "$1" | rev | tr 'ACGTRYKMBDHVWSN' 'TGCAYRMKVHDBWSN'; }

# study names in the table start with the id, e.g. "DS029.1_Manullang2020_..."; match "DS029.1_"
line=$(tr -d '\r' < "$TSV" | awk -F'\t' -v s="${STUDY}_" 'NR>1 && index($2,s)==1 {print; exit}')
[[ -n "$line" ]] || { echo "No study starting with ${STUDY}_ in $TSV"; exit 1; }
IFS=$'\t' read -r pset study dir fwd rev r1s r2s <<< "$line"

fwd_rc=$(revcomp "$fwd"); rev_rc=$(revcomp "$rev")
out="$OUTROOT/$study"
mkdir -p "$out/logs"
summary="$out/logs/summary.tsv"
[[ -s "$summary" ]] || printf 'sample\tpairs_in\tpairs_after_primer_removal\n' > "$summary"

echo "[$(date)] $study ($pset): trimming 3' read-through  R1:-a $fwd_rc   R2:-A $rev_rc   (outputs swapped)"
shopt -s nullglob
nfail=0
rm -f "$out/logs/failed_samples.txt"
files=("$dir"/*"$r1s")
(( ${#files[@]} > 0 )) || { echo "No files matching *$r1s in $dir"; exit 1; }

for r1 in "${files[@]}"; do
  sample=$(basename "$r1" "$r1s")
  r2="$dir/${sample}${r2s}"
  [[ -f "$r2" ]] || { echo "WARNING: missing R2 for $sample, skipping"; continue; }
  # swapped, always gzipped:  forward-strand reads (input R2) -> _1 name,  reverse-strand reads (input R1) -> _2 name
  fwd_out="$out/${sample}${r1s}"; rev_out="$out/${sample}${r2s}"
  [[ "$fwd_out" == *.gz ]] || fwd_out="$fwd_out.gz"; [[ "$rev_out" == *.gz ]] || rev_out="$rev_out.gz"
  [[ -s "$fwd_out" && -s "$rev_out" ]] && { echo "skip $sample (done)"; continue; }

  # -o gets the trimmed R1 (reverse strand) -> rev_out ; -p gets the trimmed R2 (forward strand) -> fwd_out
  if ! cutadapt -j "$THREADS" -e 0.1 -O 10 --match-read-wildcards \
    -a "$fwd_rc" -A "$rev_rc" -m "$MIN_LEN" \
    -o "$rev_out.tmp.gz" -p "$fwd_out.tmp.gz" "$r1" "$r2" > "$out/logs/${sample}.cutadapt.log" 2> "$out/logs/${sample}.cutadapt.err"; then
    echo "FAILED: $sample (see $out/logs/${sample}.cutadapt.err)"
    rm -f "$rev_out.tmp.gz" "$fwd_out.tmp.gz"
    echo "$sample" >> "$out/logs/failed_samples.txt"
    nfail=$((nfail+1))
    continue
  fi
  mv "$rev_out.tmp.gz" "$rev_out"; mv "$fwd_out.tmp.gz" "$fwd_out"

  pin=$(awk '/Total read pairs processed/{gsub(",","",$NF); print $NF}' "$out/logs/${sample}.cutadapt.log")
  pout=$(awk '/Pairs written \(passing filters\)/{gsub(",","",$5); print $5}' "$out/logs/${sample}.cutadapt.log")
  printf '%s\t%s\t%s\n' "$sample" "$pin" "$pout" >> "$summary"
done
echo "[$(date)] done $study ($nfail failed samples)"
(( nfail == 0 )) || exit 1
