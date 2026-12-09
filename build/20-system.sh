#!/bin/bash
# Sistema del tablet: rootfs Ubuntu Touch 24.04 (android9plus) + Halium 9 generico (Android in LXC)
# + tarball del dispositivo (kernel, moduli, port/overlay) + Horizon (system/), in un ext4 (ubuntu.img) che va
# nella partizione system del tablet.
source /src/build/common.sh
source /src/port/deviceinfo
ROOTFS_URL="https://ci.ubports.com/job/ubuntu-touch-rootfs/job/ubports%252F$UT_RELEASE/lastSuccessfulBuild/artifact/ubuntu-touch-android9plus-rootfs-arm64.tar.gz"
HALIUM_URL="https://ci.ubports.com/job/UBportsCommunityPortsJenkinsCI/job/ubports%252Fporting%252Fcommunity-ports%252Fjenkins-ci%252Fgeneric_arm64/job/main/lastSuccessfulBuild/artifact/halium_halium_arm64.tar.xz"
fetch "$ROOTFS_URL" "ut-$UT_RELEASE-android9plus-rootfs-arm64.tar.gz"
fetch "$HALIUM_URL" "halium9-generic-arm64.tar.xz"
[[ -f $W/device_X606.tar.xz ]] || die "manca il kernel: prima ./build.sh kernel"

R=$W/rootfs
umount -R "$R" 2>/dev/null || true
rm -rf "$R"; mkdir -p "$R"
log "estraggo Ubuntu Touch $UT_RELEASE"
tar -xpzf "$DL/ut-$UT_RELEASE-android9plus-rootfs-arm64.tar.gz" --numeric-owner -C "$R"
log "estraggo Halium 9 generico"
tar -xpJf "$DL/halium9-generic-arm64.tar.xz" --numeric-owner -C "$R" --strip-components=1 system
[[ -e $R/var/lib/lxc/android/system.img ]] && mv "$R/var/lib/lxc/android/system.img" "$R/var/lib/lxc/android/android-rootfs.img"
log "estraggo il dispositivo (kernel, moduli, adattamenti TB-X606)"
tar -xpJf "$W/device_X606.tar.xz" --numeric-owner -C "$R" --strip-components=1 system

# canale e dispositivo per system-image (non usato da Horizon per gli aggiornamenti, ma letto da Impostazioni → Info)
mkdir -p "$R/etc/system-image/config.d"
cat > "$R/etc/system-image/channel.ini" <<INI
[service]
base: system-image.ubports.com
channel: $UT_RELEASE/arm64/android9plus/stable
device: $deviceinfo_codename
INI

# --- Horizon (in chroot: arm64 nativo) ---
bash /src/build/horizon-rootfs.sh "$R"

# --- immagine ext4: va nella partizione system del tablet (4085252096 byte) ---
IMG=$W/ubuntu.img
USED=$(du -sm "$R" | cut -f1)
SIZE=$(( (USED * 112 / 100 + 300 + 99) / 100 * 100 ))   # 12% + 300 MB liberi per i file che il sistema scrive
log "sistema: $USED MB, immagine da $SIZE MB"
(( SIZE * 1048576 <= 4085252096 )) || die "sistema da $SIZE MB: non entra nella partizione system (3896 MB): togli pacchetti da system/packages.txt"
rm -f "$IMG"
mke2fs -q -t ext4 -O ^metadata_csum,^orphan_file -b 4096 -L horizon-system -d "$R" "$IMG" "${SIZE}M" 2>/dev/null \
  || mke2fs -q -t ext4 -O ^metadata_csum -b 4096 -L horizon-system -d "$R" "$IMG" "${SIZE}M"
e2fsck -fn "$IMG" >/dev/null || die "filesystem del sistema con errori"
cp --sparse=always "$IMG" "$OUT/ubuntu.img"
rm -f "$OUT/system.img"
log "pronto: $OUT/ubuntu.img"
