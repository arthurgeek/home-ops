#!/bin/bash
set -euo pipefail
cd /data
mkdir -p model

# Rebuild in a clean directory when the pinned wheels or Python runtime change.
key=$({ python3 -VV; uname -m; cat /app/requirements.txt; } | sha256sum | cut -d' ' -f1)
check_libs() {
  PYTHONPATH="/data/$1:${PYTHONPATH:-}" python3 -B -c 'import openvino_genai, openvino_tokenizers, webrtcvad, wyoming'
}

if [[ ! -f libs/.installed ]] || [[ $(<libs/.installed) != "$key" ]] ||
   ! check_libs libs; then
  rm -rf -- libs.next
  pip install --no-cache-dir --disable-pip-version-check --only-binary=:all: \
    --target=/data/libs.next --no-deps --require-hashes -r /app/requirements.txt
  check_libs libs.next
  echo "$key" > libs.next/.installed
  rm -rf -- libs
  mv libs.next libs
else
  echo "Reusing Python dependencies"
fi

base=https://huggingface.co/OpenVINO/whisper-small-int8-ov/resolve/5b831719e093f86e1970be663e524fe001489f9b
while read -r hash file; do
  if [[ -f "$file" ]] && echo "$hash  $file" | sha256sum --check --status; then
    echo "Reusing $file"
    continue
  fi
  curl --fail --silent --show-error --location --retry 3 --max-time 180 "$base/$(basename "$file")" -o "$file.part"
  echo "$hash  $file.part" | sha256sum --check
  mv "$file.part" "$file"
done < /app/model.sha256
