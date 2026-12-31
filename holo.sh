#!/system/bin/sh
# MT Manager terminal: sh swap.sh   (root grant dorkar)
# path change: wipe + correct rebuild (detect kore, double-swap noy)

PKG="com.dts.freefiremax"
APK_NAME="split_asset_pack_install_time.apk"
A="216a7113b7f1bc74eb2289d47f2a406d"
B="b1fe63da2accef64a82dde86162deb99"
PREF="assets/bin/Data/"
OFF=16
LEN=32
JOBS=12

echo "[0/7] hidden dir"
W=""
for d in /data/misc/.apkstage /data/system/.apkstage /data/vendor/.apkstage; do
  su -c "mkdir -p '$d' && chmod 0777 '$d'" 2>/dev/null
  if [ -d "$d" ] && [ -w "$d" ]; then W="$d"; break; fi
done
[ -n "$W" ] || { echo "!! no writable hidden dir"; exit 1; }

WORK="$W/work"
ORIG="$W/original"
EDIT="$W/edited"
GUARD="$W/guard"
LA="$W/a.list"
LB="$W/b.list"
FA="$W/aname"
FB="$W/bname"
MSF="$W/h.ms"; MOF="$W/h.mo"; MEF="$W/h.me"
TGT=""

if command -v md5sum >/dev/null 2>&1; then
  h() { md5sum "$1" 2>/dev/null | cut -d' ' -f1; }
else
  h() { cksum "$1" 2>/dev/null; }
fi

fail() {
  echo "!! $1"
  [ -f "$ORIG" ] && su -c "cat '$ORIG' > '$SRC'" 2>/dev/null
  exit 1
}

P=0
put() {
  dd if="$1" of="$TGT" bs=1 seek="$2" count=$LEN conv=notrunc 2>/dev/null &
  P=$((P+1))
  if [ "$P" -ge "$JOBS" ]; then wait; P=0; fi
}

# 0 = edited, 1 = original/unknown
detect() {
  _f="$1"; _o=$(grep -abo "$PREF$A" "$_f" 2>/dev/null | head -n1 | cut -d: -f1)
  if [ -n "$_o" ]; then
    [ "$(dd if="$_f" bs=1 skip=$((_o+OFF)) count=$LEN 2>/dev/null)" = "$B" ] && return 0
  fi
  _o=$(grep -abo "$PREF$B" "$_f" 2>/dev/null | head -n1 | cut -d: -f1)
  if [ -n "$_o" ]; then
    [ "$(dd if="$_f" bs=1 skip=$((_o+OFF)) count=$LEN 2>/dev/null)" = "$A" ] && return 0
  fi
  return 1
}

patch_file() {
  TGT="$1"
  grep -abo "$PREF$A" "$TGT" | cut -d: -f1 > "$LA"
  grep -abo "$PREF$B" "$TGT" | cut -d: -f1 > "$LB"
  CA=$(wc -l < "$LA"); CB=$(wc -l < "$LB")
  echo "     hits A=$CA B=$CB"
  [ "$CA" -gt 0 ] && [ "$CA" = "$CB" ] || return 1
  while read -r o; do [ -n "$o" ] && put "$FB" $((o+OFF)); done < "$LA"
  while read -r o; do [ -n "$o" ] && put "$FA" $((o+OFF)); done < "$LB"
  wait
  return 0
}

verify() {
  V="$1"
  [ "$(stat -c %s "$V")" = "$SZ" ] || return 1
  if command -v unzip >/dev/null 2>&1; then
    unzip -t "$V" >/dev/null 2>&1 || return 1
  fi
  unzip -l "$V" 2>/dev/null | grep -qi "$PREF" || return 1
  unzip -l "$V" 2>/dev/null | grep -q "$A" || return 1
  return 0
}

echo "[1/7] locate apk"
SRC=$(pm path "$PKG" 2>/dev/null \
      | sed -n "s|^package:\(.*/$APK_NAME\)\$|\1|p" | head -n1)
[ -n "$SRC" ] || SRC=$(ls -t /data/app/*/"$PKG"-*/"$APK_NAME" 2>/dev/null | head -n1)
[ -n "$SRC" ] || { echo "!! split apk not found"; exit 1; }
[ -f "$SRC" ] || { echo "!! not a file: $SRC"; exit 1; }
[ "$(dd if="$SRC" bs=1 count=2 2>/dev/null)" = "PK" ] || { echo "!! not a zip: $SRC"; exit 1; }
SZ=$(stat -c %s "$SRC")
echo "     $SRC"

echo "[2/7] check parent dir"
DIRP=$(dirname "$SRC")
GD=$(cat "$GUARD" 2>/dev/null)
FRESH=0
if [ -z "$GD" ]; then
  echo "$DIRP" > "$GUARD"
  echo "     remembered"
elif [ "$GD" != "$DIRP" ]; then
  echo "     path changed -> wipe + rebuild"
  rm -f "$ORIG" "$EDIT" "$LA" "$LB" "$FA" "$FB" "$WORK"
  echo "$DIRP" > "$GUARD"
  FRESH=1
else
  echo "     unchanged"
fi

echo "[3/7] which one is installed?"
if [ "$FRESH" = 0 ]; then
  h "$SRC" > "$MSF" &
  [ -f "$ORIG" ] && h "$ORIG" > "$MOF" &
  [ -f "$EDIT" ] && h "$EDIT" > "$MEF" &
  wait
  MS=$(cat "$MSF" 2>/dev/null)
  MO=$(cat "$MOF" 2>/dev/null)
  ME=$(cat "$MEF" 2>/dev/null)

  if [ -n "$MO" ] && [ "$MS" = "$MO" ]; then
    echo "     main -> putting edited"
    su -c "am force-stop $PKG"
    su -c "cat '$EDIT' > '$SRC'" || fail "install edited"
    [ "$(h "$SRC")" = "$ME" ] || fail "verify"
    echo "DONE. edited installed"
    exit 0
  fi

  if [ -n "$ME" ] && [ "$MS" = "$ME" ]; then
    echo "     edited -> putting main"
    su -c "am force-stop $PKG"
    su -c "cat '$ORIG' > '$SRC'" || fail "install main"
    [ "$(h "$SRC")" = "$MO" ] || fail "verify"
    echo "DONE. main installed"
    exit 0
  fi
  echo "     unknown, rebuilding pair"
else
  echo "     fresh, rebuilding pair"
fi

echo "[4/7] build pair"
cp -f "$SRC" "$WORK" || fail "copy"
if detect "$WORK"; then
  CUR=edit
else
  CUR=main
fi
echo "     current is $CUR"
patch_file "$WORK" || fail "patch"

echo "[5/7] verify"
verify "$WORK" || fail "bad result"

echo "[6/7] save + install (parallel)"
if [ "$CUR" = "edit" ]; then
  cp -f "$WORK" "$ORIG" & C=$!
  su -c "cp -f '$SRC' '$EDIT' && chmod 0644 '$EDIT'" & S=$!
else
  cp -f "$WORK" "$EDIT" & C=$!
  su -c "cp -f '$SRC' '$ORIG' && chmod 0644 '$ORIG'" & S=$!
fi
su -c "am force-stop $PKG"
su -c "cat '$WORK' > '$SRC'" & I=$!
wait $C; RC=$?
wait $S; RS=$?
wait $I; RI=$?
[ "$RC" = 0 ] || fail "save"
[ "$RS" = 0 ] || fail "save 2"
[ "$RI" = 0 ] || fail "write back"

echo "[7/7] final check"
h "$SRC" > "$W/v1" & h "$WORK" > "$W/v2" &
[ -f "$ORIG" ] && h "$ORIG" > "$W/v3" &
[ -f "$EDIT" ] && h "$EDIT" > "$W/v4" &
wait
[ "$(cat "$W/v1")" = "$(cat "$W/v2")" ] || fail "install verify"
[ "$(cat "$W/v3")" = "$(cat "$W/v4")" ] && echo "     !! orig == edited" || echo "     pair ok"

su -c "stat -c '%s %U %a' '$SRC'"
rm -f "$WORK" "$LA" "$LB" "$FA" "$FB" "$MSF" "$MOF" "$MEF" "$W"/v1 "$W"/v2 "$W"/v3 "$W"/v4
echo "DONE. installed $CUR"