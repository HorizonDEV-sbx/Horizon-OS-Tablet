#!/bin/bash
# Driver Lenovo Android 9 (piano B): dal firmware Lenovo del TB-X606X che l'utente mette in work/download/
# (zip o cartella del pacchetto per SP Flash Tool, con *_Android_scatter.txt). Estrae vendor.img e dtbo.img,
# li porta in formato raw e controlla che siano davvero Android 9 e del TB-X606.
source /src/build/common.sh
D=/src/work/download
V=$W/vendor
rm -rf "$V"; mkdir -p "$V"

# 1) trova il firmware: una cartella con lo scatter o uno zip che lo contiene
SRC=""
SCATTER=$(find "$D" -maxdepth 4 -name '*_Android_scatter.txt' 2>/dev/null | head -1)
if [[ -n $SCATTER ]]; then
  SRC=$(dirname "$SCATTER")
else
  for z in "$D"/*.zip; do
    [[ -f $z ]] || continue
    if unzip -l "$z" 2>/dev/null | grep -q '_Android_scatter.txt'; then
      log "firmware: $(basename "$z")"; FWZIP=$z
      unzip -q -o "$z" -d "$V/fw"
      SCATTER=$(find "$V/fw" -name '*_Android_scatter.txt' | head -1)
      SRC=$(dirname "$SCATTER")
      break
    fi
  done
fi
[[ -n $SRC ]] || die "nessun firmware Lenovo in work/download/ (serve il pacchetto Android 9 del TB-X606X con *_Android_scatter.txt, vedi README)"
log "firmware in: ${SRC#/src/}"
(cd "$SRC" && sha256sum ./*_Android_scatter.txt vendor.img dtbo*.img 2>/dev/null) | tee "$V/firmware.sha256"

# 2) partizioni e dimensioni dallo scatter (servono allo zip per controllare che le immagini entrino)
python3 - "$SCATTER" > "$V/partitions.txt" <<'PY'
import re, sys
txt = open(sys.argv[1], errors="replace").read()
for blk in re.split(r"\n- partition_index:", txt):
    name = re.search(r"partition_name:\s*(\S+)", blk)
    size = re.search(r"partition_size:\s*(0x[0-9a-fA-F]+)", blk)
    fn = re.search(r"file_name:\s*(\S+)", blk)
    if name and size:
        print(name.group(1), int(size.group(1), 16), fn.group(1) if fn else "NONE")
PY
grep -E '^(boot|system|vendor|dtbo|vbmeta|userdata) ' "$V/partitions.txt" || die "scatter senza le partizioni attese"

raw() {  # immagine (sparse o raw) -> raw
  if file "$1" | grep -q 'Android sparse'; then simg2img "$1" "$2"; else cp --sparse=always "$1" "$2"; fi
}

# 3) vendor
[[ -f $SRC/vendor.img ]] || die "il firmware non ha vendor.img"
raw "$SRC/vendor.img" "$V/vendor.img"
debugfs -R "dump /build.prop $V/vendor.build.prop" "$V/vendor.img" >/dev/null 2>&1 || true
REL=$(sed -n 's/^ro.vendor.build.version.release=//p' "$V/vendor.build.prop")
DEV=$(sed -n 's/^ro.product.vendor.device=//p;s/^ro.vendor.product.device=//p' "$V/vendor.build.prop" | head -1)
FP=$(sed -n 's/^ro.vendor.build.fingerprint=//p;s/^ro.vendor.mediatek.version.release=//p;s/^ro.vendor.product.ota.model=//p' "$V/vendor.build.prop" | xargs)
log "vendor: Android $REL${DEV:+, dispositivo $DEV}"
log "        $FP"
[[ $REL == 9 ]] || die "il vendor è Android '$REL', serve il firmware Android 9 (piano B)"
[[ $FP == *X606* || $DEV == *achilles* || $DEV == *X606* ]] || die "il firmware non sembra del TB-X606 ($DEV)"
[[ $FP == *X606X* || $FP == *call* ]] || log "ATTENZIONE: il firmware non sembra della versione LTE (X606X): controlla"
cp --sparse=always "$V/vendor.img" "$OUT/vendor.img"

# 4) dtbo (overlay del device tree che il bootloader applica al kernel)
# il nome viene dallo scatter (nei pacchetti Lenovo è dtbo-verified.img)
DTBO=$(awk '$1=="dtbo"{print $3}' "$V/partitions.txt")
[[ -n $DTBO && $DTBO != NONE && -f $SRC/$DTBO ]] || DTBO=$(cd "$SRC" && ls dtbo*.img 2>/dev/null | head -1)
rm -f "$OUT/dtbo.img"
if [[ -n $DTBO && -f $SRC/$DTBO ]]; then
  raw "$SRC/$DTBO" "$OUT/dtbo.img"
  log "dtbo del firmware Android 9: $DTBO"
else
  log "ATTENZIONE: il firmware non ha il dtbo, resta quello del tablet"
fi
# 5) bootloader (lk) di Android 9: lo zip controlla che sul tablet ci sia questo, perché il kernel
#    Android 9 con il bootloader di Android 10 va in bootloop (serve prima SP Flash Tool, vedi README)
LK=""
for f in lk-verified.img lk.img; do [[ -f $SRC/$f ]] && { LK=$f; break; }; done
[[ -n $LK ]] || die "il firmware non ha lk.img"
FWNAME=$(basename "${FWZIP:-$SRC}" .zip | sed -n 's/.*_\(S[0-9]\{6\}\)_.*/\1/p')
echo "$(stat -c %s "$SRC/$LK") $(sha256sum "$SRC/$LK" | cut -d' ' -f1) ${FWNAME:-firmware}" > "$OUT/lk-android9.txt"
log "bootloader Android 9: $LK ($(cut -d' ' -f1 "$OUT/lk-android9.txt") byte)"
cp "$V/partitions.txt" "$OUT/partitions-android9.txt"
cp "$V/firmware.sha256" "$OUT/firmware-android9.sha256"
log "pronto: $OUT/vendor.img"
