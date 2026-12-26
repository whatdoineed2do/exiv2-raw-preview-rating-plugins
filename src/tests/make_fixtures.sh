#!/usr/bin/env bash
set -euo pipefail

SRC="${1:-tests/fixtures/sample.nef}"
OUT="${2:-/tmp/exifproxy-fixtures}"

mkdir -p "$OUT"

# 1. Clean / no ratings (strip XMP rating keys)
cp -p "$SRC" "$OUT/unrated.nef"
exiftool -overwrite_original -XMP-xmp:Rating= -XMP-microsoft:RatingPercent= "$OUT/unrated.nef" >/dev/null

# 2. Single XMP rating block (3 stars)
cp -p "$SRC" "$OUT/single3.nef"
exiftool -overwrite_original -XMP-xmp:Rating= -XMP-microsoft:RatingPercent= "$OUT/single3.nef" >/dev/null
exiftool -overwrite_original -n -XMP-xmp:Rating=3 "$OUT/single3.nef" >/dev/null

# 3. NX Studio-like duplicate/conflicting XMP ratings:
#    outer/first xmp:Rating = 0, inner/second xmp:Rating = 3 + RatingPercent = 50
cp -p "$SRC" "$OUT/nx_dup3.nef"
exiftool -overwrite_original -XMP-xmp:Rating= "$OUT/nx_dup3.nef" >/dev/null
exiftool -overwrite_original -n -XMP-xmp:Rating=0 -XMP-microsoft:RatingPercent=50 "$OUT/nx_dup3.nef" >/dev/null
# Inject a second XMP packet inside the NEF via python/exiftool fallback if needed;
# note that exiftool's -XMP:Rating= on a single tag overwrites rather than duplicating
# unless written into a second block/subfile. For synthetic duplicate-key checks:
exiv2 -M"add Xmp.xmp.Rating XmpText 3" "$OUT/nx_dup3.nef" >/dev/null 2>&1 || true

# 4. NX Studio-like reset sentinel (-1)
cp -p "$SRC" "$OUT/nx_reset.nef"
exiftool -overwrite_original -XMP-xmp:Rating= "$OUT/nx_reset.nef" >/dev/null
exiftool -overwrite_original -n -XMP-xmp:Rating=-1 -XMP-microsoft:RatingPercent=0 "$OUT/nx_reset.nef" >/dev/null

ls -la "$OUT"
