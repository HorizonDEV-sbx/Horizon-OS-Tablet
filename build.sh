#!/bin/bash
# Horizon OS Tablet (Linux: Ubuntu Touch 24.04 + Halium 9) — build dal Mac Apple Silicon o da Linux arm64 (serve Docker):
#   ./build.sh kernel   kernel Lenovo (Android 9) + boot.img con l'initramfs Halium
#   ./build.sh boot     solo boot.img: initramfs Halium + file Horizon (senza ricompilare il kernel)
#   ./build.sh system   sistema: Ubuntu Touch 24.04 con Horizon (ubuntu.img)
#   ./build.sh vendor   driver Lenovo Android 9 dal firmware in work/download/ (vendor.img, dtbo.img)
#   ./build.sh zip      zip da installare con TWRP + impronte
#   ./build.sh android9 firmware Lenovo Android 9 pronto per mtkclient (dal Mac, al posto di SP Flash Tool)
#   ./build.sh diag     zip di diagnosi per TWRP (non scrive nulla, salva i log sulla scheda SD)
#   ./build.sh update   aggiornamento firmato (serve keys/horizon-update.key)
#   ./build.sh all      tutto, nell'ordine
#   ./build.sh shell    terminale nel container di build
# I file grandi stanno nel volume Docker horizon-tablet-work (il disco del Mac non distingue
# maiuscole e minuscole e i sorgenti del kernel sì); i risultati vanno in work/out/.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
KEYS=${HORIZON_KEYS:-$HERE/keys}
[[ -f $KEYS/horizon-update.key || ! -d $HERE/../keys ]] || KEYS=$HERE/../keys
mkdir -p "$KEYS" "$HERE/work/out" "$HERE/work/download"
[[ -f $HERE/kinect/README.md ]] || git -C "$HERE" submodule update --init
IMAGE=horizon-tablet-linux
SUM=$(shasum -a 256 "$HERE/Dockerfile" | cut -c1-12)
if [[ $(docker image inspect -f '{{index .Config.Labels "horizon.dockerfile"}}' $IMAGE 2>/dev/null) != "$SUM" ]]; then
  docker build --platform linux/arm64 --label horizon.dockerfile="$SUM" -t $IMAGE "$HERE"
fi
run() {
  local tty=(); [[ -t 0 ]] && tty=(-it)
  docker run --rm ${tty[@]+"${tty[@]}"} --privileged --platform linux/arm64 \
    -v "$HERE":/src -v horizon-tablet-work:/work -v "$(cd "$KEYS" && pwd)":/keys:ro \
    -e HORIZON_STEP="$1" $IMAGE bash -c "$2"
}
step() { run "$1" "bash /src/build/$1.sh"; }
case ${1:-} in
  kernel) step 10-kernel ;;
  system) step 20-system ;;
  vendor) step 30-vendor ;;
  zip)    step 40-zip ;;
  boot)   step 15-boot ;;
  update) step 50-update ;;
  diag)   step 45-diag ;;
  android9) step 35-android9 ;;
  all)    step 10-kernel; step 30-vendor; step 20-system; step 40-zip ;;
  shell)  run shell bash ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
