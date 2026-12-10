#!/bin/bash
# Usage: ./check_inputs.sh studies_by_primerset.tsv [set1 set2 ...]
# Before running the real jobs: for every study, checks that files matching the R1 suffix exist,
# that each has its R2 partner, and that gzipped files are intact (gzip -t). Prints only problems.
# Takes a while on big data; run it as a job if needed:  sbatch --wrap="./check_inputs.sh studies_by_primerset.tsv"
TSV=$1; shift || true
want=" $* "
tr -d '\r' < "$TSV" | tail -n +2 | while IFS=$'\t' read -r pset study dir fwd rev r1s r2s; do
  [[ "$want" == "  " || "$want" == *" $pset "* ]] || continue
  shopt -s nullglob; files=("$dir"/*"$r1s")
  if (( ${#files[@]} == 0 )); then echo "NO FILES   $study: nothing matches *$r1s in $dir  (found: $(ls "$dir" | head -2 | tr '\n' ' '))"; continue; fi
  for r1 in "${files[@]}"; do
    s=$(basename "$r1" "$r1s"); r2="$dir/$s$r2s"
    [[ -f "$r2" ]] || echo "MISSING R2 $study: $s"
    for f in "$r1" "$r2"; do
      [[ "$f" == *.gz && -f "$f" ]] && ! gzip -t "$f" 2>/dev/null && echo "BAD GZIP   $study: $f"
    done
  done
done
echo "check finished"
