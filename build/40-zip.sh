#!/bin/bash
# Zip da installare con TWRP: boot, dtbo, vendor (Android 9), vbmeta senza verifica e il sistema (ubuntu.img,
# scritto nella partizione system). SIZES dà le dimensioni allo script senza dipendere da "unzip -l".
source /src/build/common.sh
for f in boot.img ubuntu.img vendor.img lk-android9.txt; do [[ -f $OUT/$f ]] || die "manca $f: ./build.sh kernel|vendor|system"; done
# lo unzip di TWRP e la FAT della scheda SD non reggono file da 4 GB o più
SZ=$(stat -c %s "$OUT/ubuntu.img")
(( SZ < 4294967296 - 1048576 )) || die "ubuntu.img è $((SZ/1048576)) MB: deve restare sotto i 4 GB (togli pacchetti da system/packages.txt)"
Z=$W/zip; rm -rf "$Z"; mkdir -p "$Z"
cp -a /src/install/META-INF "$Z/"
# update-binary: programma statico arm64 con dentro lo script e busybox (gli strumenti dei TWRP cambiano)
file /bin/busybox | grep -q "statically linked" || die "manca busybox statico (busybox-static nel Dockerfile)"
T=$(mktemp -d)
sed "s/@VERSION@/$VERSION/g" /src/install/horizon-install.sh > "$T/horizon-install.sh"
sh -n "$T/horizon-install.sh" || die "install/horizon-install.sh: errore di sintassi"
python3 - "$T" <<'EOF'
import os, sys
d = sys.argv[1]
b = open(os.path.join(d, "horizon-install.sh"), "rb").read()
with open(os.path.join(d, "horizon-install.h"), "w") as f:
    f.write("static const unsigned char horizon_install_sh[] = {" + ",".join(map(str, b)) + "};\n")
    f.write(f"static const unsigned int horizon_install_sh_len = {len(b)};\n")
b = open("/bin/busybox", "rb").read()
with open(os.path.join(d, "busybox.h"), "w") as f:
    f.write("static const unsigned char busybox_bin[] = {" + ",".join(map(str, b)) + "};\n")
    f.write(f"static const unsigned int busybox_bin_len = {len(b)};\n")
EOF
gcc -static -Os -s -I"$T" -o "$Z/META-INF/com/google/android/update-binary" /src/install/update-binary.c \
  || die "non riesco a compilare update-binary (serve gcc con la libc statica)"
file "$Z/META-INF/com/google/android/update-binary" | grep -q "statically linked" || die "update-binary non è statico"
rm -rf "$T"
# vbmeta vuoto con la verifica disattivata (flag 2), come "avbtool make_vbmeta_image --flags 2"
python3 - "$OUT/vbmeta-disabled.img" <<'PY'
import struct, sys
h = bytearray(256)
h[0:4] = b"AVB0"
struct.pack_into(">II", h, 4, 1, 0)
struct.pack_into(">I", h, 120, 2)
h[128:128 + 13] = b"avbtool 1.2.0"
open(sys.argv[1], "wb").write(bytes(h) + b"\0" * (4096 - 256))
PY
FILES="boot.img vendor.img ubuntu.img vbmeta-disabled.img"
[[ -f $OUT/dtbo.img ]] && FILES="$FILES dtbo.img"
for f in $FILES; do ln -f "$OUT/$f" "$Z/$f" 2>/dev/null || cp --sparse=always "$OUT/$f" "$Z/$f"; done
(cd "$Z" && sha256sum $FILES > SHA256SUMS)
(cd "$Z" && for f in $FILES; do echo "$f $(stat -L -c %s "$f")"; done > SIZES)
NAME=horizon-os-tablet-$VERSION-X606X-twrp.zip
rm -f "$OUT/$NAME"
log "comprimo lo zip (qualche minuto)"
cp "$OUT/lk-android9.txt" "$Z/LK_ANDROID9"
(cd "$Z" && zip -q -6 -r "$OUT/$NAME" META-INF SHA256SUMS SIZES LK_ANDROID9 $FILES)
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256")
rm -rf "$Z"
log "pronto: $OUT/$NAME ($(du -h "$OUT/$NAME" | cut -f1))"
