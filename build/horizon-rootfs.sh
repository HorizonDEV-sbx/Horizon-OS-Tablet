#!/bin/bash
# Aggiunge Horizon al sistema Ubuntu Touch in $1 (chroot arm64 nativo):
# pacchetti (Flatpak, Kinect), file di system/overlay, tema e barra a pillola di Lomiri, Horizon Setup, app Horizon.
source /src/build/common.sh
R=$1
[[ -x $R/usr/bin/lomiri || -d $R/usr/share/lomiri ]] || die "$R non sembra un sistema Ubuntu Touch"

chroot_mounts() {
  mount --bind /proc "$R/proc"; mount --bind /sys "$R/sys"; mount --bind /dev "$R/dev"; mount --bind /dev/pts "$R/dev/pts"
  mkdir -p "$R/run/horizon-build"
}
chroot_umounts() { for m in dev/pts dev sys proc; do umount -l "$R/$m" 2>/dev/null || true; done; }
trap chroot_umounts EXIT
chroot_mounts
# rete nel chroot (resolv.conf del sistema è un collegamento a systemd-resolved)
RESOLV_BAK=""
if [[ -L $R/etc/resolv.conf || -e $R/etc/resolv.conf ]]; then RESOLV_BAK=$(readlink "$R/etc/resolv.conf" || true); mv "$R/etc/resolv.conf" "$R/etc/resolv.conf.horizon-bak"; fi
cp /etc/resolv.conf "$R/etc/resolv.conf"
# niente servizi avviati da dpkg nel chroot
printf '#!/bin/sh\nexit 101\n' > "$R/usr/sbin/policy-rc.d"; chmod 755 "$R/usr/sbin/policy-rc.d"
in_root() { chroot "$R" /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive "$@"; }

# --- 1) pacchetti ---
log "pacchetti: $(grep -v '^#' /src/system/packages.txt | xargs)"
in_root apt-get update -q
in_root apt-get install -y -q --no-install-recommends $(grep -v '^#' /src/system/packages.txt | xargs)

# --- 2) Horizon Kinect per Linux (kinect/linux, compilato qui e poi via gli strumenti di sviluppo) ---
BUILD_DEPS=$(grep -v '^#' /src/kinect/linux/build-deps.txt | xargs)
in_root apt-get install -y -q --no-install-recommends $BUILD_DEPS
rm -rf "$R/run/horizon-build/kinect"; cp -a /src/kinect/linux "$R/run/horizon-build/kinect"; cp /src/kinect/icon.svg "$R/run/horizon-build/icon.svg"
in_root bash -c 'cd /run/horizon-build/kinect && cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/usr >/dev/null && cmake --build build -j"$(nproc)" && cmake --install build'
in_root apt-mark auto $BUILD_DEPS >/dev/null
in_root apt-get autoremove -y -q --purge
rm -rf "$R/run/horizon-build/kinect"
log "Horizon Kinect per Linux installato"

# --- 3) file di Horizon ---
cp -a /src/system/overlay/. "$R/"
install -Dm644 /src/assets/wallpaper.jpg "$R/usr/share/backgrounds/horizon/wallpaper.jpg"
mkdir -p "$R/usr/share/horizon/apps/common"
cp -a /src/apps/common/. "$R/usr/share/horizon/apps/common/"
for app in setup appstore updates account; do
  [[ -d /src/apps/$app ]] || continue
  rm -rf "$R/usr/share/horizon/apps/$app"; cp -a "/src/apps/$app" "$R/usr/share/horizon/apps/$app"
  # ogni app con un'icona nel menu ha il suo horizon-*.desktop (X-Lomiri-Touch=true, Exec qmlscene)
  for d in "/src/apps/$app"/*.desktop; do [[ -f $d ]] && install -Dm644 "$d" "$R/usr/share/applications/${d##*/}"; done
done
find "$R/usr/share/horizon/apps" -name __pycache__ -prune -exec rm -rf {} +
echo "$VERSION" > "$R/usr/share/horizon/version"
# chiave pubblica degli aggiornamenti firmati: system/overlay/usr/share/horizon/update-key.pub
# (la stessa di Horizon OS per PC, config/keys/horizon-update.pub; la privata resta in keys/)

# --- 4) nome del sistema ---
python3 /src/build/branding.py "$R" "$VERSION"

# --- 5) Lomiri: colori Horizon, barra a pillola, orologio, Horizon Setup ---
python3 /src/system/lomiri/apply.py "$R"

# --- 6) schemi gsettings (sfondo, colori, tastiera) ---
in_root glib-compile-schemas /usr/share/glib-2.0/schemas

# --- pulizia ---
in_root apt-get clean
rm -rf "$R/var/lib/apt/lists/"* "$R/run/horizon-build" "$R/usr/sbin/policy-rc.d"
rm -f "$R/etc/resolv.conf"
if [[ -e $R/etc/resolv.conf.horizon-bak || -L $R/etc/resolv.conf.horizon-bak ]]; then mv "$R/etc/resolv.conf.horizon-bak" "$R/etc/resolv.conf"; fi
log "Horizon aggiunto al sistema"
