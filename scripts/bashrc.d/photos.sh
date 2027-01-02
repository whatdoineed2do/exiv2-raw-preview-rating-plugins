photo-lens() {
  local exiftool_bin="${PHOTO_EXIFTOOL:-/usr/local/bin/exiftool}"
  if [[ ! -x "$exiftool_bin" ]]; then
    exiftool_bin="$(command -v exiftool 2>/dev/null || true)"
  fi
  if [[ -z "$exiftool_bin" || ! -x "$exiftool_bin" ]]; then
    echo "Error: exiftool executable not found." >&2
    return 1
  fi

  "$exiftool_bin" -overwrite_original \
    -LensInfo= \
    -FocalLengthIn35mmFormat= \
    -Nikon:LensType="MF" \
    -Nikon:LensFStops=0 \
    -Nikon:LensIDNumber=0  \
    "$@"
}

alias photo-lens-55micro='photo-lens -LensModel="Micro-Nikkor 55mm f/3.5 AI" -Nikon:Lens="55 55 3.5 3.5" -MaxAperture=3.5 -FocalLength=55'
alias photo-lens-55auto='photo-lens -LensModel="Micro-Nikkor P Auto 55mm f/3.5" -Nikon:Lens="55 55 3.5 3.5" -MaxAperture=3.5 -FocalLength=55'
alias photo-lens-105micro='photo-lens -LensModel="Micro-Nikkor 105mm f/4 AI" -Nikon:Lens="105 105 4 4" -MaxAperture=4 -FocalLength=105'

alias photo-lens-18='photo-lens -LensModel="Nikkor 18mm f/4 AI" -Nikon:Lens="18 18 4 4" -MaxAperture=4 -FocalLength=18'

alias photo-lens-20f35='photo-lens -LensModel="Nikkor 20mm f/3.5 AI" -Nikon:Lens="20 20 3.5 3.5" -MaxAperture=3.5 -FocalLength=20'
alias photo-lens-20='photo-lens -LensModel="Nikkor 20mm f/4 AI" -Nikon:Lens="20 20 4 4" -MaxAperture=4 -FocalLength=20'

alias photo-lens-28='photo-lens -LensModel="Nikkor 28mm f/2.8 AI-S" -Nikon:Lens="28 28 2.8 2.8" -MaxAperture=2.8 -FocalLength=28'
alias photo-lens-35='photo-lens -LensModel="Nikkor 35mm f/2 AI" -Nikon:Lens="35 35 2 2" -MaxAperture=2 -FocalLength=35'
alias photo-lens-50f14ais='photo-lens -LensModel="Nikkor 50mm f/1.4 AI-S" -Nikon:Lens="50 50 1.4 1.4" -MaxAperture=1.4 -FocalLength=50'
alias photo-lens-50f2='photo-lens -LensModel="Nikkor 50mm f/2 AI" -Nikon:Lens="50 50 2 2" -MaxAperture=2 -FocalLength=50'
alias photo-lens-50e='photo-lens -LensModel="Nikon Series E 50mm f/1.8 AI-S" -Nikon:Lens="50 50 1.8 1.8" -MaxAperture=1.8 -FocalLength=50'
alias photo-lens-50f18ai='photo-lens -LensModel="Nikkor 50mm f/1.8 AI" -Nikon:Lens="50 50 1.8 1.8" -MaxAperture=1.8 -FocalLength=50'
alias photo-lens-50f18ais='photo-lens -LensModel="Nikkor 50mm f/1.8 AI-S" -Nikon:Lens="50 50 1.8 1.8" -MaxAperture=1.8 -FocalLength=50'
alias photo-lens-85f2='photo-lens -LensModel="Nikkor 85mm f/2 AI-S" -Nikon:Lens="85 85 2 2" -MaxAperture=2 -FocalLength=85'
alias photo-lens-105='photo-lens -LensModel="Nikkor 105mm f/2.5 AI-S" -Nikon:Lens="105 105 2.5 2.5" -MaxAperture=2.5 -FocalLength=105'
alias photo-lens-105af='photo-lens -LensModel="Nikon AF Micro-Nikkor 105mm f/2.8D" -Nikon:LensType="D" -Nikon:Lens="105 105 2.8 2.8" -MaxAperture=2.8 -FocalLength=105'
alias photo-lens-180='photo-lens -LensModel="Nikkor 180mm f/2.8 ED AI-S" -Nikon:Lens="180 180 2.8 2.8" -MaxAperture=2.8 -FocalLength=180'
alias photo-lens-200='photo-lens -LensModel="Nikkor 200mm f/4 AI" -Nikon:Lens="200 200 4 4" -MaxAperture=4 -FocalLength=200'
alias photo-lens-80200='photo-lens -LensModel="Zoom-Nikkor 80-200mm f/4.5 AI" -Nikon:Lens="80 200 4.5 4.5" -MaxAperture=4.5'


alias photo-nef-upd='mv converted/*.jpg . ; find . -empty -delete; for i in *.jpg  ; do exiftool -overwrite_original "-JpgFromRaw<=$i" ${i%.jpg}.NEF && mv $i /tmp/ ; done'

photo-rated-extract() {
  local out_dir="/tmp/"
  local quality=70
  local out_type="jpeg"
  local target_size=""
  local colorspace="srgb"
  local min_rating=""
  local OPTIND=1 opt

  while getopts ":p:q:o:O:c:r:h" opt; do
    case "$opt" in
      p) out_dir="$OPTARG" ;;
      q) quality="$OPTARG" ;;
      o) out_type="$OPTARG" ;;
      O) target_size="$OPTARG" ;;
      c) colorspace="$OPTARG" ;;
      r) min_rating="$OPTARG" ;;
      h)
        cat <<'EOF'
Usage: photo-rated-extract [-p out_dir] [-q quality] [-o type] [-O target size] [-c colorspace] [-r 0..5] <file...>
  -p  Output directory for imgprextr (default: /tmp/)
  -q  Quality passed to imgprextr (default: 70)
  -o  Output type passed to imgprextr (default: jpeg)
  -O  Target size in pixels (default: as original)
  -c  Color space passed to imgprextr (default: srgb)
  -r  Minimum rating 0..5 (default: any rating > 0)
EOF
        return 0
        ;;
      :)
        echo "Error: Option -$OPTARG requires an argument." >&2
        return 1
        ;;
      \?)
        echo "Error: Unknown option -$OPTARG." >&2
        return 1
        ;;
    esac
  done
  shift $((OPTIND - 1))

  if [[ $# -eq 0 ]]; then
    echo "Error: No input files provided." >&2
    return 1
  fi

  if [[ -n "$min_rating" ]]; then
    if [[ ! "$min_rating" =~ ^[0-5]$ ]]; then
      echo "Error: Minimum rating (-r) must be an integer between 0 and 5 (got '$min_rating')." >&2
      return 1
    fi
  fi

  if [[ -z "$out_type" ]]; then
    echo "Error: Output type (-o) cannot be empty." >&2
    return 1
  fi

  local -a todo=()
  local missing=0 file rating uniq_count
  local -a xmp_ratings

  for file in "$@"; do
    if [[ ! -f "$file" ]]; then
      echo "Warning: File not found, skipping: $file" >&2
      ((missing++))
      continue
    fi

    mapfile -t xmp_ratings < <(
      exiftool -n -s3 -a -Rating -XMP:Rating "$file" 2>/dev/null \
        | awk '/^-?[0-9]+(\.[0-9]+)?$/ { print int($1) }'
    )

    if ((${#xmp_ratings[@]} == 0)); then
      continue
    fi

    uniq_count=$(printf '%s\n' "${xmp_ratings[@]}" | sort -u | wc -l)
    rating="${xmp_ratings[-1]}"
    (( rating < 0 )) && rating=0

    if ((uniq_count > 1)); then
      echo "Warning: multiple Rating/XMP:Rating values in $file (${xmp_ratings[*]}) -> using $rating" >&2
    fi

    if [[ -n "$min_rating" ]]; then
      (( rating >= min_rating )) && todo+=("$file")
    else
      (( rating > 0 )) && todo+=("$file")
    fi
  done

  printf '%s\n' "${todo[*]}"

  if [[ ${#todo[@]} -eq 0 ]]; then
    echo "No matching rated files to extract." >&2
    return $(( missing > 0 ? 1 : 0 ))
  fi

  local -a extra_args=()
  if [[ -n "$target_size" ]]; then
    extra_args+=(-O "$target_size")
  fi

  imgprextr -c "$colorspace" -p "$out_dir" -q "$quality" -o "$out_type" "${extra_args[@]}" "${todo[@]}"
}

photo-nefnx-upd() {
  local input_dir=""
  local preview_dir=""
  local -a preview_files=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --input|-i)
        [[ $# -lt 2 ]] && { echo "Error: $1 requires a directory argument." >&2; return 1; }
        input_dir="$2"
        shift 2
        ;;
      --input=*)
        input_dir="${1#*=}"
        shift
        ;;
      --previews|-p)
        [[ $# -lt 2 ]] && { echo "Error: $1 requires a directory argument." >&2; return 1; }
        preview_dir="$2"
        shift 2
        ;;
      --previews=*)
        preview_dir="${1#*=}"
        shift
        ;;
      --)
        shift
        preview_files+=("$@")
        break
        ;;
      -h|--help)
        cat <<'EOF'
Usage: photo-nefnx-upd [--input DIR] [--previews DIR] [PREVIEW.jpg ...]
  --input, -i DIR     Directory where matching .NEF/.nef files live (default: preview dir, then .)
  --previews, -p DIR  Directory containing preview JPEGs (used if no positional files are passed)
EOF
        return 0
        ;;
      *)
        preview_files+=("$1")
        shift
        ;;
    esac
  done

  if [[ -n "$preview_dir" ]]; then
    if [[ ! -d "$preview_dir" ]]; then
      echo "Error: preview directory not found: $preview_dir" >&2
      return 1
    fi
    shopt -s nullglob nocaseglob
    local -a discovered=("$preview_dir"/*.jpg "$preview_dir"/*.jpeg)
    shopt -u nullglob nocaseglob
    preview_files+=("${discovered[@]}")
  fi

  if [[ ${#preview_files[@]} -eq 0 ]]; then
    echo "Error: photo-nefnx-upd requires at least one preview image file (or --previews DIR)." >&2
    return 1
  fi

  local exiftool_bin="${NEF_PREVIEW_UPDATE_EXIFTOOL:-${DNG_PREVIEW_UPDATE_EXIFTOOL:-}}"
  if [[ -z "$exiftool_bin" || ! -x "$exiftool_bin" ]]; then
    exiftool_bin="$(command -v exiftool 2>/dev/null || true)"
  fi
  if [[ -z "$exiftool_bin" || ! -x "$exiftool_bin" ]]; then
    echo "Error: exiftool executable not found in PATH or env overrides." >&2
    return 1
  fi

  local nef_verbose="-q"
  [[ -n "${NEF_PREVIEW_UPDATE_VERBOSE:-${DNG_PREVIEW_UPDATE_VERBOSE:-}}" ]] && nef_verbose="-v2"

  local nef_overwrite_orig="-overwrite_original"
  [[ -n "${NEF_PREVIEW_UPDATE_KEEP:-${DNG_PREVIEW_UPDATE_KEEP:-}}" ]] && nef_overwrite_orig=""

  local total=${#preview_files[@]}
  local n=0
  local updated=0
  local missing=0
  local rejected_nef=0
  local skipped=0
  local i dir base stem ext nef tmp_other tmp_prev candidate cand_ext sd

  for i in "${preview_files[@]}"; do
    ((n++))

    base="$(basename "$i")"
    ext="${base##*.}"

    # case insensitive
    if [[ "$base" == *.* && "${ext,,}" == "nef" ]]; then
      echo "[$n/$total] Error: refusing NEF input file (cannot embed NEF into itself): $i" >&2
      ((rejected_nef++))
      continue
    fi

    if [[ ! -f "$i" ]]; then
      echo "[$n/$total] Warning: preview file not found: $i" >&2
      ((skipped++))
      continue
    fi

    if [[ "$(magick identify -quiet -format "%m\n" "$i" 2>/dev/null | head -n1)" != "JPEG" ]]; then
      echo "[$n/$total] Skip: preview is not JPEG: $i" >&2
      ((skipped++))
      continue
    fi

    dir="$(dirname "$i")"
    stem="${base%.*}"

    local -a search_dirs=()
    [[ -n "$input_dir" ]] && search_dirs+=("$input_dir")
    search_dirs+=("$dir" ".")

    nef=""
    for sd in "${search_dirs[@]}"; do
      for cand_ext in NEF nef; do
        candidate="${sd%/}/${stem}.${cand_ext}"
        if [[ -f "$candidate" ]]; then
          nef="$candidate"
          break 2
        fi
      done
    done

    if [[ -z "$nef" ]]; then
      echo "[$n/$total] Skip: no matching NEF for $i (searched: ${search_dirs[*]})" >&2
      ((missing++))
      continue
    fi

    tmp_other="/tmp/nxother_$$_${n}.jpg"
    tmp_prev="/tmp/nxprev_$$_${n}.jpg"

    echo "[$n/$total] $i -> $nef"
    if magick "$i" -strip \
         \( +clone -resize 1620x1620 -quality 60 -write "$tmp_other" +delete \) \
         -resize 640x640 -quality 60 "$tmp_prev" &&
       "$exiftool_bin" ${nef_overwrite_orig} ${nef_verbose} \
         "-JpgFromRaw<=$i" \
         "-OtherImage<=$tmp_other" \
         "-PreviewImage<=$tmp_prev" \
         "$nef"; then
      ((updated++))
    else
      echo "[$n/$total] Error: failed updating $nef" >&2
    fi

    rm -f "$tmp_other" "$tmp_prev"
  done

  echo "Done: updated $updated/$total (missing NEF: $missing, rejected NEF: $rejected_nef, skipped: $skipped)."
  [[ $rejected_nef -eq 0 ]]
}

photo-dng-upd() {
  local input_dir=""
  local preview_dir=""
  local -a preview_files=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --input|-i)
        [[ $# -lt 2 ]] && { echo "Error: $1 requires a directory argument." >&2; return 1; }
        input_dir="$2"
        shift 2
        ;;
      --input=*)
        input_dir="${1#*=}"
        shift
        ;;
      --previews|-p)
        [[ $# -lt 2 ]] && { echo "Error: $1 requires a directory or glob argument." >&2; return 1; }
        preview_dir="$2"
        shift 2
        ;;
      --previews=*)
        preview_dir="${1#*=}"
        shift
        ;;
      --)
        shift
        preview_files+=("$@")
        break
        ;;
      -h|--help)
        cat <<'EOF'
Usage: photo-dngnx-upd [--input DIR] [--previews DIR] [PREVIEW.jpg ...]
  --input, -i DIR     Directory where matching .DNG/.dng files live (default: preview dir, then .)
  --previews, -p DIR  Directory containing preview JPEGs (used if no positional files are passed)
EOF
        return 0
        ;;
      *)
        preview_files+=("$1")
        shift
        ;;
    esac
  done

  if [[ -n "$preview_dir" ]]; then
    if [[ ! -d "$preview_dir" ]]; then
      echo "Error: preview directory not found: $preview_dir" >&2
      return 1
    fi
    shopt -s nullglob nocaseglob
    local -a discovered=("$preview_dir"/*.jpg "$preview_dir"/*.jpeg)
    shopt -u nullglob nocaseglob
    preview_files+=("${discovered[@]}")
  fi

  if [[ ${#preview_files[@]} -eq 0 ]]; then
    echo "Error: photo-dngnx-upd requires at least one preview image file (or --previews DIR)." >&2
    return 1
  fi

  local exiftool_bin="${DNG_PREVIEW_UPDATE_EXIFTOOL:-/usr/local/bin/exiftool}"
  if [[ ! -x "$exiftool_bin" ]]; then
    exiftool_bin="$(command -v exiftool 2>/dev/null || true)"
  fi
  if [[ -z "$exiftool_bin" || ! -x "$exiftool_bin" ]]; then
    echo "Error: exiftool executable not found (checked DNG_PREVIEW_UPDATE_EXIFTOOL/PATH)." >&2
    return 1
  fi

  local dpu_verbose="-q"
  [[ -n "${DNG_PREVIEW_UPDATE_VERBOSE:-}" ]] && dpu_verbose="-v2"

  local dpu_overwrite_orig="-overwrite_original"
  [[ -n "${DNG_PREVIEW_UPDATE_KEEP:-}" ]] && dpu_overwrite_orig=""

  local has_xdg_mime=0
  command -v xdg-mime >/dev/null 2>&1 && has_xdg_mime=1

  local total=${#preview_files[@]}
  local n=0
  local updated=0
  local missing=0
  local rejected_dng=0
  local skipped=0
  local i dir base stem ext dng what_type has_preview ifd_tag modify_date
  local sampling preview_src tmp_prev probe_dir probe_file
  local -a search_dirs=()

  for i in "${preview_files[@]}"; do
    ((n++))

    base="$(basename "$i")"
    ext="${base##*.}"

    if [[ "$base" == *.* && "${ext,,}" == "dng" ]]; then
      echo "[$n/$total] Error: refusing DNG input file (cannot embed DNG into itself): $i" >&2
      ((rejected_dng++))
      continue
    fi

    if [[ ! -f "$i" ]]; then
      echo "[$n/$total] Warning: preview file not found: $i" >&2
      ((skipped++))
      continue
    fi

    if [[ "$(magick identify -quiet -format "%m\n" "$i" 2>/dev/null | head -n1)" != "JPEG" ]]; then
      echo "[$n/$total] Skip: preview is not JPEG: $i" >&2
      ((skipped++))
      continue
    fi

    dir="$(dirname "$i")"
    stem="${base%.*}"

    search_dirs=()
    [[ -n "$input_dir" ]] && search_dirs+=("$input_dir")
    search_dirs+=("$dir" ".")

    dng=""
    local candidate cand_ext sd
    for sd in "${search_dirs[@]}"; do
      for cand_ext in DNG dng; do
        candidate="${sd%/}/${stem}.${cand_ext}"
        if [[ -f "$candidate" ]]; then
          dng="$candidate"
          break 2
        fi
      done
    done

    if [[ -z "$dng" ]]; then
      echo "[$n/$total] Skip: no matching DNG for $i (searched: ${search_dirs[*]})" >&2
      ((missing++))
      continue
    fi

    if (( has_xdg_mime )); then
      what_type="$(xdg-mime query filetype "$dng" 2>/dev/null)"
      if [[ "$what_type" != "image/x-adobe-dng" ]]; then
        echo "[$n/$total] Skip: invalid DNG type ($what_type): $dng" >&2
        ((skipped++))
        continue
      fi
    fi

    has_preview="$("$exiftool_bin" -s3 -PreviewImageLength "$dng" 2>/dev/null)"
    if [[ -z "$has_preview" ]]; then
      echo "[$n/$total] Skip: no existing PreviewImageLength on $dng (rebuild with dnglab if needed)" >&2
      ((skipped++))
      continue
    fi

    tmp_prev=""
    preview_src="$i"
    sampling="$(magick identify -quiet -format "%[jpeg:sampling-factor]\n" "$i" 2>/dev/null | head -n1)"
    if [[ -n "$sampling" && "$sampling" != "2x2,1x1,1x1" ]]; then
      tmp_prev="/tmp/dngprev_$$_${n}.jpg"
      if ! magick "$i" -sampling-factor 2x2,1x1,1x1 "$tmp_prev"; then
        echo "[$n/$total] Error: failed resampling preview to 4:2:0: $i" >&2
        rm -f "$tmp_prev"
        continue
      fi
      preview_src="$tmp_prev"
    fi

    ifd_tag="ifd0"
    probe_dir="$(mktemp -d "/tmp/dngprobe_$$_${n}_XXXXXX")"
    probe_file="${probe_dir}/probe.bin"
    if "$exiftool_bin" -q -if '$SubIFD1:SubFileType eq 1' -b -w "$probe_file" "$dng" >/dev/null 2>&1 && [[ -s "$probe_file" ]]; then
      ifd_tag="subifd1"
    fi
    rm -rf "$probe_dir"

    modify_date="$(date -u +"%Y:%m:%d %H:%M:%S")"

    echo "[$n/$total] $preview_src -> $dng ($ifd_tag)"
    if "$exiftool_bin" ${dpu_overwrite_orig} ${dpu_verbose} \
         "-previewImage<=${preview_src}" \
         -tagsfromfile "$preview_src" \
         "-${ifd_tag}:imagewidth<imagewidth" \
         "-${ifd_tag}:imageheight<imageheight" \
         "-${ifd_tag}:rowsperstrip<imageheight" \
         -ModifyDate="$modify_date" \
         "$dng"; then
      ((updated++))
    else
      echo "[$n/$total] Error: failed updating $dng" >&2
    fi

    [[ -n "$tmp_prev" ]] && rm -f "$tmp_prev"
  done

  echo "Done: updated $updated/$total (missing DNG: $missing, rejected DNG: $rejected_dng, skipped: $skipped)."
  [[ $rejected_dng -eq 0 ]]
}
