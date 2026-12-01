#!/bin/bash
# Horizon OS Tablet — build dal Mac o da Linux (serve Docker):
#   ./build.sh apps     app Android: Horizon Launcher, Horizon Setup, Horizon Kinect (submodule kinect/)
#   ./build.sh image    immagine di sistema (prima scarica la GSI di base in work/download/, vedi README)
# Chiave di firma delle app: keys/ di questa repo, oppure ../keys quando è dentro Horizon-OS
# (tablet/), oppure la cartella indicata da HORIZON_KEYS.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
KEYS=${HORIZON_KEYS:-$HERE/keys}
[[ -f $KEYS/horizon-tablet.jks || ! -d $HERE/../keys ]] || KEYS=$HERE/../keys
mkdir -p "$KEYS"
[[ -f $HERE/kinect/AndroidManifest.xml ]] || git -C "$HERE" submodule update --init
docker image inspect horizon-tablet-tools >/dev/null 2>&1 || docker build --platform linux/amd64 -t horizon-tablet-tools "$HERE"
case ${1:-} in
  apps)  exec docker run --rm --platform linux/amd64 -v "$HERE":/src -v "$(cd "$KEYS" && pwd)":/keys horizon-tablet-tools bash /src/build-apps.sh ;;
  image) exec docker run --rm --privileged --platform linux/amd64 -v "$HERE":/src -v "$(cd "$KEYS" && pwd)":/keys horizon-tablet-tools bash /src/build-image.sh ;;
  *) echo "uso: $0 apps|image"; exit 1 ;;
esac
