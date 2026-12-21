#!/bin/bash
set -euo pipefail
version=$(cat VERSION)
if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ || "${1:-}" != "v$version" ]]; then
  echo 'The release tag must be vMAJOR.MINOR.PATCH and match VERSION.' >&2
  exit 1
fi
