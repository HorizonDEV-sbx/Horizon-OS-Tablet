#!/bin/sh
# Horizon OS Tablet @VERSION@ (Linux: Ubuntu Touch 24.04) — installazione da TWRP sul Lenovo TB-X606X.
# Scrive boot, dtbo, vendor (Android 9 di Lenovo), vbmeta senza verifica e il sistema Horizon nella
# partizione system (il kernel lo cerca lì: systempart= nella riga di comando), poi formatta i dati in ext4.
# Non tocca bootloader (lk, preloader), modem, nvram, nvdata, persist, protect: lì ci sono IMEI e calibrazioni.
# Usa solo "unzip -p" (c'è in ogni TWRP): le dimensioni dei file stanno in SIZES, le impronte in SHA256SUMS.
OUTFD=$2
ZIP=$3
LOG=/tmp/horizon-install.log
: > $LOG
# TWRP legge i messaggi da OUTFD; ">&$OUTFD" non funziona in mksh con descrittori da 10 in su,
# /proc/self/fd/$OUTFD sì (come fa Magisk). Tutto va anche nel registro.
ui() {
  printf 'ui_print %s\nui_print\n' "$*" >> /proc/self/fd/$OUTFD 2>/dev/null || printf 'ui_print %s\nui_print\n' "$*" >&$OUTFD
  echo "$*" >> $LOG
}
progress() { echo "set_progress $1" >> /proc/self/fd/$OUTFD 2>/dev/null; }
# il registro va anche accanto allo zip (per esempio sulla scheda SD), da leggere al computer
savelog() { cp $LOG "$(dirname "$ZIP")/horizon-install.log" 2>/dev/null; cp $LOG /tmp/recovery-horizon.log 2>/dev/null; }
WROTE=0
fail() {
  ui "ERRORE: $*"
  if [ $WROTE = 0 ]; then ui "Il tablet non è stato toccato."; else ui "Installazione a metà: rifai lo zip prima di riavviare."; fi
  ui "Registro: horizon-install.log accanto allo zip"
  savelog
  exit 1
}
exec 2>>$LOG
set -x
ui "--------------------------------------------"
ui " Horizon OS Tablet @VERSION@ (Linux)"
ui " Ubuntu Touch 24.04 + Halium 9"
ui "--------------------------------------------"

# 1) è il tablet giusto? (i TWRP non ufficiali mettono il nome in proprietà diverse)
ID=""
for p in ro.product.device ro.product.model ro.build.product ro.product.name ro.product.vendor.device ro.product.system.device ro.boot.hardware; do
  ID="$ID $(getprop $p 2>/dev/null)"
done
case "$ID" in
  *X606*|*x606*|*achilles6*) ;;
  *) fail "questo zip è solo per il Lenovo TB-X606X/F (proprietà:$ID)";;
esac

# 2) partizioni
BN=""
for d in /dev/block/by-name /dev/block/platform/bootdevice/by-name /dev/block/platform/*/by-name /dev/block/platform/*/*/by-name; do
  [ -e "$d/boot" ] && { BN=$d; break; }
done
[ -n "$BN" ] || fail "non trovo le partizioni (by-name)"
for p in boot vendor vbmeta system userdata; do
  [ -e "$BN/$p" ] || fail "manca la partizione $p"
done
size() {
  local dev s
  dev=$(readlink -f "$BN/$1")
  s=$(blockdev --getsize64 "$dev" 2>/dev/null)
  [ -n "$s" ] || s=$(( $(cat /sys/class/block/$(basename "$dev")/size) * 512 ))
  echo "$s"
}
unzip -p "$ZIP" SIZES > /tmp/horizon.sizes 2>/dev/null && [ -s /tmp/horizon.sizes ] || fail "lo zip è incompleto (manca SIZES): riscaricalo"
unzip -p "$ZIP" SHA256SUMS > /tmp/horizon.sha256 2>/dev/null && [ -s /tmp/horizon.sha256 ] || fail "lo zip è incompleto (manca SHA256SUMS): riscaricalo"
# file → partizione
part() { case $1 in vbmeta-disabled.img) echo vbmeta;; ubuntu.img) echo system;; *) echo ${1%.img};; esac; }
while read -r name bytes; do
  p=$(part $name)
  [ -e "$BN/$p" ] || { [ $p = dtbo ] && continue; fail "manca la partizione $p"; }
  s=$(size $p)
  [ "$bytes" -le "$s" ] || fail "$name ($bytes byte) non entra nella partizione $p ($s byte)"
done < /tmp/horizon.sizes

# 2b) bootloader: il kernel di Horizon è quello Android 9 e con il bootloader (lk) di Android 10 va in
#     bootloop. Sul tablet deve esserci il firmware Lenovo Android 9 (S100109) messo con SP Flash Tool.
if unzip -p "$ZIP" LK_ANDROID9 > /tmp/horizon.lk 2>/dev/null && [ -s /tmp/horizon.lk ]; then
  read -r LKSIZE LKSUM LKFW < /tmp/horizon.lk
  GOT=$(dd if="$BN/lk" bs=$LKSIZE count=1 2>/dev/null | sha256sum | cut -d' ' -f1)
  if [ "$GOT" != "$LKSUM" ]; then
    ui "Il bootloader del tablet non è quello di Android 9 ($LKFW)."
    ui "Con questo Horizon andrebbe in bootloop."
    fail "prima rimetti il firmware Lenovo Android 9 con SP Flash Tool (vedi README), poi TWRP e questo zip"
  fi
  ui "Bootloader Android 9: ok"
fi

# 3) smonta tutto quello che TWRP ha montato
for m in /system_root /system /vendor /product /data /sdcard; do umount "$m" 2>/dev/null; done

# 4) impronte: controlla tutto prima di scrivere
ui "Controllo dei file (qualche minuto)..."
while read -r sum name; do
  got=$(unzip -p "$ZIP" "$name" | sha256sum | cut -d' ' -f1)
  [ "$got" = "$sum" ] || fail "$name è danneggiato (impronta diversa): riscarica lo zip"
done < /tmp/horizon.sha256
progress 0.3

# 5) dati in ext4 (Android li lascia cifrati). Si prova prima a formattarli; se TWRP non ha gli strumenti
#    vanno bene anche dati già formattati da "Wipe -> Format Data".
UD=$(readlink -f "$BN/userdata")
ui "Formatto i dati (tutto viene cancellato)..."
FORMATTED=0
for mk in /sbin/mke2fs /system/bin/mke2fs /system/bin/mkfs.ext4 /sbin/mkfs.ext4; do
  if [ -x $mk ] && $mk -F -t ext4 -L userdata "$UD" >/dev/null 2>&1; then FORMATTED=1; break; fi
done
if [ $FORMATTED = 0 ] && command -v make_ext4fs >/dev/null 2>&1 && make_ext4fs "$UD" >/dev/null 2>&1; then FORMATTED=1; fi
if [ $FORMATTED = 0 ]; then
  mkdir -p /tmp/hzdata
  if mount -t ext4 "$UD" /tmp/hzdata 2>/dev/null; then
    umount /tmp/hzdata; ui "Uso i dati già formattati in ext4."
  else
    fail "non riesco a formattare i dati: in TWRP fai Wipe -> Format Data (scrivi yes), poi rifai lo zip"
  fi
fi
progress 0.35

write() {  # file partizione
  ui "Scrivo $2..."
  WROTE=1
  unzip -p "$ZIP" "$1" | dd of="$BN/$2" bs=4194304 2>/dev/null || fail "scrittura di $2 non riuscita"
  sync
}
write vbmeta-disabled.img vbmeta;  progress 0.4
write boot.img boot;               progress 0.45
if grep -q ' dtbo.img$' /tmp/horizon.sha256 && [ -e "$BN/dtbo" ]; then write dtbo.img dtbo; fi
write vendor.img vendor;           progress 0.55
ui "Scrivo il sistema Horizon (qualche minuto)..."
write ubuntu.img system;           progress 1.0
ui ""
ui "Fatto. Riavvia il sistema (Reboot -> System)."
ui "Il primo avvio dura qualche minuto."
ui "Se TWRP propone di installare la sua app: NO."
savelog
exit 0
