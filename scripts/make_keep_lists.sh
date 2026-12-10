#!/bin/bash
# Usage: ./make_keep_lists.sh [MIN_PAIRS] [SUMMARY_TSV] [OUTDIR]
# Writes one text file per study listing the samples with at least MIN_PAIRS read pairs after primer removal.
# Studies with no sample above the cutoff get no file. Use these lists to choose the input files for DADA2.
MIN=${1:-1000}
SUM=${2:-$HOME/thesis/preprocessed_summary_all.tsv}
OUTDIR=${3:-keep_lists}
rm -rf "$OUTDIR"; mkdir -p "$OUTDIR"
awk -F'\t' -v c="$MIN" -v d="$OUTDIR" 'NR>1 && $4>=c {print $2 > (d "/" $1 ".txt")}' "$SUM"
echo "min pairs $MIN: $(ls "$OUTDIR" | wc -l) studies, $(cat "$OUTDIR"/*.txt | wc -l) samples kept"
