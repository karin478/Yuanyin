#!/bin/bash
set -euo pipefail
version=$(cat VERSION)
bash scripts/check-tag.sh "v$version"
for invalid in 'nightly' 'v1.0.1-beta' 'v1.0.0/../' 'v0.0.0' 'v9.9.9' 'v1.0.0; exit' ''; do
  if bash scripts/check-tag.sh "$invalid" 2>/dev/null; then exit 1; fi
done
echo 'PASS release tag allowlist and version match'
