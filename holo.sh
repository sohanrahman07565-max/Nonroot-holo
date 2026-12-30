#!/system/bin/sh
# MT Manager terminal: sh swap.sh   (root grant dorkar)
# parallel engine: hash / grep / patch / verify / save+install sob ekshathe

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

# parallel dd: $1=src $2=seek
P=0
put() {
  dd if="$1" of="$WORK" bs=1 seek="$2" count=$LEN conv=notrunc 2>/dev/null &
  P=$((P+1))
  if [ "$P" -ge "$JOBS" ]; then wait; P=0; fi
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

grep -abo "$PREF$A" "$WORK" | cut -d: -f1 > "$LA" &
grep -abo "$PREF$B" "$WORK" | cut -d: -f1 > "$LB" &
printf '%s' "$A" > "$FA" &
printf '%s' "$B" > "$FB" &
wait

CA=$(wc -l < "$LA"); CB=$(wc -l < "$LB")
echo "     hits A=$CA B=$CB"
[ "$CA" -gt 0 ] && [ "$CA" = "$CB" ] || fail "hit mismatch"
[ "$(stat -c %s "$FA")" = "$LEN" ] || fail "temp a size"
[ "$(stat -c %s "$FB")" = "$LEN" ] || fail "temp b size"

echo "[5/7] patch (parallel x$JOBS)"
while read -r o; do
  [ -n "$o" ] || continue
  put "$FB" $((o+OFF))
done < "$LA"
while read -r o; do
  [ -n "$o" ] || continue
  put "$FA" $((o+OFF))
done < "$LB"
wait
echo "     patched $((CA+CB))"

echo "[6/7] verify (parallel)"
S2=$(stat -c %s "$WORK")
[ "$S1" = "$S2" ] || fail "size $S1 -> $S2"
if command -v unzip >/dev/null 2>&1; then
  unzip -t "$WORK" >/dev/null 2>&1 & T=$!
fi
unzip -l "$WORK" 2>/dev/null | grep -i "$PREF" >/dev/null & G1=$!
unzip -l "$WORK" 2>/dev/null | grep -c "$A" >/dev/null & G2=$!
[ -n "$T" ] && { wait $T; RT=$?; [ "$RT" = 0 ] || fail "zip corrupt"; }
wait $G1 || fail "names not listed"
wait $G2 || fail "A gone"

echo "[7/7] save + install (parallel)"
cp -f "$WORK" "$EDIT" & C=$!
su -c "am force-stop $PKG"
su -c "cat '$WORK' > '$SRC'" & I=$!
wait $C; RC=$?
wait $I; RI=$?
[ "$RC" = 0 ] || fail "save"
[ "$RI" = 0 ] || fail "write back"

h "$EDIT" > "$W/v1" & h "$WORK" > "$W/v2" & h "$SRC" > "$W/v3" &
wait
[ "$(cat "$W/v1")" = "$(cat "$W/v2")" ] || fail "edit verify"
[ "$(cat "$W/v3")" = "$(cat "$W/v1")" ] || fail "install verify"

su -c "stat -c '%s %U %a' '$SRC'"
rm -f "$WORK" "$LA" "$LB" "$FA" "$FB" "$MSF" "$MOF" "$MEF" "$W/v1" "$W/v2" "$W/v3"
echo "DONE. pair saved, edited installed"