#!/usr/bin/env bash
# Upscale + normalise every wallpaper in a folder to one target resolution.
#
# Uses Real-ESRGAN (ncnn/Vulkan) for small images and ImageMagick (Lanczos)
# for the final exact-size crop/scale. Originals are kept in <folder>/originals/.
#
# Usage:
#   upscale-wallpapers.sh [options]
#
# Options:
#   -f, --folder PATH   wallpaper folder          (default: ~/wallpapers)
#   -t, --target WxH    output resolution         (default: 3840x2160)
#   -g, --gpu N         Vulkan GPU id             (default: 1 = NVIDIA here)
#   -m, --model NAME    Real-ESRGAN model         (default: realesrgan-x4plus)
#       --no-ai         skip Real-ESRGAN, use Lanczos only
#       --force         process files that already match the target
#   -n, --dry-run       show what would happen, change nothing
#   -h, --help          show this help

set -euo pipefail

FOLDER="${WALLPAPERS_DIR:-$HOME/wallpapers}"
TARGET="3840x2160"
GPU="1"
MODEL="realesrgan-x4plus"
USE_AI=1
FORCE=0
DRY_RUN=0

usage() {
    sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'
}

die() {
    printf 'error: %s\n' "$*" >&2
    exit 1
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -f|--folder) FOLDER="${2:?missing path}"; shift 2 ;;
        -t|--target) TARGET="${2:?missing WxH}"; shift 2 ;;
        -g|--gpu)    GPU="${2:?missing GPU id}"; shift 2 ;;
        -m|--model)  MODEL="${2:?missing model name}"; shift 2 ;;
        --no-ai)     USE_AI=0; shift ;;
        --force)     FORCE=1; shift ;;
        -n|--dry-run) DRY_RUN=1; shift ;;
        -h|--help)   usage; exit 0 ;;
        *)           die "unknown option: $1 (try --help)" ;;
    esac
done

[[ "$TARGET" =~ ^([0-9]+)x([0-9]+)$ ]] || die "target must look like 3840x2160"
WIDTH="${BASH_REMATCH[1]}"
HEIGHT="${BASH_REMATCH[2]}"
(( WIDTH > 0 && HEIGHT > 0 )) || die "target must be positive"

FOLDER="${FOLDER%/}"
[[ -d "$FOLDER" ]] || die "folder not found: $FOLDER"

command -v magick >/dev/null 2>&1 || die "ImageMagick (magick) is not installed"

AI_OK=0
if (( USE_AI )) && command -v realesrgan-ncnn-vulkan >/dev/null 2>&1; then
    AI_OK=1
elif (( USE_AI )); then
    printf 'warning: realesrgan-ncnn-vulkan not found, using Lanczos only\n' >&2
fi

BACKUP="$FOLDER/originals"
WORK_DIR=""
COUNT_OK=0
COUNT_SKIP=0
COUNT_FAIL=0

cleanup() {
    if [[ -n "${WORK_DIR:-}" && -d "$WORK_DIR" ]]; then
        rm -rf "$WORK_DIR"
    fi
    return 0
}
trap cleanup EXIT

if (( ! DRY_RUN )); then
    mkdir -p "$BACKUP"
    WORK_DIR="$(mktemp -d "$FOLDER/.upscale-work.XXXXXX")"
fi

printf 'folder: %s\ntarget: %sx%s\nbackup: %s\n\n' "$FOLDER" "$WIDTH" "$HEIGHT" "$BACKUP"

while IFS= read -r -d '' file; do
    name="$(basename "$file")"
    extension="${name##*.}"
    lower_ext="${extension,,}"

    dimensions="$(magick identify -format '%w %h' "$file[0]" 2>/dev/null || true)"
    if [[ ! "$dimensions" =~ ^([0-9]+)\ ([0-9]+)$ ]]; then
        printf 'skip   %-32s (unreadable image)\n' "$name"
        ((COUNT_FAIL++)) || true
        continue
    fi
    src_w="${BASH_REMATCH[1]}"
    src_h="${BASH_REMATCH[2]}"

    if (( ! FORCE )) && (( src_w == WIDTH && src_h == HEIGHT )); then
        printf 'skip   %-32s already %sx%s\n' "$name" "$WIDTH" "$HEIGHT"
        ((COUNT_SKIP++)) || true
        continue
    fi

    # How much do we need to grow to cover the target?
    need="$(awk -v w="$WIDTH" -v h="$HEIGHT" -v sw="$src_w" -v sh="$src_h" \
        'BEGIN { a=w/sw; b=h/sh; printf "%.3f", (a>b?a:b) }')"
    use_ai_here=0
    if (( AI_OK )) && awk -v n="$need" 'BEGIN { exit !(n >= 1.2) }'; then
        use_ai_here=1
    fi

    action="Lanczos"
    (( use_ai_here )) && action="Real-ESRGAN x4 + Lanczos"
    printf '%-6s %-32s %sx%s -> %sx%s  (%s)\n' \
        "$([[ $DRY_RUN -eq 1 ]] && echo would || echo ok)" \
        "$name" "$src_w" "$src_h" "$WIDTH" "$HEIGHT" "$action"

    (( DRY_RUN )) && { ((COUNT_OK++)) || true; continue; }

    input="$file"
    if (( use_ai_here )); then
        ai_output="$WORK_DIR/ai.${name%.*}.png"
        if realesrgan-ncnn-vulkan \
            -i "$file" -o "$ai_output" -s 4 -n "$MODEL" -g "$GPU" -f png \
            >/dev/null 2>&1 && [[ -s "$ai_output" ]]; then
            input="$ai_output"
        else
            printf 'warn   %-32s Real-ESRGAN failed, falling back to Lanczos\n' "$name"
        fi
    fi

    # Keep the original safe once. Never overwrite an earlier backup.
    if [[ ! -e "$BACKUP/$name" ]]; then
        cp -p "$file" "$BACKUP/$name"
    fi

    output="$WORK_DIR/out.$extension"
    quality=()
    case "$lower_ext" in
        jpg|jpeg) quality=(-quality 95 -sampling-factor 4:2:0) ;;
        png)      quality=(-define png:compression-level=9) ;;
        webp)     quality=(-quality 95) ;;
        tif|tiff) quality=(-compress lzw) ;;
    esac

    if magick "$input" \
        -auto-orient \
        -colorspace sRGB \
        -background black -alpha remove -alpha off \
        -filter Lanczos \
        -resize "${WIDTH}x${HEIGHT}^" \
        -gravity center \
        -extent "${WIDTH}x${HEIGHT}" \
        "${quality[@]}" \
        "$output" 2>/dev/null; then
        mv -f "$output" "$file"
        ((COUNT_OK++)) || true
    else
        printf 'fail   %-32s could not write output\n' "$name"
        ((COUNT_FAIL++)) || true
    fi
done < <(find "$FOLDER" -maxdepth 1 -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \
       -o -iname '*.webp' -o -iname '*.bmp' -o -iname '*.tif' -o -iname '*.tiff' \) \
    -print0 | sort -z)

printf '\ndone: %d processed, %d skipped, %d failed\n' "$COUNT_OK" "$COUNT_SKIP" "$COUNT_FAIL"
(( DRY_RUN )) || printf 'originals: %s\n' "$BACKUP"
