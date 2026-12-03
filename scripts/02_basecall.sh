#!/usr/bin/env bash
# Basecall POD5 with move tables emitted as the mv tag.
#
# Usage: 02_basecall.sh <pod5_dir> <model_outdir> <bam_outdir> [model_name]
#
# Long jobs on some managed platforms are killed when the SSH session ends.
# If that applies to you, run this inside screen/tmux:
#   screen -dmS bc bash 02_basecall.sh pod5 models bam
set -u

POD5=${1:?usage: $0 <pod5_dir> <model_outdir> <bam_outdir> [model_name]}
MODELS=${2:?usage: $0 <pod5_dir> <model_outdir> <bam_outdir> [model_name]}
BAMOUT=${3:?usage: $0 <pod5_dir> <model_outdir> <bam_outdir> [model_name]}
MODEL=${4:-dna_r10.4.1_e8.2_400bps_sup@v5.0.0}

mkdir -p "$MODELS" "$BAMOUT"

# Model download needs outbound access to cdn.oxfordnanoportal.com.
# If your network blocks it, fetch the model elsewhere and copy the
# directory into $MODELS/<model_name>/.
if [ ! -f "$MODELS/$MODEL/config.toml" ]; then
  echo "downloading model $MODEL"
  dorado download --model "$MODEL" --models-directory "$MODELS"
fi

echo "basecalling $(date +%H:%M:%S)"
# --emit-moves is the whole point: it writes the mv:B:c tag.
dorado basecaller "$MODELS/$MODEL" "$POD5" \
  --emit-moves \
  -o "$BAMOUT"
echo "done $(date +%H:%M:%S)"

# dorado writes a nested directory structure derived from the run metadata.
find "$BAMOUT" -name '*.bam' -exec ls -lh {} \;
