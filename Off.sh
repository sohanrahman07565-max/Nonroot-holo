#!/system/bin/sh
# EDITED INSTALLER  —  sh edited.sh   (root grant dorkar)
# Kaj: shudhu EDITED file install kore.
# ORIG thakle oi ORIG theke EDIT banay; ORIG na thakle prothome MAIN backup kore, tarpor EDIT banay.
# ORIG / EDIT / GUARD main.sh er sathe shared — same hidden dir.

PKG="com.dts.freefiremax"
APK_NAME="split_asset_pack_install_time.apk"
A="216a7113b7f1bc74eb2289d47f2a406d"
B="b1fe63da2accef64a82dde86162deb99"
PREF="assets/bin/Data/"
OFF=16
LEN=32

echo "[0/5] hidden dir"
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

put() {   # $1 = backup file theke SRC e likhe verify
  su -c "am force-stop $PKG"
  su -c "cat '$1' > '$SRC'" || fail "write"
  [ "$(h "$SRC")" = "$(h "$1")" ] || fail "verify"
}

build_edited() {   # ORIG theke EDIT banay + verify
  echo "[build] patching"
  rm -f "$WORK"
  cp -f "$ORIG" "$WORK" || fail "copy"
  S1=$(stat -c %s "$WORK")

  grep -abo "$PREF$A" "$WORK" | cut -d: -f1 > "$LA"
  grep -abo "$PREF$B" "$WORK" | cut -d: -f1 > "$LB"
  CA=$(wc -l < "$LA"); CB=$(wc -l < "$LB")
  echo "     hits A=$CA B=$CB"
  [ "$CA" -gt 0 ] && [ "$CA" = "$CB" ] || fail "hit mismatch"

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
  echo "     patched $N"

  S2=$(stat -c %s "$WORK")
  [ "$S1" = "$S2" ] || fail "size $S1 -> $S2"
  if command -v unzip >/dev/null 2>&1; then
    unzip -t "$WORK" >/dev/null 2>&1 || fail "zip corrupt"
  fi
  unzip -l "$WORK" 2>/dev/null | grep -i "$PREF" || fail "names not listed"
  unzip -l "$WORK" 2>/dev/null | grep -c "$A" >/dev/null || fail "A gone"

  cp -f "$WORK" "$EDIT" || fail "save"
  [ "$(h "$EDIT")" = "$(h "$WORK")" ] || fail "edit verify"
  rm -f "$WORK" "$LA" "$LB" "$FA" "$FB"
  echo "     edited backup ready"
}

echo "[1/5] locate apk"
SRC=$(pm path "$PKG" 2>/dev/null \
      | sed -n "s|^package:\(.*/$APK_NAME\)\$|\1|p" | head -n1)
[ -n "$SRC" ] || SRC=$(ls -t /data/app/*/"$PKG"-*/"$APK_NAME" 2>/dev/null | head -n1)
[ -n "$SRC" ] || { echo "!! split apk not found"; exit 1; }
[ -f "$SRC" ] || { echo "!! not a file: $SRC"; exit 1; }
[ "$(dd if="$SRC" bs=1 count=2 2>/dev/null)" = "PK" ] || { echo "!! not a zip: $SRC"; exit 1; }
echo "     $SRC"

echo "[2/5] check parent dir"
DIRP=$(dirname "$SRC")
GD=$(cat "$GUARD" 2>/dev/null)
if [ -z "$GD" ]; then
  echo "$DIRP" > "$GUARD"
  echo "     remembered"
elif [ "$GD" != "$DIRP" ]; then
  echo "     path changed, wiping old backup"
  rm -f "$ORIG" "$EDIT" "$WORK" "$LA" "$LB" "$FA" "$FB"
  echo "$DIRP" > "$GUARD"
else
  echo "     unchanged"
fi

MS=$(h "$SRC")

echo "[3/5] pair check"
if [ -f "$ORIG" ] && [ -f "$EDIT" ]; then
  MO=$(h "$ORIG"); ME=$(h "$EDIT")
  if [ -n "$ME" ] && [ "$MS" = "$ME" ]; then
    echo "     already edited installed"
    exit 0
  fi
  if [ -n "$MO" ] && [ "$MS" = "$MO" ]; then
    echo "     main -> putting edited"
    put "$EDIT"
    echo "DONE. edited installed"
    exit 0
  fi
  echo "     unknown apk, refreshing pair"
  rm -f "$ORIG" "$EDIT"
fi

echo "[4/5] ensure main backup"
if [ ! -f "$ORIG" ]; then
  su -c "cp -f '$SRC' '$ORIG' && chmod 0644 '$ORIG'" || fail "backup main"
  [ "$(h "$ORIG")" = "$MS" ] || fail "backup verify"
else
  echo "     main backup already present"
fi
[ -f "$EDIT" ] || build_edited

echo "[5/5] install edited"
[ "$(h "$SRC")" = "$(h "$EDIT")" ] || put "$EDIT"
echo "DONE. edited installed"