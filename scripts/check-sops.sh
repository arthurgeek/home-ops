#!/usr/bin/env bash
set -euo pipefail

# Read the index so an encrypted working copy cannot hide staged plaintext.
git diff --cached --diff-filter=ACMR --name-only -z -- '*.sops.yaml' '*.sops.yml' |
    {
        status=0
        while IFS= read -r -d '' file; do
            if [[ "$file" == .sops.yaml ]]; then continue; fi

            if ! git show ":$file" | yq -o=json '.' | jq -es --arg file "$file" '
                def encrypted: if type == "string" then test("^ENC\\[AES256_GCM,.+\\]$") else false end;
                length > 0 and all(.[];
                    (.sops.mac | encrypted) and
                    (if $file | startswith("talos/") then del(.sops)
                     else [.data, .stringData] end |
                     [.. | scalars | select(. != null)] |
                     length > 0 and all(.[]; encrypted))
                )' >/dev/null; then
                printf 'Expected SOPS-encrypted values in staged file: %s\n' "$file" >&2
                status=1
            fi
        done
        exit "$status"
    }
