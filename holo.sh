#!/system/bin/sh
# MT Manager terminal: sh swap.sh   (root grant দরকার)
# TOGGLE: 1st run = original + patch | 2nd run = original ফেরত | 3rd run = আবার patch ...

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
echo "     $W"

WORK="$W/work"
ORIG="$W/original"
EDIT="$W/edited"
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

echo "[2/7] detect state"
MS=$(h "$SRC")
MO=$([ -f "$ORIG" ] && h "$ORIG")
ME=$([ -f "$EDIT" ] && h "$EDIT")

if [ -n "$MO" ] && [ -n "$MS" ] && [ "$MS" = "$MO" ]; then
  STATE=orig
elif [ -n "$ME" ] && [ -n "$MS" ] && [ "$MS" = "$ME" ]; then
  STATE=edit
else
  STATE=new
fi
echo "     state=$STATE"

# ---------- restore ----------
if [ "$STATE" = "edit" ]; then
  echo "[3/7] restore original"
  su -c "am force-stop $PKG"
  su -c "cat '$ORIG' > '$SRC'" || fail "restore failed"
  [ "$(h "$SRC")" = "$MO" ] || fail "restore verify"
  echo "DONE. original restored (edited kept)"
  exit 0
fi

# ---------- patch ----------
echo "[3/7] prepare source"
if [ "$STATE" = "new" ]; then
  if [ ! -f "$ORIG" ]; then
    su -c "cp -f '$SRC' '$ORIG' && chmod 0644 '$ORIG'" || exit 1
    [ "$(h "$ORIG")" = "$MS" ] || fail "backup verify"
    echo "     original created"
  else
    echo "     original already present, keeping it"
  fi
  cp -f "$SRC" "$WORK" || fail "copy work"
else
  cp -f "$ORIG" "$WORK" || fail "copy work"
fi
S1=$(stat -c %s "$WORK")

echo "[4/7] find offsets"
grep -abo "$PREF$A" "$WORK" | cut -d: -f1 > "$LA"
grep -abo "$PREF$B" "$WORK" | cut -d: -f1 > "$LB"
CA=$(wc -l < "$LA"); CB=$(wc -l < "$LB")
echo "     A=$CA  B=$CB"
[ "$CA" -gt 0 ] && [ "$CA" = "$CB" ] || fail "hit mismatch"

echo "[5/7] swap bytes"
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
echo "     wrote $N patches"

echo "[6/7] verify + save edited"
S2=$(stat -c %s "$WORK")
[ "$S1" = "$S2" ] || fail "size $S1 -> $S2"
if command -v unzip >/dev/null 2>&1; then
  unzip -t "$WORK" >/dev/null 2>&1 || fail "zip corrupt"
fi
unzip -l "$WORK" 2>/dev/null | grep -i "$PREF" || fail "names not listed"
unzip -l "$WORK" 2>/dev/null | grep -c "$A" >/dev/null || fail "A gone"
cp -f "$WORK" "$EDIT" || fail "save edit"
[ "$(h "$EDIT")" = "$(h "$WORK")" ] || fail "edit verify"

echo "[7/7] stop app + write back"
su -c "am force-stop $PKG"
su -c "cat '$WORK' > '$SRC'" || fail "write back"
su -c "stat -c '%s %U %a' '$SRC'"
echo "DONE. patched (original kept)"