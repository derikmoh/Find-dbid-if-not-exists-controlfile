#!/usr/bin/env bash
set -euo pipefail

SEARCH_PATH="${1:-/}"
OUTFILE="${2:-dbid_audit_$(date +%F_%H%M%S).log}"

# مسیرهایی که معمولاً ارزش جست‌وجو دارند
PRUNE_DIRS=(
  /proc /sys /dev /run /tmp /var/tmp
)

echo "DBID scan started at: $(date)" | tee "$OUTFILE"
echo "Search path: $SEARCH_PATH" | tee -a "$OUTFILE"
echo "Output: $OUTFILE" | tee -a "$OUTFILE"
echo "----------------------------------------" | tee -a "$OUTFILE"

# ساخت عبارت prune
PRUNE_EXPR=""
for d in "${PRUNE_DIRS[@]}"; do
  PRUNE_EXPR+=" -path $d -o"
done
PRUNE_EXPR="${PRUNE_EXPR% -o}"

# فایل‌های محتمل
find "$SEARCH_PATH" \
  \( $PRUNE_EXPR \) -prune -o \
  -type f \( \
    -iname "*.bkp" -o -iname "*.bak" -o -iname "*.backup" -o \
    -iname "*.dbf" -o -iname "*.ctl" -o -iname "*.log" -o \
    -iname "*.arc" -o -iname "*.trc" -o -iname "*.txt" -o \
    -iname "*.lst" -o -iname "*.out" -o -iname "*.xml" -o \
    -iname "*.json" -o -iname "*.xml" -o -iname "*.cpf" -o \
    -iname "*.ora" -o -iname "*.pfile" -o -iname "*.spfile" \
  \) -print 2>/dev/null | while IFS= read -r f; do

  base=$(basename "$f")

  # 1) DBID در نام فایل
  if [[ "$base" =~ c-([0-9]+)- ]] || [[ "$base" =~ ([0-9]{8,}) ]]; then
    if [[ "$base" =~ c-([0-9]+)- ]]; then
      echo "[FILENAME] $f => DBID=${BASH_REMATCH[1]}" | tee -a "$OUTFILE"
    fi
  fi

  # 2) DBID داخل محتوای فایل
  if command -v strings >/dev/null 2>&1; then
    strings "$f" 2>/dev/null | awk '
      BEGIN{IGNORECASE=1}
      /DBID[[:space:]]*[:=][[:space:]]*[0-9]+/ {
        if (match($0, /DBID[[:space:]]*[:=][[:space:]]*[0-9]+/)) {
          print substr($0, RSTART, RLENGTH)
          exit
        }
      }
    ' | while IFS= read -r line; do
      [[ -n "$line" ]] && echo "[CONTENT] $f => $line" | tee -a "$OUTFILE"
    done
  fi

  # 3) جست‌وجوی الگوهای رایج در نام/متن RMAN
  if command -v grep >/dev/null 2>&1; then
    if grep -aEoi 'DBID[=: ][0-9]+' "$f" >/dev/null 2>&1; then
      match=$(grep -aEoi 'DBID[=: ][0-9]+' "$f" 2>/dev/null | head -n 1 || true)
      [[ -n "$match" ]] && echo "[RAW] $f => $match" | tee -a "$OUTFILE"
    fi
  fi

done

echo "----------------------------------------" | tee -a "$OUTFILE"
echo "DBID scan finished at: $(date)" | tee -a "$OUTFILE"
echo "If nothing was found, check RMAN catalog, backup logs, and filenames of autobackups." | tee -a "$OUTFILE"
