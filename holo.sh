#!/system/bin/sh
# MT Manager terminal: sh swap.sh   (root grant dorkar)
# 1st run: original + edited save kore edited install | erpor pala kore shudhu replace
# parent hashed dir change hole backup wipe + notun backup

PKG="com.dts.freefiremax"
APK_NAME="split_asset_pack_install_time.apk"
A="216a7113b7f1bc74eb2289d47f2a406d"
B="b1fe63da2accef64a82dde86162deb99"
PREF="assets/bin/Data/"
OFF=16
LEN=32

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

echo "[1/7] locate apk"
SRC=$(pm path "$PKG" 2>/dev/null \
      | sed -n "s|^package:\(.*/$APK_NAME\)\$|\1|p" | head -n1)
[ -n "$SRC" ] || SRC=$(ls -t /data/app/*/"$PKG"-*/"$APK_NAME" 2>/dev/null | head -n1)
[ -n "$SRC" ] || { echo "!! split apk not found"; exit 1; }
[ -f "$SRC" ] || { echo "!! not a file: $SRC"; exit 1; }
[ "$(dd if="$SRC" bs=1 count=2 2>/dev/null)" = "PK" ] || { echo "!! not a zip: $SRC"; exit 1; }
echo "     $SRC"

echo "[2/7] check parent dir"
DIRP=$(dirname "$SRC")
GD=$(cat "$GUARD" 2>/dev/null)
if [ -z "$GD" ]; then
  echo "$DIRP" > "$GUARD"
  echo "     remembered"
elif [ "$GD" != "$DIRP" ]; then
  echo "     path changed, wiping old backup"
  rm -f "$ORIG" "$EDIT" "$LA" "$LB" "$FA" "$FB" "$WORK"
  echo "$DIRP" > "$GUARD"
else
  echo "     unchanged"
fi

echo "[3/7] which one is installed?"
MS=$(h "$SRC")
MO=$([ -f "$ORIG" ] && h "$ORIG")
ME=$([ -f "$EDIT" ] && h "$EDIT")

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

# ---------- first run only ----------
echo "[4/7] no pair yet, saving both"
if [ -f "$EDIT" ]; then
  echo "     unknown file, refreshing main then installing edited"
  su -c "cp -f '$SRC' '$ORIG' && chmod 0644 '$ORIG'" || exit 1
  su -c "am force-stop $PKG"
  su -c "cat '$EDIT' > '$SRC'" || fail "install edited"
  echo "DONE. edited installed"
  exit 0
fi

su -c "cp -f '$SRC' '$ORIG' && chmod 0644 '$ORIG'" || exit 1
[ "$(h "$ORIG")" = "$MS" ] || fail "main verify"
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

echo "[5/7] verify"
S2=$(stat -c %s "$WORK")
[ "$S1" = "$S2" ] || fail "size $S1 -> $S2"
if command -v unzip >/dev/null 2>&1; then
  unzip -t "$WORK" >/dev/null 2>&1 || fail "zip corrupt"
fi
unzip -l "$WORK" 2>/dev/null | grep -i "$PREF" || fail "names not listed"
unzip -l "$WORK" 2>/dev/null | grep -c "$A" >/dev/null || fail "A gone"

echo "[6/7] save edited"
cp -f "$WORK" "$EDIT" || fail "save"
[ "$(h "$EDIT")" = "$(h "$WORK")" ] || fail "edit verify"

echo "[7/7] install edited"
su -c "am force-stop $PKG"
su -c "cat '$WORK' > '$SRC'" || fail "write back"
su -c "stat -c '%s %U %a' '$SRC'"
rm -f "$WORK" "$LA" "$LB" "$FA" "$FB"
echo "DONE. pair saved, edited installed"