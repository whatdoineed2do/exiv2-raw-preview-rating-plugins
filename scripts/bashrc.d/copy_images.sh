#!/bin/bash

cp_range_imgs () {
  if [[ $# -ne 2 ]]; then
    echo "Usage: cp_range_imgs <date_range|'today'|'yday'|'last wk'|'last month'> <target_directory>"
    return 1
  fi

  local raw_range="$1"
  local target_dir="$2"
  local start_expr end_expr since_ts until_ts window_desc

  case "${raw_range,,}" in
    today)
      start_expr="today 00:00:00"
      end_expr=""
      window_desc="today (from ${start_expr})"
      ;;
    yday|yesterday)
      start_expr="yesterday 00:00:00"
      end_expr="today 00:00:00"
      window_desc="yesterday (calendar day)"
      ;;
    "last wk"|"last week")
      start_expr="7 days ago 00:00:00"
      end_expr="today 00:00:00"
      window_desc="last 7 days prior to today"
      ;;
    "last month")
      start_expr="1 month ago 00:00:00"
      end_expr="today 00:00:00"
      window_desc="last month prior to today"
      ;;
    *)
      start_expr="$raw_range"
      end_expr=""
      window_desc="from '$raw_range'"
      ;;
  esac

  since_ts="$(date -d "$start_expr" +%Y-%m-%dT%H:%M:%S 2>/dev/null)" || {
    echo "Error: Invalid date range '$raw_range'." >&2
    return 1
  }

  until_ts=""
  if [[ -n "$end_expr" ]]; then
    until_ts="$(date -d "$end_expr" +%Y-%m-%dT%H:%M:%S 2>/dev/null)" || {
      echo "Error: Failed to compute upper bound for '$raw_range'." >&2
      return 1
    }
  fi

  # Never create the target directory
  if [[ ! -d "$target_dir" ]]; then
    echo "Error: Target directory '$target_dir' does not exist." >&2
    return 1
  fi

  local had_monitor=0
  [[ $- == *m* ]] && had_monitor=1
  set +m

  local -a tmp_mounts=()
  local -a sources=()
  local -a pids=()
  local -a status_files=()
  local status_dir=""

  _cleanup_all () {
    local p sf m
    for p in "${pids[@]}"; do
      [[ -n "$p" ]] && kill "$p" >/dev/null 2>&1 || true
    done
    wait 2>/dev/null || true

    for m in "${tmp_mounts[@]}"; do
      [[ -z "$m" ]] && continue
      if mountpoint -q "$m" 2>/dev/null; then
        if command -v fusermount3 >/dev/null 2>&1; then
          fusermount3 -u "$m" >/dev/null 2>&1 || true
        elif command -v fusermount >/dev/null 2>&1; then
          fusermount -u "$m" >/dev/null 2>&1 || true
        else
          umount "$m" >/dev/null 2>&1 || true
        fi
      fi
      rmdir "$m" 2>/dev/null || true
    done
    tmp_mounts=()

    if [[ -n "$status_dir" && -d "$status_dir" ]]; then
      rm -rf "$status_dir" >/dev/null 2>&1 || true
    fi

    [[ $had_monitor -eq 1 ]] && set -m
  }

  trap '_cleanup_all' RETURN INT TERM

  # 1. Detect connected iPhones and mount each to a temp dir under /tmp/
  if command -v idevice_id >/dev/null 2>&1 && command -v ifuse >/dev/null 2>&1; then
    local udid mnt_dir
    while IFS= read -r udid; do
      [[ -z "$udid" ]] && continue
      mnt_dir="$(mktemp -d "/tmp/ifuse_${udid}_XXXXXX")" || continue
      if ifuse -u "$udid" "$mnt_dir" >/dev/null 2>&1; then
        tmp_mounts+=("$mnt_dir")
        if [[ -d "$mnt_dir/DCIM" ]]; then
          sources+=("$mnt_dir/DCIM")
        else
          sources+=("$mnt_dir")
        fi
      else
        echo "Warning: Failed to ifuse mount iPhone ($udid) at '$mnt_dir'." >&2
        rmdir "$mnt_dir" 2>/dev/null || true
      fi
    done < <(idevice_id -l 2>/dev/null)
  fi

  # 2. Add all matching local Nikon SD/camera DCIM paths
  local d
  for d in "/run/media/${USER}/NIKON"*/DCIM; do
    [[ -d "$d" ]] && sources+=("$d")
  done

  if [[ ${#sources[@]} -eq 0 ]]; then
    echo "No matching camera or iPhone sources found." >&2
    return 1
  fi

  status_dir="$(mktemp -d "/tmp/cp_imgs_status_XXXXXX")" || {
    echo "Error: Failed to create temporary status directory." >&2
    return 1
  }

  # Clear context right before launching background workers
  echo "Target: $target_dir"
  echo "Range:  $window_desc (${since_ts}${until_ts:+ to $until_ts})"
  echo "Sources (${#sources[@]}): ${sources[*]}"
  echo "Launching ${#sources[@]} parallel copy worker(s)"

  # 3. Launch workers inside a non-monitor subshell
  local idx=0
  local src sf
  for src in "${sources[@]}"; do
    idx=$((idx + 1))
    sf="$status_dir/worker_${idx}.status"
    status_files+=("$sf")
    printf "0|0|0|0|starting|%s\n" "$src" > "$sf"
  done

  (
    set +m
    local w_idx=0
    local w_src w_sf
    local -a w_pids=()

    for w_src in "${sources[@]}"; do
      w_idx=$((w_idx + 1))
      w_sf="$status_dir/worker_${w_idx}.status"

      (
        local -a find_args=("$w_src" -type f -newermt "$since_ts")
        if [[ -n "$until_ts" ]]; then
          find_args+=(! -newermt "$until_ts")
        fi
        find_args+=(-print0)

        local -a w_files=()
        while IFS= read -r -d '' f; do
          w_files+=("$f")
        done < <(find "${find_args[@]}" 2>/dev/null)

        local w_total="${#w_files[@]}"
        local w_done=0
        local w_copied=0
        local w_skipped=0
        local f base dest

        printf "%d|%d|%d|%d|%s|%s\n" "$w_done" "$w_total" "$w_copied" "$w_skipped" "ready" "$w_src" > "$w_sf"

        for f in "${w_files[@]}"; do
          w_done=$((w_done + 1))
          base="$(basename "$f")"
          dest="$target_dir/$base"

          if [[ -e "$dest" ]] || ! ( set -o noclobber; : > "$dest" ) 2>/dev/null; then
            w_skipped=$((w_skipped + 1))
          else
            if cp -f -- "$f" "$dest" 2>/dev/null; then
              w_copied=$((w_copied + 1))
            else
              rm -f -- "$dest" 2>/dev/null || true
              printf "\r\033[KWarning: Failed to copy '%s'\n" "$f" >&2
            fi
          fi

          printf "%d|%d|%d|%d|%s|%s\n" "$w_done" "$w_total" "$w_copied" "$w_skipped" "$base" "$w_src" > "$w_sf"
        done

        printf "%d|%d|%d|%d|%s|%s\n" "$w_done" "$w_total" "$w_copied" "$w_skipped" "done" "$w_src" > "$w_sf"
      ) &
      w_pids+=("$!")
    done

    trap 'kill "${w_pids[@]}" >/dev/null 2>&1 || true; wait 2>/dev/null || true; exit 130' INT TERM
    wait
  ) &
  pids+=("$!")

  # 4. Poll worker status files for live combined progress until all finish
  local running=1
  while [[ $running -eq 1 ]]; do
    running=0
    local sum_done=0 sum_total=0 sum_copied=0 sum_skipped=0 active_label=""
    local w_done w_total w_copied w_skipped w_state w_src

    for sf in "${status_files[@]}"; do
      [[ -r "$sf" ]] || continue
      IFS='|' read -r w_done w_total w_copied w_skipped w_state w_src < "$sf"
      sum_done=$((sum_done + ${w_done:-0}))
      sum_total=$((sum_total + ${w_total:-0}))
      sum_copied=$((sum_copied + ${w_copied:-0}))
      sum_skipped=$((sum_skipped + ${w_skipped:-0}))

      if [[ "$w_state" != "done" ]]; then
        running=1
        [[ -z "$active_label" ]] && active_label="$(basename "$w_src"): $w_state"
      fi
    done

    local pct=0
    [[ $sum_total -gt 0 ]] && pct=$((sum_done * 100 / sum_total))

    if [[ -t 1 ]]; then
      printf "\r\033[K[%d/%d] (%d%%) %s" "$sum_done" "$sum_total" "$pct" "${active_label:-working}"
    fi

    sleep 0.2
  done

  local final_done=0 final_total=0 final_copied=0 final_skipped=0
  local w_done w_total w_copied w_skipped w_state w_src
  for sf in "${status_files[@]}"; do
    [[ -r "$sf" ]] || continue
    IFS='|' read -r w_done w_total w_copied w_skipped w_state w_src < "$sf"
    final_done=$((final_done + ${w_done:-0}))
    final_total=$((final_total + ${w_total:-0}))
    final_copied=$((final_copied + ${w_copied:-0}))
    final_skipped=$((final_skipped + ${w_skipped:-0}))
  done

  pids=()
  if [[ -t 1 ]]; then
    printf "\r\033[K"
  fi
  echo "Done. Copied: $final_copied, Skipped (already exists): $final_skipped, Total matched: $final_total."
}

alias cp_today_imgs="cp_range_imgs 'today'"
alias cp_yday_imgs="cp_range_imgs 'yday'"
alias cp_lastwk_imgs="cp_range_imgs 'last wk'"
alias cp_lastmonth_imgs="cp_range_imgs 'last month'"
alias cp_last24hrs_imgs="cp_range_imgs '24 hours ago'"
