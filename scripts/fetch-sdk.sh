#!/usr/bin/env bash
# FitCloudKit (MIT litsenziyali rasmiy SDK) ning faqat kerakli qismini yuklab oladi.
# Kod aynan shu commit sarlavhalariga moslab yozilgan, shuning uchun versiya qat'iy belgilangan.
set -euo pipefail

SDK_REPO="https://github.com/htangsmart/FitCloudPro-SDK-iOS.git"
SDK_COMMIT="${SDK_COMMIT:-b43c3aaaf48b0fa5d7c759d521bc41b297cb2248}"
DEST="Vendor/FitCloudKit"
TMP=".sdk-tmp"

if [ -d "$DEST/FitCloudKit.xcframework" ] && [ -d "$DEST/FitCloudKit.bundle" ]; then
  echo "FitCloudKit allaqachon yuklangan: $DEST"
  exit 0
fi

rm -rf "$TMP"
mkdir -p "$TMP"
git -C "$TMP" init -q
git -C "$TMP" remote add origin "$SDK_REPO"
git -C "$TMP" sparse-checkout set --no-cone \
  /LICENSE \
  /FitCloudKit/FitCloudKit.xcframework/ \
  /FitCloudKit/FitCloudKit.bundle/
git -C "$TMP" fetch -q --depth 1 --filter=blob:none origin "$SDK_COMMIT"
git -C "$TMP" checkout -q FETCH_HEAD

mkdir -p "$DEST"
cp -R "$TMP/FitCloudKit/FitCloudKit.xcframework" "$DEST/"
cp -R "$TMP/FitCloudKit/FitCloudKit.bundle" "$DEST/"
cp "$TMP/LICENSE" "$DEST/LICENSE"
rm -rf "$TMP"

echo "FitCloudKit yuklandi ($SDK_COMMIT):"
du -sh "$DEST"/*
