#!/bin/bash
# Zip di diagnosi per TWRP: non scrive partizioni, salva i log dell'avvio fallito sulla scheda SD
# (install/horizon-diagnostica.sh, eseguito dallo stesso update-binary con busybox dello zip vero).
source /src/build/common.sh
file /bin/busybox | grep -q "statically linked" || die "manca busybox statico (busybox-static nel Dockerfile)"
Z=$(mktemp -d); T=$(mktemp -d)
mkdir -p "$Z/META-INF/com/google/android"
cp /src/install/META-INF/com/google/android/updater-script "$Z/META-INF/com/google/android/"
sed "s/@VERSION@/$VERSION/g" /src/install/horizon-diagnostica.sh > "$T/horizon-install.sh"
sh -n "$T/horizon-install.sh" || die "install/horizon-diagnostica.sh: errore di sintassi"
python3 - "$T" <<'PY'
import os, sys
d = sys.argv[1]
for name, var, path in (("horizon-install.h", "horizon_install_sh", os.path.join(d, "horizon-install.sh")),
                        ("busybox.h", "busybox_bin", "/bin/busybox")):
    b = open(path, "rb").read()
    with open(os.path.join(d, name), "w") as f:
        f.write(f"static const unsigned char {var}[] = {{" + ",".join(map(str, b)) + "};\n")
        f.write(f"static const unsigned int {var}_len = {len(b)};\n")
PY
gcc -static -Os -s -I"$T" -o "$Z/META-INF/com/google/android/update-binary" /src/install/update-binary.c
NAME=horizon-os-tablet-diagnostica-$VERSION.zip
rm -f "$OUT/$NAME"
(cd "$Z" && zip -q -r "$OUT/$NAME" META-INF)
(cd "$OUT" && sha256sum "$NAME" > "$NAME.sha256")
rm -rf "$Z" "$T"
log "pronto: $OUT/$NAME"
