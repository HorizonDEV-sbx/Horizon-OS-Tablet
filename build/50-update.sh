#!/bin/bash
# Aggiornamento firmato di Horizon OS Tablet: horizon-os-tablet-update-VERSIONE.tar con
#   manifest.json (versione, versione minima, note), ubuntu.img.xz (sistema nuovo), boot.img (kernel),
#   SHA256SUMS e SHA256SUMS.sig (Ed25519 con keys/horizon-update.key, la stessa chiave di Horizon OS per PC).
# Sul tablet lo controlla /usr/lib/horizon/horizon-update-apply e lo installa l'initramfs al riavvio.
source /src/build/common.sh
KEY=/keys/horizon-update.key
[[ -f $KEY ]] || die "manca keys/horizon-update.key (la chiave di firma degli aggiornamenti di Horizon OS)"
for f in ubuntu.img boot.img; do [[ -f $OUT/$f ]] || die "manca $f: ./build.sh kernel e ./build.sh system"; done
MIN=$(sed -n 's/^UPDATE_MIN_VERSION=//p' /src/horizon-tablet.conf); MIN=${MIN:-0.3.0}
NOTES=/src/releases/$VERSION.md
U=$W/update; rm -rf "$U"; mkdir -p "$U"
log "comprimo il sistema (xz, qualche minuto)"
xz -T0 -6 -c "$OUT/ubuntu.img" > "$U/ubuntu.img.xz"
cp "$OUT/boot.img" "$U/boot.img"
python3 - "$U/manifest.json" "$VERSION" "$MIN" "$NOTES" <<'PY'
import json, os, sys
out, ver, mn, notes = sys.argv[1:]
txt = open(notes).read() if os.path.exists(notes) else ""
json.dump({"edition": "tablet", "version": ver, "min_version": mn, "notes": txt}, open(out, "w"), ensure_ascii=False, indent=1)
PY
(cd "$U" && sha256sum manifest.json ubuntu.img.xz boot.img > SHA256SUMS)
python3 - "$KEY" "$U/SHA256SUMS" "/src/system/overlay/usr/share/horizon/update-key.pub" <<'PY'
import sys
from cryptography.hazmat.primitives.serialization import load_pem_private_key, load_pem_public_key
key = load_pem_private_key(open(sys.argv[1], "rb").read(), password=None)
data = open(sys.argv[2], "rb").read()
sig = key.sign(data)
load_pem_public_key(open(sys.argv[3], "rb").read()).verify(sig, data)   # la chiave è quella giusta?
open(sys.argv[2] + ".sig", "wb").write(sig)
print("[tablet] firma Ed25519 controllata con update-key.pub")
PY
NAME=horizon-os-tablet-update-$VERSION.tar
(cd "$U" && tar -cf "$OUT/$NAME" manifest.json SHA256SUMS SHA256SUMS.sig boot.img ubuntu.img.xz)
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256")
rm -rf "$U"
log "pronto: $OUT/$NAME ($(du -h "$OUT/$NAME" | cut -f1))"
