#!/usr/bin/env bash
# dlsort — watches ~/Downloads, sorts into ~/home folders
# deps: inotify-tools  →  pacman -S inotify-tools
# RAM: ~2-4MB

WATCH_DIR="${DLSORT_WATCH:-$HOME/Downloads}"
BASE_DIR="${DLSORT_BASE:-$HOME}"
LOG="${DLSORT_LOG:-1}"

# ── Extension → Folder (under $HOME) ──────────────────────────────────────
declare -A EXT_MAP=(
  # Pictures
  [jpg]="Pictures"  [jpeg]="Pictures" [png]="Pictures"  [gif]="Pictures"
  [webp]="Pictures" [svg]="Pictures"  [bmp]="Pictures"  [ico]="Pictures"
  [heic]="Pictures" [avif]="Pictures" [tiff]="Pictures" [raw]="Pictures"

  # Videos
  [mp4]="Videos"  [mkv]="Videos"  [avi]="Videos"  [mov]="Videos"
  [webm]="Videos" [flv]="Videos"  [wmv]="Videos"  [m4v]="Videos"

  # Music
  [mp3]="Music"  [flac]="Music"  [ogg]="Music"  [wav]="Music"
  [m4a]="Music"  [opus]="Music"  [aac]="Music"  [wma]="Music"

  # Documents
  [pdf]="Documents"  [doc]="Documents"  [docx]="Documents"
  [odt]="Documents"  [xls]="Documents"  [xlsx]="Documents"
  [csv]="Documents"  [ppt]="Documents"  [pptx]="Documents"
  [txt]="Documents"  [md]="Documents"   [rtf]="Documents"
  [epub]="Documents" [mobi]="Documents"

  # Archives
  [zip]="Archives"  [tar]="Archives"  [gz]="Archives"
  [bz2]="Archives"  [xz]="Archives"   [7z]="Archives"
  [rar]="Archives"  [zst]="Archives"  [lz4]="Archives"
  [tgz]="Archives"  [lzma]="Archives"

  # Code
  [py]="Code"    [js]="Code"    [sh]="Code"    [rs]="Code"
  [c]="Code"     [cpp]="Code"   [h]="Code"     [go]="Code"
  [java]="Code"  [html]="Code"  [css]="Code"   [json]="Code"
  [yaml]="Code"  [toml]="Code"  [lua]="Code"   [rb]="Code"
  [php]="Code"   [sql]="Code"   [xml]="Code"

  # Everything else → Misc
  [deb]="Misc"     [rpm]="Misc"   [appimage]="Misc"
  [exe]="Misc"     [msi]="Misc"   [dmg]="Misc"
  [ttf]="Misc"     [otf]="Misc"   [woff]="Misc"  [woff2]="Misc"
  [torrent]="Misc" [iso]="Misc"   [img]="Misc"
)

SKIP_PATTERNS=("*.part" "*.crdownload" "*.tmp" "*.download" ".*.sw?" ".*")

# ── Helpers ────────────────────────────────────────────────────────────────
log() { [[ "$LOG" == "1" ]] && echo "[$(date '+%H:%M:%S')] $*"; }

should_skip() {
  local f="$1"
  for pat in "${SKIP_PATTERNS[@]}"; do
    case "$f" in $pat) return 0 ;; esac
  done
  return 1
}

sort_file() {
  local filepath="$1"
  local filename
  filename=$(basename "$filepath")

  [[ -d "$filepath" ]] && return
  [[ -L "$filepath" ]] && return
  should_skip "$filename" && return

  local ext="${filename##*.}"
  [[ "$ext" == "$filename" ]] && ext="none"
  ext="${ext,,}"

  local folder="${EXT_MAP[$ext]:-Misc}"
  local dest="$BASE_DIR/$folder"
  mkdir -p "$dest"

  local destpath="$dest/$filename"
  if [[ -e "$destpath" ]]; then
    local base="${filename%.*}"
    local stamp; stamp=$(date +%s)
    [[ "$ext" == "none" ]] \
      && destpath="$dest/${base}_${stamp}" \
      || destpath="$dest/${base}_${stamp}.${ext}"
  fi

  mv -- "$filepath" "$destpath" && log "$filename  →  ~/$folder/"
}

sort_existing() {
  log "Sorting existing files in $WATCH_DIR ..."
  local count=0
  while IFS= read -r -d '' f; do
    sort_file "$f"; ((count++))
  done < <(find "$WATCH_DIR" -maxdepth 1 -type f -print0)
  log "Done. $count file(s) processed."
}

watch_mode() {
  sort_existing
  log "Watching $WATCH_DIR ..."
  inotifywait -m -q \
    -e close_write \
    -e moved_to \
    --format '%w%f' \
    "$WATCH_DIR" 2>/dev/null | \
  while IFS= read -r fp; do
    sort_file "$fp"
  done
}

usage() {
  cat <<HELP
dlsort — watches ~/Downloads, sorts into ~/home folders

Usage:
  dlsort [--watch]     Watch + sort (default)
  dlsort --sort-now    One-shot, then exit

Env:
  DLSORT_WATCH   Source dir  (default: ~/Downloads)
  DLSORT_BASE    Dest base   (default: ~)
  DLSORT_LOG     0 = silent  (default: 1)

Dest folders:
  Pictures  Videos  Music  Documents  Archives  Code  Misc
HELP
}

case "${1:-}" in
  --sort-now|-s) sort_existing ;;
  --watch|-w|"") watch_mode ;;
  --help|-h)     usage ;;
  *) echo "Unknown: $1"; usage; exit 1 ;;
esac
