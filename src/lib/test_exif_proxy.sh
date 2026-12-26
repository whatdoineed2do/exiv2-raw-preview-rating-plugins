#!/usr/bin/env bash
set -euo pipefail

SRCDIR="${srcdir:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
SRC_NEF="${NEF_FIXTURE:-${SRCDIR}/../tests/fixtures/sample.nef}"
BIN="${builddir:-.}/test_exif_proxy"
GEN="${SRCDIR}/../tests/make_fixtures.sh"

if [ ! -r "$SRC_NEF" ] || [ ! -x "$BIN" ]; then
    exit 77
fi

WORK="$(mktemp -d "${TMPDIR:-/tmp}/exifproxy-check.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT

if [ -x "$GEN" ]; then
    "$GEN" "$SRC_NEF" "$WORK/fx"
else
    mkdir -p "$WORK/fx"
    cp -p "$SRC_NEF" "$WORK/fx/unrated.nef"
    exiftool -overwrite_original -XMP-xmp:Rating= -XMP-microsoft:RatingPercent= "$WORK/fx/unrated.nef" >/dev/null
    cp -p "$WORK/fx/unrated.nef" "$WORK/fx/single3.nef"
    exiftool -overwrite_original -n -XMP-xmp:Rating=3 "$WORK/fx/single3.nef" >/dev/null
    cp -p "$WORK/fx/single3.nef" "$WORK/fx/nx_dup3.nef"
    exiv2 -M"add Xmp.xmp.Rating XmpText 0" "$WORK/fx/nx_dup3.nef" >/dev/null 2>&1 || true
    cp -p "$WORK/fx/unrated.nef" "$WORK/fx/nx_reset.nef"
    exiftool -overwrite_original -n -XMP-xmp:Rating=-1 -XMP-microsoft:RatingPercent=0 "$WORK/fx/nx_reset.nef" >/dev/null
fi

dump_xmp() {
    local label="$1" f="$2"
    echo "--- [$label] $f ---"
    exiftool -n -a -u -G1 -s -*Rating* "$f" || true
    exiftool -v3 -XMP:Rating "$f" 2>/dev/null | grep -i -E 'XMP|Rating =|MicrosoftPhoto|nine:Rating' || true
}

assert_stars() {
    local f="$1" expected="$2"
    local out stars
    out="$("$BIN" -f "$f" -t read)"
    echo "$out"
    stars="$(printf '%s\n' "$out" | sed -n 's/.*stars=\([^ ]*\).*/\1/p')"
    test "$stars" = "$expected"
}

# 1. Read checks
assert_stars "$WORK/fx/unrated.nef"  "☆☆☆☆☆"
assert_stars "$WORK/fx/single3.nef"  "★★★☆☆"
assert_stars "$WORK/fx/nx_reset.nef" "☆☆☆☆☆"
"$BIN" -f "$WORK/fx/nx_dup3.nef" -t read

# 2. Write -> MAX (5) with before/after XMP dumps
cp -p "$WORK/fx/nx_dup3.nef" "$WORK/step_max.nef"
dump_xmp "BEFORE set-max" "$WORK/step_max.nef"
"$BIN" -f "$WORK/step_max.nef" -t set-max
dump_xmp "AFTER set-max" "$WORK/step_max.nef"
assert_stars "$WORK/step_max.nef" "★★★★★"

# 3. Reset / remove rating with before/after XMP dumps
dump_xmp "BEFORE reset" "$WORK/step_max.nef"
"$BIN" -f "$WORK/step_max.nef" -t reset
dump_xmp "AFTER reset" "$WORK/step_max.nef"
assert_stars "$WORK/step_max.nef" "☆☆☆☆☆"

# 4. Flip from NX Studio -1 reset -> MAX, then back -> UNSET
cp -p "$WORK/fx/nx_reset.nef" "$WORK/step_flip.nef"
dump_xmp "BEFORE flip" "$WORK/step_flip.nef"
"$BIN" -f "$WORK/step_flip.nef" -t flip
dump_xmp "AFTER flip-1" "$WORK/step_flip.nef"
assert_stars "$WORK/step_flip.nef" "★★★★★"
"$BIN" -f "$WORK/step_flip.nef" -t flip
dump_xmp "AFTER flip-2" "$WORK/step_flip.nef"
assert_stars "$WORK/step_flip.nef" "☆☆☆☆☆"
