#!/bin/bash
# Re-download broken ENA fastq files from scratch (never resumes, so no half-written or HTML-polluted files).
# Usage:
#   ./redownload_ena.sh <study_dir> --bad                 # every *.fastq.gz in the folder that fails gzip -t
#   ./redownload_ena.sh <study_dir> FILE1 [FILE2 ...]     # specific file names
# Uses <study_dir>/ena_metadata.tsv (column fastq_ftp) if present, otherwise builds the ENA URL from the accession.
# Downloads one file at a time with a pause in between (parallel downloads are one cause of "403 Forbidden").
dir=${1:?study dir}; shift
meta="$dir/ena_metadata.tsv"
col=""
[[ -f "$meta" ]] && col=$(head -1 "$meta" | tr -d '\r' | tr '\t' '\n' | grep -n -x fastq_ftp | cut -d: -f1)

if [[ "${1:-}" == "--bad" ]]; then
  mapfile -t names < <(for f in "$dir"/*.fastq.gz; do gzip -t "$f" 2>/dev/null || basename "$f"; done)
else
  names=("$@")
fi
echo "${#names[@]} file(s) to download"

url_for() {  # $1 = file name
  local name=$1 u=""
  if [[ -n "$col" ]]; then
    u=$(tail -n +2 "$meta" | tr -d '\r' | cut -f"$col" | tr ';' '\n' | grep "/$name\$" | head -1)
  fi
  if [[ -z "$u" ]]; then   # build from accession: ftp.sra.ebi.ac.uk/vol1/fastq/<first 6>/<subdir>/<acc>/<file>
    local acc=${name%%_*}; local n=${#acc}; local sub=""
    case $n in 9) sub="";; 10) sub="/00${acc: -1}";; 11) sub="/0${acc: -2}";; 12) sub="/${acc: -3}";; esac
    u="ftp.sra.ebi.ac.uk/vol1/fastq/${acc:0:6}${sub}/${acc}/${name}"
  fi
  echo "$u"
}

ok=0; fail=0
for name in "${names[@]}"; do
  u=$(url_for "$name")
  done_one=0
  for try in 1 2 3; do
    for scheme in ftp https; do
      rm -f "$dir/$name.part"
      if wget -q -O "$dir/$name.part" "$scheme://$u" && gzip -t "$dir/$name.part" 2>/dev/null; then
        mv "$dir/$name.part" "$dir/$name"; echo "OK    $name"; done_one=1; break 2
      fi
    done
    echo "retry $try for $name"; sleep 15
  done
  rm -f "$dir/$name.part"
  if (( done_one )); then ok=$((ok+1)); else echo "FAILED $name  (url: $u)"; fail=$((fail+1)); fi
  sleep 3
done
echo "downloaded OK: $ok, failed: $fail"
