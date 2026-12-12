#!/bin/bash
set -euo pipefail
cd /data
mkdir -p model
pip install --no-cache-dir --disable-pip-version-check --only-binary=:all: --target=/data/libs --no-deps --require-hashes -r /app/requirements.txt
base=https://huggingface.co/OpenVINO/whisper-small-int8-ov/resolve/5b831719e093f86e1970be663e524fe001489f9b
while read -r hash file; do
  curl --fail --silent --show-error --location --retry 3 --max-time 180 "$base/$(basename "$file")" -o "$file"
done < /app/model.sha256
sha256sum -c /app/model.sha256
