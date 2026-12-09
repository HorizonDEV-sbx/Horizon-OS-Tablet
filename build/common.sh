# Comune ai passi della build (dentro il container).
set -euo pipefail
VERSION=$(sed -n 's/^HORIZON_TABLET_VERSION=//p' /src/horizon-tablet.conf)
UT_RELEASE=$(sed -n 's/^UT_RELEASE=//p' /src/horizon-tablet.conf)
TOOLS_COMMIT=$(sed -n 's/^ADAPTATION_TOOLS_COMMIT=//p' /src/horizon-tablet.conf)
W=/work                       # volume Docker (case-sensitive)
DL=$W/download                # download grandi (cache)
OUT=/src/work/out/linux-$VERSION
mkdir -p "$DL" "$OUT"
log() { echo "[tablet ${HORIZON_STEP:-}] $*"; }
die() { echo "[tablet] ERRORE: $*" >&2; exit 1; }
# scarica una volta sola e annota l'impronta in $DL/SHA256SUMS (le basi UBports sono "ultima build riuscita":
# l'impronta dice esattamente quale file è finito nell'immagine)
fetch() {  # url nome
  local url=$1 name=$2
  if [[ ! -s $DL/$name ]]; then
    log "scarico $name"
    curl -fL --retry 5 --retry-all-errors -o "$DL/$name.part" "$url"
    mv "$DL/$name.part" "$DL/$name"
    (cd "$DL" && sha256sum "$name") >> "$DL/SHA256SUMS"
  fi
}
