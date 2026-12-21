#!/bin/bash
set -euo pipefail
version=$(cat VERSION)
archive="Yuanyin-$version-macOS-universal.zip"
(cd dist && shasum -a 256 -c "$archive.sha256")
work=$(mktemp -d build/check.XXXXXXXX)
unzip -q "dist/$archive" -d "$work"
bash Tests/BundleTests.sh "$work/Yuanyin.app"
if find "$work" -type l | grep -q .; then exit 1; fi
find "$work" -type f | sed "s|^$work/||" | LC_ALL=C sort > "$work.files"
diff -u Tests/PackageFiles.txt "$work.files"
echo 'PASS archive allowlist, checksum and extracted app'
