#!/bin/bash
set -euo pipefail
mkdir -p /data/cohere/model
cd /data/cohere

# Rebuild in a clean directory when the pinned wheels or Python runtime change.
key=$({ python3 -VV; uname -m; cat /app/requirements.txt; } | sha256sum | cut -d' ' -f1)
check_libs() {
  PYTHONPATH="$PWD/$1:${PYTHONPATH:-}" python3 -B -c 'import numpy, sherpa_onnx, webrtcvad, wyoming'
}

if [[ ! -f libs/.installed ]] || [[ $(<libs/.installed) != "$key" ]] ||
   ! check_libs libs; then
  rm -rf -- libs.next
  pip install --no-cache-dir --disable-pip-version-check --only-binary=:all: \
    --target="$PWD/libs.next" --no-deps --require-hashes -r /app/requirements.txt
  check_libs libs.next
  echo "$key" > libs.next/.installed
  rm -rf -- libs
  mv libs.next libs
else
  echo "Reusing Python dependencies"
fi

base=https://huggingface.co/Sporer/sherpa-onnx-cohere-transcribe-2.0-nano-int8/resolve/9bff1a1247b6d156ed361deecbebbc644faeba79
while read -r hash file; do
  if [[ -f "$file" ]] && echo "$hash  $file" | sha256sum --check --status; then
    echo "Reusing $file"
    continue
  fi
  curl --fail --silent --show-error --location --retry 3 --max-time 180 "$base/$(basename "$file")" -o "$file.part"
  echo "$hash  $file.part" | sha256sum --check
  mv "$file.part" "$file"
done < /app/model.sha256
