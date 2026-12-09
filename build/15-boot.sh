#!/bin/bash
# boot.img finale: quello di Halium (dal passo kernel) + i file di port/ramdisk-overlay nell'initramfs
# (scripts/local-premount/horizon-update: installa gli aggiornamenti firmati prima che Halium monti il sistema).
# Si può rifare da solo, senza ricompilare il kernel: ./build.sh boot
source /src/build/common.sh
SRC=$W/port/bd/tmp/partitions/boot.img
[[ -f $SRC ]] || die "manca il boot.img di Halium: ./build.sh kernel"
T=$(mktemp -d)
cp -a /src/port/ramdisk-overlay/. "$T/"
find "$T" -type f -path '*/scripts/*' -exec chmod 755 {} +
(cd "$T" && find . -mindepth 1 | LC_ALL=C sort | cpio -o -H newc -R 0:0 --quiet | gzip -9n) > "$W/horizon-ramdisk.cpio.gz"
rm -rf "$T"
mkdir -p "$OUT"
python3 /src/build/boot-ramdisk.py "$SRC" "$W/horizon-ramdisk.cpio.gz" "$OUT/boot.img"
log "pronto: $OUT/boot.img"
