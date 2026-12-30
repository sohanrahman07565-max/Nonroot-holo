#!/system/bin/sh
# MT Manager | DARK MODS
dm_p=$(printf '\033[1;95m')
dm_c=$(printf '\033[1;96m')
dm_g=$(printf '\033[1;92m')
dm_r=$(printf '\033[1;91m')
dm_z=$(printf '\033[0m')
dm_error() { printf '\r\033[2K%s[!] %s%s\n' "$dm_r" "$1" "$dm_z" >&2; }
dm_size() {
  set -- $(stty size 2>/dev/null)
  dh=$1
  dw=$2
  case $dh in ''|*[!0-9]*|0) dh=$LINES;; esac
  case $dw in ''|*[!0-9]*|0) dw=$COLUMNS;; esac
  case $dh in ''|*[!0-9]*|0) dh=22;; esac
  case $dw in ''|*[!0-9]*|0) dw=40;; esac
  dw=$((dw-1))
  [ "$dw" -ge 11 ] || dw=11
}
dm_repeat() {
  ds=''
  di=0
  while [ "$di" -lt "$2" ]; do ds="$ds$1"; di=$((di+1)); done
}
dm_center() {
  printf '%*s%s%s%s%*s' "$(((dw-$2)/2))" '' "$3" "$1" "$dm_z" "$(((dw-$2+1)/2))" ''
}
dm_header() {
  printf '\033[2J\033[H'
  if [ "$dh" -ge 20 ] && [ "$dw" -ge 24 ]; then
    dm_repeat '━' "$((dw-2))"
    printf '\033[8m%s╭%s╮%s\r\n' "$dm_p" "$ds" "$dm_z"
    printf '\r\033[K\033[8m'
    dm_center '◆  D A R K   M O D S  ◆' 23 "$dm_c"
    printf '\r\n\033[0m'
    printf '\r\033[K\033[8m'
    dm_center 'HOLOGRAM  •  AUTO MODE' 22 "$dm_p"
    printf '\r\n\033[0m'
    printf '\033[8m%s╰%s╯%s\033[0m\r\n' "$dm_p" "$ds" "$dm_z"
    printf '\r\033[K\033[8m'
    dm_center 'FREE FIRE MAX' 13 "$dm_c"
    printf '\r\n\033[0m\r\n'
  else
    printf '\r\033[K\033[8m'
    dm_center 'DARK MODS' 9 "$dm_c"
    printf '\r\n\033[0m'
  fi
}
dm_row() {
  label=$2
  if [ "$dw" -lt 35 ]; then
    case "$1" in
      0) label=Locate;; 1) label=Backup;; 2) label=Find;; 3) label=Apply;;
      4) label=Verify;; 5) label=Write;;
    esac
  fi
  if [ "$3" = done ]; then color=$dm_g; mark='✓'; else color=$dm_c; mark='›'; fi
  if [ "$dw" -ge 20 ]; then
    printf '\033[8m%s  %s  %-*s\033[0m%s%02d / 06  %s' "$color" "$mark" "$((dw-14))" "$label" "$dm_p" "$(($1+1))" "$dm_z"
  else
    printf '\033[8m%s %s %-*s\033[0m%s' "$color" "$mark" "$((dw-3))" "$label" "$dm_z"
  fi
}
dm_render() {
  # Reset concealment before painting each color in this render only.
  dm_p="$dm_z$dm_p"
  dm_c="$dm_z$dm_c"
  dm_g="$dm_z$dm_g"
  if [ "$1" -eq 0 ]; then
    dm_header
  else
    printf '\r\033[1A\033[2K'
    dm_row "$(($1-1))" "$dm_previous" done
    printf '\r\033[1B\033[2K'
  fi
  if [ "$1" -lt 6 ]; then
    dm_row "$1" "$2" active
    printf '\r\n'
  fi
  span=$((dw-10))
  filled=$((span*$1/6))
  dm_repeat '━' "$filled"
  full=$ds
  dm_repeat '─' "$((span-filled))"
  printf '  %s%s%s%s%s  %3d%%  %s' "$dm_g" "$full" "$dm_p" "$ds" "$dm_c" "$((100*$1/6))" "$dm_z"
  if [ "$1" -eq 6 ]; then
    printf '\r\n'
    dm_repeat '─' "$dw"
    if [ "$dh" -ge 20 ]; then
      printf '%s%s%s\r\n' "$dm_p" "$ds" "$dm_z"
    fi
    dm_center 'COMPLETED' 9 "$dm_g"
    if [ "$dh" -ge 20 ]; then
      printf '\r\n%s%s%s' "$dm_p" "$ds" "$dm_z"
    fi
  fi
  printf '\r'
}
dm_step() {
  if [ "$1" -eq 0 ]; then dm_size; fi
  printf '%s' "$(dm_render "$1" "$2")"
  dm_previous=$2
}

# —— encoded config (base64) ——
_e1="Y29tLmR0cy5mcmVlZmlyZW1heA=="
_e2="c3BsaXRfYXNzZXRfcGFja19pbnN0YWxsX3RpbWUuYXBr"
_e3="L3NkY2FyZC9hcGt3b3Jr"
_e4="MjE2YTcxMTNiN2YxYmM3NGViMjI4OWQ0N2YyYTQwNmQ="
_e5="YjFmZTYzZGEyYWNjZWY2NGE4MmRkZTg2MTYyZGViOTk="
_e6="YXNzZXRzL2Jpbi9EYXRhLw=="
_d() { printf '%s' "$1" | base64 -d 2>/dev/null; }
PKG=$(_d "$_e1")
APK_NAME=$(_d "$_e2")
W=$(_d "$_e3")
A=$(_d "$_e4")
B=$(_d "$_e5")
PREF=$(_d "$_e6")
OFF=16
LEN=32

mkdir -p "$W"
WORK="$W/work.apk"
BAK="$W/orig.apk"
LA="$W/a.list"
LB="$W/b.list"
FA="$W/aname"
FB="$W/bname"

fail() { dm_error "$1"; cp -f "$BAK" "$WORK" 2>/dev/null; exit 1; }

dm_step 0 "Locating game files"
SRC=$(pm path "$PKG" 2>/dev/null \
      | sed -n "s|^package:\(.*/$APK_NAME\)\$|\1|p" | head -n1)
[ -n "$SRC" ] || SRC=$(ls -t /data/app/*/"$PKG"-*/"$APK_NAME" 2>/dev/null | head -n1)
[ -n "$SRC" ] || { dm_error "split apk not found"; exit 1; }
[ -f "$SRC" ] || { dm_error "not a file: $SRC"; exit 1; }
[ "$(dd if="$SRC" bs=1 count=2 2>/dev/null)" = "PK" ] || { dm_error "not a zip: $SRC"; exit 1; }

dm_step 1 "Creating backup"
su -c "cp -f '$SRC' '$BAK'" || exit 1
cp -f "$BAK" "$WORK"             || exit 1
S1=$(stat -c %s "$WORK")

dm_step 2 "Finding asset entries"
grep -abo "$PREF$A" "$WORK" | cut -d: -f1 > "$LA"
grep -abo "$PREF$B" "$WORK" | cut -d: -f1 > "$LB"
CA=$(wc -l < "$LA"); CB=$(wc -l < "$LB")
[ "$CA" -gt 0 ] && [ "$CA" = "$CB" ] || fail "hit mismatch"

dm_step 3 "Applying changes"
printf '%s' "$A" > "$FA" || fail "temp a"
printf '%s' "$B" > "$FB" || fail "temp b"
[ "$(stat -c %s "$FA")" = "$LEN" ] || fail "temp a size"
[ "$(stat -c %s "$FB")" = "$LEN" ] || fail "temp b size"
N=0
while read -r o; do
  [ -n "$o" ] || continue
  dd if="$FB" of="$WORK" bs=1 seek=$((o+OFF)) count=$LEN conv=notrunc 2>/dev/null || fail "dd a@$o"
  N=$((N+1))
done < "$LA"
while read -r o; do
  [ -n "$o" ] || continue
  dd if="$FA" of="$WORK" bs=1 seek=$((o+OFF)) count=$LEN conv=notrunc 2>/dev/null || fail "dd b@$o"
  N=$((N+1))
done < "$LB"

dm_step 4 "Verifying package"
S2=$(stat -c %s "$WORK")
[ "$S1" = "$S2" ] || fail "size $S1 -> $S2"
if command -v unzip >/dev/null 2>&1; then
  unzip -t "$WORK" >/dev/null 2>&1 || fail "zip corrupt"
fi
unzip -l "$WORK" 2>/dev/null | grep -i "$PREF" >/dev/null || fail "names not listed"
unzip -l "$WORK" 2>/dev/null | grep -c "$A" >/dev/null || fail "A gone"

dm_step 5 "Writing package"
su -c "cat '$WORK' > '$SRC'" || fail "write back"
su -c "stat -c '%s %U %a' '$SRC'" >/dev/null
dm_step 6
printf '\n'

rm -f "$WORK" "$BAK" "$LA" "$LB" "$FA" "$FB"
rmdir "$W" 2>/dev/null
