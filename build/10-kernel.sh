#!/bin/bash
# Kernel Lenovo TB-X606 (sorgenti Android 9, ramo halium-9.0 di UBports) + boot.img con l'initramfs Halium
# + tarball del dispositivo (moduli e file in port/overlay). Usa gli strumenti di porting di UBports.
source /src/build/common.sh
P=$W/port
rm -rf "$P/overlay" "$P/deviceinfo"
mkdir -p "$P"
cp -a /src/port/deviceinfo /src/port/overlay "$P/"
if [[ ! -d $P/build/.git ]]; then
  git clone -q https://gitlab.com/ubports/porting/community-ports/halium-generic-adaptation-build-tools.git "$P/build"
fi
git -C "$P/build" fetch -q origin "$TOOLS_COMMIT" 2>/dev/null || git -C "$P/build" fetch -q origin
git -C "$P/build" checkout -q "$TOOLS_COMMIT"
# il kernel viene clonato dagli strumenti in bd/downloads; il frammento Horizon va messo nei suoi config
cd "$P"
# arm64 nativo: binutils di Ubuntu al posto di quelli Android (che esistono solo per x86); arm32 per il vdso32
export CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- CLANG_TRIPLE=aarch64-linux-gnu-
export python=/opt/python2/bin/python2   # tools/dct/DrvGen.py (MediaTek) è Python 2
# i driver MediaTek hanno -Werror e clang 11 trova avvisi che gcc 4.9 non vedeva
# clang ≥ 9 trasforma memcmp in bcmp, che il kernel 4.9 non ha
export KCFLAGS="-Wno-error -fno-builtin-bcmp"
./build/build.sh -b bd -c          # solo cloni e strumenti
KDIR=$P/bd/downloads/kernel-lenovo-x606
cp /src/port/kernel/horizon.config "$KDIR/arch/arm64/configs/horizon.config"
# dtc del 2017 con gcc ≥ 10: "multiple definition of yylloc"
sed -i 's/^YYLTYPE yylloc;/extern YYLTYPE yylloc;/' "$KDIR"/scripts/dtc/dtc-lexer.lex.c_shipped 2>/dev/null || true
# -Werror dei Makefile dei driver MediaTek: con clang 11 ogni avviso nuovo fermerebbe la build
grep -rlE -- '-Werror' --include=Makefile --include=Kbuild "$KDIR/drivers" "$KDIR/sound" "$KDIR/techpack" 2>/dev/null \
  | xargs -r sed -i -E 's/ ?-Werror(=[a-z0-9-]+)?\b//g'  || true
for p in /src/port/kernel/patches/*.patch; do
  [[ -f $p ]] || continue
  git -C "$KDIR" apply --check "$p" 2>/dev/null && git -C "$KDIR" apply "$p" && log "patch kernel: $(basename "$p")"
done
./build/build.sh -b bd -o out
bash /src/build/15-boot.sh   # + i file Horizon nell'initramfs
cp -v out/device_X606.tar.xz "$W/device_X606.tar.xz"
grep -E '^CONFIG_(SYSVIPC|USER_NS|SECURITY_APPARMOR|DEVTMPFS|TOUCHSCREEN_HIMAX_INCELL|MTK_ECCCI_DRIVER)=' bd/downloads/KERNEL_OBJ/.config || true
log "kernel pronto: $OUT/boot.img"
