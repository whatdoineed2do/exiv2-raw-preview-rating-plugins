#!/usr/bin/env bash
set -euo pipefail

SRC="${1:-src/tests/fixtures/sample.nef}"
FX="/tmp/exifproxy-fixtures"
BIN="./src/lib/test_exif_proxy"

make -C src/lib check_PROGRAMS
./src/tests/make_fixtures.sh "$SRC" "$FX"

dump_xmp() {
  local tag="$1" file="$2"
  echo "=== $tag: $file ==="
  exiftool -n -a -u -G1 -s -*Rating* "$file"
  exiftool -v3 -XMP:Rating "$file" | grep -i -E 'XMP directory|Rating =|MicrosoftPhoto|nine:Rating' || true
}

# 1. Read checks across all 4 fixtures
for f in unrated.nef single3.nef nx_dup3.nef nx_reset.nef; do
  "$BIN" -f "$FX/$f" -t read
done

# 2. Before/after SET-MAX on NX Studio duplicate fixture
cp -p "$FX/nx_dup3.nef" "$FX/step_max.nef"
dump_xmp "BEFORE set-max" "$FX/step_max.nef"
"$BIN" -f "$FX/step_max.nef" -t set-max
dump_xmp "AFTER set-max" "$FX/step_max.nef"

# 3. Before/after RESET on that file
dump_xmp "BEFORE reset" "$FX/step_max.nef"
"$BIN" -f "$FX/step_max.nef" -t reset
dump_xmp "AFTER reset" "$FX/step_max.nef"

# 4. Before/after FLIP on NX Studio -1 reset fixture
cp -p "$FX/nx_reset.nef" "$FX/step_flip.nef"
dump_xmp "BEFORE flip" "$FX/step_flip.nef"
"$BIN" -f "$FX/step_flip.nef" -t flip
dump_xmp "AFTER flip" "$FX/step_flip.nef"
