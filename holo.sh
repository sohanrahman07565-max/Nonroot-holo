#!/system/bin/sh
# MT Manager terminal: sh swap.sh   (root grant দরকার)

DIR="/data/app/~~DAR3ee0RiJkS6HgZKCLi3g==/com.dts.freefiremax-IE4h6yDSLoV8JMxkCBVT1A=="
APK="split_asset_pack_install_time.apk"
W="/sdcard/apkwork"
A="216a7113b7f1bc74eb2289d47f2a406d"
B="b1fe63da2accef64a82dde86162deb99"
PREF="assets/bin/Data/"
OFF=16
LEN=32

mkdir -p "$W"
WORK="$W/work.apk"
BAK="$W/orig.apk"
LA="$W/a.list"
LB="$W/b.list"
FA="$W/aname"
FB="$W/bname"

fail() { echo "!! $1"; cp -f "$BAK" "$WORK" 2>/dev/null; exit 1; }

echo "[1/6] copy"
su -c "cp -f '$DIR/$APK' '$BAK'" || exit 1
cp -f "$BAK" "$WORK"             || exit 1
S1=$(stat -c %s "$WORK")

echo "[2/6] find offsets"
grep -abo "$PREF$A" "$WORK" | cut -d: -f1 > "$LA"
grep -abo "$PREF$B" "$WORK" | cut -d: -f1 > "$LB"
CA=$(wc -l < "$LA"); CB=$(wc -l < "$LB")
echo "     A=$CA  B=$CB"
[ "$CA" -gt 0 ] && [ "$CA" = "$CB" ] || fail "hit mismatch"

echo "[3/6] swap bytes"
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

echo "[4/6] verify"
S2=$(stat -c %s "$WORK")
[ "$S1" = "$S2" ] || fail "size $S1 -> $S2"
if command -v unzip >/dev/null 2>&1; then
  unzip -t "$WORK" >/dev/null 2>&1 || fail "zip corrupt"
fi
unzip -l "$WORK" 2>/dev/null | grep -i "$PREF" || fail "names not listed"
unzip -l "$WORK" 2>/dev/null | grep -c "$A" >/dev/null || fail "A gone"

echo "[5/6] stop app"
su -c "am force-stop com.dts.freefiremax"

echo "[6/6] write back"
su -c "cat '$WORK' > '$DIR/$APK'" || fail "write back"
su -c "stat -c '%s %U %a' '$DIR/$APK'"
echo "DONE. size $S2 (unchanged)"
