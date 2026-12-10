#!/bin/bash
# Usage: ./submit_by_primerset.sh studies_by_primerset.tsv [set1 set2 ...]
# Submits one array job per primer set (one array task per study). Default: all sets.
# Test first with:  ./submit_by_primerset.sh studies_by_primerset.tsv set3 1-1
set -euo pipefail
TSV=$(realpath "$1"); shift || true
mkdir -p slurm_logs
if [[ $# -ge 2 && "${@: -1}" =~ ^[0-9]+(-[0-9]+)?$ ]]; then RANGE="${@: -1}"; sets=("${@:1:$#-1}"); else RANGE=""; sets=("$@"); fi
[[ ${#sets[@]} -gt 0 ]] || mapfile -t sets < <(tr -d '\r' < "$TSV" | awk -F'\t' 'NR>1{print $1}' | sort -u)
for s in "${sets[@]}"; do
  n=$(tr -d '\r' < "$TSV" | awk -F'\t' -v s="$s" 'NR>1 && $1==s' | wc -l)
  arr=${RANGE:-1-$n}
  echo "$s: $n studies -> array $arr"
  sbatch --array="${arr}%10" --export=ALL,TSV="$TSV",SET="$s" --job-name="prep_$s" "$(dirname "$0")/preprocess_study.sbatch"
done
