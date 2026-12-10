#!/bin/bash
# Firmware Lenovo Android 9 pronto per mtkclient (il "Download Only" di SP Flash Tool, ma dal Mac):
# immagini raw (le sparse convertite) in $OUT/../android9-<build>/ e partitions.txt "partizione file".
# Restano fuori: preloader (il file Lenovo non ha l'intestazione EMMC_BOOT che SP Flash Tool aggiunge:
# scritto così non partirebbe più nulla; resta quello che c'è), recovery (così resta TWRP), userdata (si azzera l'inizio: Android 9 lo riformatta,
# poi lo zip di Horizon lo formatta di nuovo) e tutto quello che SP Flash Tool non scrive (nvram, nvdata...).
source /src/build/common.sh
FW=$W/vendor/fw
SC=$FW/MT6765_Android_scatter.txt
[[ -f $SC ]] || die "manca il firmware estratto: ./build.sh vendor"
BUILD=$(sed -n 's/.*_\(S[0-9]\{6\}\)_.*/\1/p' <<<"$(cat "$W/vendor/firmware.sha256" 2>/dev/null; ls /src/work/download)" | head -1)
D=/src/work/out/android9-${BUILD:-firmware}
rm -rf "$D"; mkdir -p "$D"
python3 - "$SC" > "$W/a9-parts.txt" <<'PY'
import re, sys
txt = open(sys.argv[1], errors="replace").read()
for blk in re.split(r"\n- partition_index:", txt):
    n = re.search(r"partition_name:\s*(\S+)", blk); f = re.search(r"file_name:\s*(\S+)", blk)
    d = re.search(r"is_download:\s*(\S+)", blk); r = re.search(r"region:\s*(\S+)", blk)
    if n and f and d and d.group(1) == "true" and f.group(1) != "NONE":
        print(n.group(1), f.group(1), r.group(1) if r else "EMMC_USER")
PY
: > "$D/partitions.txt"
while read -r part file region; do
  case $part in preloader|recovery|userdata) continue;; esac
  base=${file%.*}; ext=${file##*.}
  src=""; for c in "$base-verified.$ext" "$file"; do [[ -f $FW/$c ]] && { src=$c; break; }; done
  [[ -n $src ]] || die "manca $file per $part"
  out=$part.bin
  if file "$FW/$src" | grep -q 'Android sparse'; then simg2img "$FW/$src" "$D/$out"; else cp "$FW/$src" "$D/$out"; fi
  echo "$part $out $region" >> "$D/partitions.txt"
  log "$part <- $src"
done < "$W/a9-parts.txt"
head -c 67108864 /dev/zero > "$D/userdata-azzera.bin"
echo "userdata userdata-azzera.bin EMMC_USER" >> "$D/partitions.txt"
(cd "$D" && sha256sum *.bin > SHA256SUMS)
log "pronto: ${D#/src/} ($(du -sh "$D" | cut -f1))"
