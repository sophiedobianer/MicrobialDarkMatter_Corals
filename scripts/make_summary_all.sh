#!/bin/bash
# Builds one table with read-pair counts for every sample in every study under the preprocessed folder.
#   ./make_summary_all.sh [OUTFILE]      (default: ~/thesis/preprocessed_summary_all.tsv)
# Columns: study, sample, pairs_in, pairs_kept, pct_kept
# - Studies trimmed with cutadapt: counts come from <study>/logs/summary.tsv
# - Studies without those logs (e.g. DS008: primers already removed, files linked): read pairs are counted
#   directly from the R1 files, and pairs_in = pairs_kept (100%).
ROOT=${ROOT:-$HOME/thesis/preprocessed}
OUT=${1:-$HOME/thesis/preprocessed_summary_all.tsv}
TMP="$OUT.tmp"
shopt -s nullglob
printf 'study\tsample\tpairs_in\tpairs_kept\tpct_kept\n' > "$TMP"
for d in "$ROOT"/*/; do
  d=${d%/}
  s=$(basename "$d")
  if [[ -s "$d/logs/summary.tsv" ]]; then
    awk -F'\t' -v s="$s" 'NR>1{print s"\t"$1"\t"$2"\t"$3"\t"($2>0?100*$3/$2:0)}' "$d/logs/summary.tsv" >> "$TMP"
  else
    echo "no logs for $s, counting reads directly" >&2
    for f in "$d"/*_1.fastq.gz "$d"/*_R1.fastq.gz "$d"/*_1.fastq "$d"/*_R1.fastq; do
      b=$(basename "$f")
      sample=${b%%_1.fastq*}; sample=${sample%%_R1.fastq*}
      n=$(zcat -f "$f" | awk 'END{print NR/4}')
      printf '%s\t%s\t%s\t%s\t100\n' "$s" "$sample" "$n" "$n" >> "$TMP"
    done
  fi
done
# keep the header, drop duplicate (study, sample) rows if a sample was ever logged twice
awk -F'\t' 'NR==1 || !seen[$1,$2]++' "$TMP" > "$OUT" && rm -f "$TMP"
echo "wrote $OUT: $(($(wc -l < "$OUT")-1)) samples in $(awk -F'\t' 'NR>1{print $1}' "$OUT" | sort -u | wc -l) studies"
