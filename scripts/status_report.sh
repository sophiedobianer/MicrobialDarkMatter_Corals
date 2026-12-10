#!/bin/bash
# Usage: ./status_report.sh studies_by_primerset.tsv [OUTROOT]
# Writes status_report.tsv with one row per study and prints a count per status. Takes seconds (no files are read, only counted).
#   DONE                  every input pair has an output pair, no failed samples, >=50% of read pairs kept
#   DONE_LOW_RETENTION    same, but <50% of read pairs kept (check why: dimers, wrong marker, wrong primers)
#   INCOMPLETE            fewer output pairs than input pairs and no failure recorded (job still running, or died)
#   FAILED_SAMPLES        some samples failed (listed in <study>/logs/failed_samples.txt)
#   NOT_STARTED           no output yet
TSV=${1:?studies_by_primerset.tsv}; OUTROOT=${2:-$HOME/thesis/preprocessed}
OUT=status_report.tsv
printf 'primer_set\tstudy\tinput_pairs\toutput_pairs\tfailed_samples\tpairs_in\tpairs_kept\tpct_kept\tstatus\n' > "$OUT"
tr -d '\r' < "$TSV" | tail -n +2 | while IFS=$'\t' read -r pset study dir fwd rev r1s r2s; do
  shopt -s nullglob
  nin=0; for r1 in "$dir"/*"$r1s"; do s=$(basename "$r1" "$r1s"); [[ -f "$dir/$s$r2s" ]] && nin=$((nin+1)); done
  o1=$r1s; [[ "$o1" == *.gz ]] || o1="$o1.gz"
  o="$OUTROOT/$study"; nout=0; nfail=0; pin=0; pk=0; pct="NA"
  if [[ -d "$o" ]]; then
    outs=("$o"/*"$o1"); nout=${#outs[@]}
    [[ -s "$o/logs/failed_samples.txt" ]] && nfail=$(wc -l < "$o/logs/failed_samples.txt")
    if [[ -s "$o/logs/summary.tsv" ]]; then
      read pin pk < <(awk -F'\t' 'NR>1{a+=$2;b+=$3} END{print a+0, b+0}' "$o/logs/summary.tsv")
      (( pin > 0 )) && pct=$(awk -v a="$pin" -v b="$pk" 'BEGIN{printf "%.1f", 100*b/a}')
    fi
  fi
  if   [[ ! -d "$o" || ( $nout -eq 0 && $nfail -eq 0 ) ]]; then st=NOT_STARTED
  elif (( nfail > 0 )); then st=FAILED_SAMPLES
  elif (( nout < nin )); then st=INCOMPLETE
  elif [[ "$pct" != "NA" ]] && awk -v p="$pct" 'BEGIN{exit !(p<50)}'; then st=DONE_LOW_RETENTION
  else st=DONE; fi
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$pset" "$study" "$nin" "$nout" "$nfail" "$pin" "$pk" "$pct" "$st" >> "$OUT"
done
echo "Status counts:"; tail -n +2 "$OUT" | cut -f9 | sort | uniq -c | sort -rn
echo; echo "Full table: $OUT   (view with: column -t -s\$'\\t' $OUT | less -S)"
