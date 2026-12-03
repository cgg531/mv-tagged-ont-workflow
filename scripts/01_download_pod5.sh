#!/usr/bin/env bash
# Download a subset of POD5 files in parallel, with resume.
#
# Usage: 01_download_pod5.sh <manifest.txt> <outdir> [parallel]
#
# manifest.txt: one S3 key per line, e.g.
#   giab_2025.01/flowcells/HG002/PAW70337/pod5/PAW70337_..._0.pod5
#
# Note: manifests written on Windows may have CRLF line endings. This script
# strips them; without that every URL ends in \r and every request 404s.
set -u

MANIFEST=${1:?usage: $0 <manifest.txt> <outdir> [parallel]}
OUT=${2:?usage: $0 <manifest.txt> <outdir> [parallel]}
PAR=${3:-4}
BASE="https://ont-open-data.s3.amazonaws.com/"

mkdir -p "$OUT"

dl_one() {
  key="${1%$'\r'}"
  f=$(basename "$key")
  wget -c --tries=50 --timeout=60 --waitretry=15 -P "$OUT" "$BASE$key" >/dev/null 2>&1
  printf '%s rc=%d size=%s file=%s\n' "$(date +%H:%M:%S)" "$?" \
    "$(stat -c%s "$OUT/$f" 2>/dev/null || echo 0)" "$f"
}
export -f dl_one
export OUT BASE

tr -d '\r' < "$MANIFEST" | grep -v '^$' \
  | xargs -P "$PAR" -I{} bash -c 'dl_one "$@"' _ {}

echo "downloaded: $(du -sb "$OUT" | cut -f1) bytes in $(ls "$OUT" | wc -l) files"
