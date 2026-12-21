#!/bin/bash
set -euo pipefail
version=$(cat VERSION)
bash scripts/check-tag.sh "v$version"
mkdir -p dist
name="Yuanyin-$version-macOS-universal.zip"
# Create a new archive from an explicit allowlist. Never update a stale ZIP in place.
stage=$(mktemp -d build/package.XXXXXXXX)
while IFS= read -r path; do
  [[ -f "build/$path" && ! -L "build/$path" ]] || exit 1
done < Tests/PackageFiles.txt
(cd build && zip -q -X "../$stage/$name" -@ < ../Tests/PackageFiles.txt)
mv "$stage/$name" "dist/$name"
rmdir "$stage"
(cd dist && shasum -a 256 "$name" > "$name.sha256")
bash Tests/PackageTests.sh
