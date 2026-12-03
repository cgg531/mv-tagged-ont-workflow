#!/usr/bin/env bash
# Verify that the move table survived, and report mapping quality.
#
# Usage: 04_verify.sh <chrN.mv.bam> [chrom]
#
# The single most important check is the mv retention rate. If it is zero,
# the tag was lost somewhere upstream - almost always because minimap2 was
# given a BAM instead of a FASTQ produced with `samtools fastq -T mv`.
set -u

BAM=${1:?usage: $0 <chrN.mv.bam> [chrom]}
CHROM=${2:-chr20}

if [ ! -f "$BAM" ]; then
  echo "missing: $BAM" >&2
  exit 1
fi

TOTAL=$(samtools view -c "$BAM")
SAMPLE=$(( TOTAL < 5000 ? TOTAL : 5000 ))

echo "records            : $TOTAL"
echo -n "mv retention       : "
samtools view "$BAM" | head -n "$SAMPLE" | tr '\t' '\n' | grep -c '^mv:' \
  | awk -v n="$SAMPLE" '{printf "%d/%d (%.1f%%)\n", $1, n, 100*$1/n}'

echo -n "mean base quality  : "
samtools stats "$BAM" | awk -F'\t' '/^SN.*average quality/ {print "Q"$3}'

echo -n "mean depth         : "
samtools depth -a "$BAM" | awk '{s+=$3; n++; if($3>0) c++}
  END {printf "%.2fx (%.1f%% covered)\n", s/n, 100*c/n}'

echo -n "MAPQ >= 20         : "
samtools view "$BAM" | awk '{n++; if($5>=20) g++}
  END {printf "%.1f%%\n", 100*g/n}'

echo
echo "Reference interval sanity check (first record):"
samtools view "$BAM" | head -1 | cut -f3,4 | awk '{print "  "$1":"$2}'
