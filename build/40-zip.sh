#!/bin/bash
# Zip da installare con TWRP: boot, dtbo, vendor (Android 9), vbmeta senza verifica e il sistema (ubuntu.img,
# scritto nella partizione system). SIZES dà le dimensioni allo script senza dipendere da "unzip -l".
source /src/build/common.sh
for f in boot.img ubuntu.img vendor.img; do [[ -f $OUT/$f ]] || die "manca $f: ./build.sh kernel|vendor|system"; done
# lo unzip di TWRP e la FAT della scheda SD non reggono file da 4 GB o più
SZ=$(stat -c %s "$OUT/ubuntu.img")
(( SZ < 4294967296 - 1048576 )) || die "ubuntu.img è $((SZ/1048576)) MB: deve restare sotto i 4 GB (togli pacchetti da system/packages.txt)"
Z=$W/zip; rm -rf "$Z"; mkdir -p "$Z"
cp -a /src/install/META-INF "$Z/"
sed -i "s/@VERSION@/$VERSION/g" "$Z/META-INF/com/google/android/update-binary"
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
(cd "$Z" && zip -q -6 -r "$OUT/$NAME" META-INF SHA256SUMS SIZES $FILES)
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256")
rm -rf "$Z"
log "pronto: $OUT/$NAME ($(du -h "$OUT/$NAME" | cut -f1))"
