#!/usr/bin/env python3
"""Aggiunge i file di port/ramdisk-overlay all'initramfs di un boot.img Android (intestazione v0/v1).

  boot-ramdisk.py ORIGINALE.img EXTRA.cpio.gz NUOVO.img [RIGA_DI_COMANDO]

EXTRA è un secondo archivio cpio (newc, gzip) accodato alla ramdisk: il kernel estrae gli archivi
uno dopo l'altro e un file già presente viene sostituito (così ORDER di local-premount prende il
posto di quello di Halium). Kernel, second e recovery_dtbo restano identici; cambiano solo la
dimensione della ramdisk, l'offset di recovery_dtbo e l'id (SHA-1, come mkbootimg). Con RIGA_DI_COMANDO
cambia anche la riga di comando del kernel (quella di port/deviceinfo), senza ricompilare il kernel."""
import hashlib
import struct
import sys

src, extra, dst = sys.argv[1:4]
cmdline = sys.argv[4].encode() if len(sys.argv) > 4 else None
b = bytearray(open(src, "rb").read())
if b[:8] != b"ANDROID!":
    sys.exit("non è un boot.img Android")
ksize, kaddr, rsize, raddr, ssize, saddr, tags, page, hver = struct.unpack_from("<9I", b, 8)
if hver > 1:
    sys.exit(f"intestazione v{hver} non prevista")


def pages(n):
    return (n + page - 1) // page * page


off = page
kernel = bytes(b[off:off + ksize]); off += pages(ksize)
ramdisk = bytes(b[off:off + rsize]); off += pages(rsize)
second = bytes(b[off:off + ssize]); off += pages(ssize)
dsize = struct.unpack_from("<I", b, 1632)[0] if hver == 1 else 0
dtbo = bytes(b[off:off + dsize])

add = open(extra, "rb").read()
# gli archivi accodati devono partire allineati a 4 byte
pad = (-len(ramdisk)) % 4
ramdisk = ramdisk + b"\0" * pad + add

hdr = bytearray(b[:page])
if cmdline is not None:
    if len(cmdline) > 511:
        sys.exit("riga di comando troppo lunga (massimo 511 byte)")
    hdr[64:576] = cmdline.ljust(512, b"\0")
    hdr[608:1632] = b"\0" * 1024  # extra_cmdline
struct.pack_into("<I", hdr, 16, len(ramdisk))
if hver == 1:
    dtbo_off = page + pages(ksize) + pages(len(ramdisk)) + pages(ssize)
    struct.pack_into("<Q", hdr, 1636, dtbo_off if dsize else 0)
sha = hashlib.sha1()
for part in (kernel, ramdisk, second) + ((dtbo,) if hver == 1 else ()):
    sha.update(part)
    sha.update(struct.pack("<I", len(part)))
hdr[576:608] = sha.digest().ljust(32, b"\0")


def padded(x):
    return x + b"\0" * (pages(len(x)) - len(x))


with open(dst, "wb") as f:
    f.write(hdr)
    for part in (kernel, ramdisk, second) + ((dtbo,) if hver == 1 and dsize else ()):
        f.write(padded(part))
print(f"[tablet] initramfs: aggiunti {len(add)} byte di file Horizon (ramdisk {rsize} → {len(ramdisk)})")
