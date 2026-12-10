#!/bin/sh
# Horizon OS Tablet — zip di diagnosi per TWRP. NON scrive nessuna partizione: legge e salva in
# horizon-diagnostica.txt, accanto allo zip (scheda SD), quello che serve a capire un avvio fallito:
# log del kernel dell'avvio prima (pstore, last_kmsg, expdb di MediaTek), partizioni, boot.img, sistema e dati.
OUTFD=$2
ZIP=$3
OUT="$(dirname "$ZIP")/horizon-diagnostica.txt"
ui() { printf 'ui_print %s\nui_print\n' "$*" >> /proc/self/fd/$OUTFD 2>/dev/null; }
ui "Horizon OS Tablet: diagnosi (non modifica nulla)"
BN=""
for d in /dev/block/by-name /dev/block/platform/bootdevice/by-name /dev/block/platform/*/by-name /dev/block/platform/*/*/by-name; do
  [ -e "$d/boot" ] && { BN=$d; break; }
done
sec() { echo; echo "======== $*"; }
size() { blockdev --getsize64 "$(readlink -f "$BN/$1")" 2>/dev/null; }
{
  sec "versione zip"; echo "@VERSION@"
  sec "proprietà"; getprop 2>/dev/null | grep -E 'ro\.(product|build|boot|bootloader|hardware|twrp)|ro\.vendor\.build|mediatek'
  sec "riga di comando del TWRP"; cat /proc/cmdline
  sec "pstore (log del kernel dell'avvio prima)"; ls -l /sys/fs/pstore 2>&1
  for f in /sys/fs/pstore/*; do [ -f "$f" ] && { echo "--- $f"; cat "$f"; }; done
  sec "last_kmsg"; cat /proc/last_kmsg 2>&1 | tail -n 3000
  sec "partizioni ($BN)"; ls -l "$BN" 2>&1
  for p in boot dtbo vendor vbmeta system userdata lk lk2 tee1 tee2 recovery product; do echo "$p $(size $p)"; done
  sec "boot: intestazione e riga di comando"
  dd if="$BN/boot" bs=2048 count=1 2>/dev/null | strings | head -n 5
  sec "impronte (inizio delle partizioni)"
  for p in boot dtbo vbmeta; do echo "$p $(dd if="$BN/$p" bs=1048576 count=8 2>/dev/null | sha256sum | cut -d' ' -f1)"; done
  sec "system"
  blkid "$(readlink -f "$BN/system")" 2>&1
  mkdir -p /tmp/hzsys
  if mount -t ext4 -o ro "$(readlink -f "$BN/system")" /tmp/hzsys 2>&1; then
    echo "versione: $(cat /tmp/hzsys/usr/share/horizon/version 2>&1)"
    ls -l /tmp/hzsys/var/lib/lxc/android/ 2>&1
    ls /tmp/hzsys/lib/modules 2>&1
    umount /tmp/hzsys
  fi
  sec "userdata"
  blkid "$(readlink -f "$BN/userdata")" 2>&1
  mkdir -p /tmp/hzdata
  if mount -t ext4 -o ro "$(readlink -f "$BN/userdata")" /tmp/hzdata 2>&1; then
    ls -la /tmp/hzdata 2>&1
    ls -la /tmp/hzdata/horizon-update 2>&1
    for d in /tmp/hzdata/system-data/var/log /tmp/hzdata/user-data/phablet/.cache/upstart; do
      [ -d $d ] && { echo "--- $d"; ls -la $d; }
    done
    for f in /tmp/hzdata/system-data/var/log/syslog /tmp/hzdata/system-data/var/log/lxc/android.log /tmp/hzdata/system-data/var/log/boot.log; do
      [ -f $f ] && { echo "--- $f (ultime righe)"; tail -n 400 $f; }
    done
    if [ -d /tmp/hzdata/system-data/var/log/journal ]; then echo "--- journal presente:"; ls -laR /tmp/hzdata/system-data/var/log/journal | head -n 20; fi
    umount /tmp/hzdata
  fi
  sec "expdb (log di MediaTek, ultime righe leggibili)"
  strings "$BN/expdb" 2>/dev/null | tail -n 600
} > "$OUT" 2>&1
sync
if [ -s "$OUT" ]; then
  ui "Salvato: $OUT"
  ui "Mandalo a chi ti segue (è un file di testo)."
else
  ui "ERRORE: non riesco a scrivere $OUT"
  exit 1
fi
exit 0
