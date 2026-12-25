alias photo-lens-55micro='exiftool -overwrite_original -LensModel="Micro-Nikkor 55mm f/3.5 AI" -MaxAperture=3.5 -FocalLength=55' 
alias photo-lens-55auto='exiftool -overwrite_original -LensModel="Micro-Nikkor P Auto 55mm f/3.5" -MaxAperture=3.5 -FocalLength=55' 
alias photo-lens-105micro='exiftool -overwrite_original -LensModel="Micro-Nikkor 105mm f/4 AI" -MaxAperture=4 -FocalLength=105' 

alias photo-lens-18='exiftool -overwrite_original -LensModel="Nikkor 18mm f/4 AI" -MaxAperture=4 -FocalLength=18' 

alias photo-lens-20='exiftool -overwrite_original -LensModel="Nikkor 20mm f/3.5 AI" -MaxAperture=3.5 -FocalLength=20' 
alias photo-lens-20f4='exiftool -overwrite_original -LensModel="Nikkor 20mm f/4 AI" -MaxAperture=4 -FocalLength=20'

alias photo-lens-28='exiftool -overwrite_original -LensModel="Nikkor 28mm f/2.8 AI-S" -MaxAperture=2.8 -FocalLength=28' 
alias photo-lens-35='exiftool -overwrite_original -LensModel="Nikkor 35mm f/2 AI" -MaxAperture=2 -FocalLength=35' 
alias photo-lens-50f14ais='exiftool -overwrite_original -LensModel="Nikkor 50mm f/1.4 AI-S" -MaxAperture=1.4 -FocalLength=50' 
alias photo-lens-50f2='exiftool -overwrite_original -LensModel="Nikkor 50mm f/2 AI" -MaxAperture=2 -FocalLength=50' 
alias photo-lens-50e='exiftool -overwrite_original -LensModel="Nikon Series E 50mm f/1.8 AI-S" -MaxAperture=1.8 -FocalLength=50' 
alias photo-lens-50f18ai='exiftool -overwrite_original -LensModel="Nikkor 50mm f/1.8 AI" -MaxAperture=1.8 -FocalLength=50' 
alias photo-lens-50f18ais='exiftool -overwrite_original -LensModel="Nikkor 50mm f/1.8 AI-S" -MaxAperture=1.8 -FocalLength=50' 
alias photo-lens-85f2='exiftool -overwrite_original -LensModel="Nikkor 85mm f/2 AI-S" -MaxAperture=2 -FocalLength=85' 
alias photo-lens-105='exiftool -overwrite_original -LensModel="Nikkor 105mm f/2.5 AI-S" -MaxAperture=2.5 -FocalLength=105' 
alias photo-lens-105af='exiftool -overwrite_original -LensModel="Nikon AF Micro-Nikkor 105mm f/2.8D" -MaxAperture=2.8 -FocalLength=105' 
alias photo-lens-180='exiftool -overwrite_original -LensModel="Nikkor 180mm f/2.8 ED AI-S" -MaxAperture=2.8 -FocalLength=180' 
alias photo-lens-200='exiftool -overwrite_original -LensModel="Nikkor 200mm f/4 AI" -MaxAperture=4 -FocalLength=200' 
alias photo-lens-80200='exiftool -overwrite_original -LensModel="Zoom-Nikkor 80-200mm f/4.5 AI" -MaxAperture=4.5'

alias photo-dng-upd='mv converted/*.jpg . ; find . -empty -delete; for i in *.jpg  ; do dng-preview-upd ${i%.jpg}.DNG && mv $i /tmp/ ; done'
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
  if [[ $# -eq 0 ]]; then
    echo "Error: photo-nefnx-upd requires at least one preview image file." >&2
    return 1
  fi

  local total=$#
  local n=0
  local updated=0
  local missing=0
  local rejected_nef=0
  local i dir base stem ext nef tmp_other tmp_prev

  for i in "$@"; do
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
      continue
    fi

    dir="$(dirname "$i")"
    stem="${base%.*}"

    nef="${dir}/${stem}.NEF"
    if [[ ! -f "$nef" && -f "${dir}/${stem}.nef" ]]; then
      nef="${dir}/${stem}.nef"
    elif [[ ! -f "$nef" && -f "./${stem}.NEF" ]]; then
      nef="./${stem}.NEF"
    fi

    if [[ ! -f "$nef" ]]; then
      echo "[$n/$total] Skip: no matching NEF for $i" >&2
      ((missing++))
      continue
    fi

    tmp_other="/tmp/nxother_$$_${n}.jpg"
    tmp_prev="/tmp/nxprev_$$_${n}.jpg"

    echo "[$n/$total] $i -> $nef"
    if magick "$i" -strip \
         \( +clone -resize 1620x1620 -quality 60 -write "$tmp_other" +delete \) \
         -resize 640x640 -quality 60 "$tmp_prev" &&
       exiftool -q -overwrite_original \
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

  echo "Done: updated $updated/$total (missing NEF: $missing, rejected NEF: $rejected_nef)."
  [[ $rejected_nef -eq 0 ]]
}


alias photo-lens-135ais='exiftool -overwrite_original -LensModel="Nikkor 135mm f/2.8 AI-S" -MaxAperture=2.8 -FocalLength=135'
