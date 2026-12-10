#!/bin/bash
# Horizon OS Tablet — rimette il firmware Lenovo Android 9 (S100109) sul TB-X606X dal Mac, con mtkclient,
# al posto di SP Flash Tool (che sul Mac non c'è). Serve prima di installare Horizon con TWRP: il kernel
# Android 9 con il bootloader di Android 10 va in bootloop.
#
# Prepara:  ./build.sh vendor && ./build.sh android9      (immagini in work/out/android9-S100109/)
#           mtkclient in work/mtkclient e il suo Python in work/mtkvenv (vedi README)
# Uso:      tools/flash-android9-mac.sh
#
# 1) collegamento: legge la tabella delle partizioni e salva una copia delle partizioni importanti
#    (bootloader, kernel, IMEI e calibrazioni) in work/backup-tablet-DATA/;
# 2) controlla che ogni immagine entri nella sua partizione e chiede conferma;
# 3) secondo collegamento: scrive le partizioni Android 9 (non preloader, non recovery: TWRP resta) e riavvia.
set -euo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
IMG=$HERE/work/out/android9-S100109
PY=$HERE/work/mtkvenv/bin/python
MTK=$HERE/work/mtkclient/mtk.py
export DYLD_FALLBACK_LIBRARY_PATH=/opt/homebrew/lib:/usr/local/lib
die() { echo; echo "ERRORE: $*" >&2; exit 1; }

[[ -f $IMG/partitions.txt ]] || die "mancano le immagini: ./build.sh vendor && ./build.sh android9"
[[ -x $PY && -f $MTK ]] || die "manca mtkclient (work/mtkclient e work/mtkvenv): vedi README"
echo "Controllo le immagini Android 9..."
(cd "$IMG" && shasum -a 256 -c SHA256SUMS --quiet) || die "immagini danneggiate: rifai ./build.sh android9"

BK=$HERE/work/backup-tablet-$(date +%Y%m%d-%H%M%S)
mkdir -p "$BK"
cat <<'EOF'

=== 1/2: lettura e copia di sicurezza (non scrive nulla) ===
Collega il tablet adesso:
 - se è spento: tieni premuti VOLUME SU + VOLUME GIÙ e collega il cavo, finché qui sotto non parte;
 - se è in bootloop: collegalo e basta, viene preso al riavvio.
EOF
SAVE="printgpt"
for p in lk lk2 boot dtbo vbmeta tee1 tee2 recovery nvram nvdata protect1 protect2 proinfo persist seccfg \
         scp1 sspm_1 spmfw md1img logo; do
  SAVE="$SAVE;r $p $p.bin"
done
SAVE="$SAVE;r preloader preloader-boot1.bin --parttype boot1;reset"
(cd "$BK" && "$PY" "$MTK" multi "$SAVE") 2>&1 | tee "$BK/lettura.log"

# tabella delle partizioni del tablet: "nome: Offset 0x..., Length 0x..."
python3 - "$BK/lettura.log" "$IMG/partitions.txt" "$IMG" > "$BK/controllo.txt" <<'PY' || { cat "$BK/controllo.txt"; die "controllo non superato: niente è stato scritto"; }
import os, re, sys
log, parts, img = sys.argv[1:]
gpt = {m.group(1): int(m.group(2), 16)
       for m in re.finditer(r"^(\S+):\s+Offset 0x[0-9a-f]+, Length (0x[0-9a-f]+)", open(log, errors="replace").read(), re.M)}
if not gpt:
    print("non ho letto la tabella delle partizioni del tablet"); sys.exit(1)
ok = True
for line in open(parts):
    p, f, _ = line.split()
    size = os.path.getsize(os.path.join(img, f))
    if p not in gpt:
        print(f"MANCA la partizione {p} sul tablet"); ok = False
    elif size > gpt[p]:
        print(f"{f} ({size} byte) NON entra in {p} ({gpt[p]} byte)"); ok = False
    else:
        print(f"ok  {p:12} {size:>12} <= {gpt[p]:>12}")
sys.exit(0 if ok else 1)
PY
cat "$BK/controllo.txt"
for p in lk boot nvram nvdata proinfo; do
  [[ -s $BK/$p.bin ]] || die "la copia di $p non è riuscita (vedi $BK/lettura.log): niente è stato scritto"
done
echo
echo "Copia di sicurezza in: $BK"
echo
read -r -p "Scrivo il firmware Android 9 sul tablet? Scrivi si per continuare: " A
[[ $A == si ]] || die "annullato: niente è stato scritto"

cat <<'EOF'

=== 2/2: scrittura del firmware Android 9 ===
Il tablet si è riavviato. Se qui sotto non parte entro mezzo minuto: stacca il cavo,
tieni premuti VOLUME SU + VOLUME GIÙ e ricollegalo. NON staccare il cavo durante la scrittura.
EOF
SCRIPT=$BK/scrittura.txt
: > "$SCRIPT"
while read -r p f _; do echo "w $p $f" >> "$SCRIPT"; done < "$IMG/partitions.txt"
echo "reset" >> "$SCRIPT"
(cd "$IMG" && "$PY" "$MTK" script "$SCRIPT") 2>&1 | tee "$BK/scrittura.log"
FAILED=$(grep -c "Failed to write\|Couldn't detect partition" "$BK/scrittura.log" || true)
WROTE=$(grep -c "^Wrote " "$BK/scrittura.log" || true)
TOTAL=$(wc -l < "$IMG/partitions.txt" | tr -d ' ')
echo
if [[ $FAILED == 0 && $WROTE == "$TOTAL" ]]; then
  echo "Fatto: $WROTE partizioni scritte. Il tablet si riavvia in Android 9 (il primo avvio dura qualche minuto)."
  echo "Poi: TWRP (volume su + accensione) -> Install -> horizon-os-tablet-0.3.4-X606X-twrp.zip"
else
  echo "ATTENZIONE: scritte $WROTE partizioni su $TOTAL, errori: $FAILED. Non staccare nulla e manda $BK/scrittura.log"
  exit 1
fi
