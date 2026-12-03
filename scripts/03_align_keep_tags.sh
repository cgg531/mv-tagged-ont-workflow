#!/usr/bin/env bash
# Align basecalled reads to a full reference while preserving the mv tag,
# keeping one chromosome.
#
# Usage: 03_align_keep_tags.sh <bam_dir> <ref.fa> <out_dir> [chrom] [threads]
#
# Three things matter here:
#   1. `samtools fastq -T mv`  - moves the tag into the FASTQ comment field
#   2. `minimap2 -y`           - copies that comment into the SAM output
#   3. the full reference      - a single-chromosome reference forces off-target
#                                reads onto it; MAPQ collapses and alignments lie
set -u

BAMDIR=${1:?usage: $0 <bam_dir> <ref.fa> <out_dir> [chrom] [threads]}
REF=${2:?usage: $0 <bam_dir> <ref.fa> <out_dir> [chrom] [threads]}
OUT=${3:?usage: $0 <bam_dir> <ref.fa> <out_dir> [chrom] [threads]}
CHROM=${4:-chr20}
THREADS=${5:-16}

mkdir -p "$OUT"
samtools faidx "$REF"


find "$BAMDIR" -name '*.bam' -print0 | xargs -0 -I{} echo {} > "$OUT/.bamlist"

echo "aligning $(date +%H:%M:%S)"
cat "$OUT/.bamlist" | while read -r b; do
  samtools fastq -T mv "$b" 2>/dev/null
done \
| minimap2 -ax map-ont -y -I 4G -t "$THREADS" --secondary=no "$REF" - 2>/dev/null \
| awk -v c="$CHROM" 'BEGIN{FS="\t"}
    /^@SQ/ { if ($2=="SN:"c) print; next }
    /^@/   { print; next }
    (int($2/2048)%2==1) { next }   # supplementary
    (int($2/256)%2==1)  { next }   # secondary
    (int($2/4)%2==1)    { next }   # unmapped
    $3==c { print }' \
| samtools sort -@ 8 -m 2G -o "$OUT/$CHROM.mv.bam" -

samtools index "$OUT/$CHROM.mv.bam"
echo "done $(date +%H:%M:%S)"
echo "output: $OUT/$CHROM.mv.bam"
