"""Aggiornamenti di Horizon OS Tablet (per Main.qml con pyotherside).

1. check(): cerca horizon-os-tablet-update-VERSIONE.tar nelle release di GitHub di Horizon-OS-Tablet
   e nella cartella Download (per chi lo copia a mano).
2. download(url): lo scarica in ~/.local/share/horizon-update/.
3. apply(path): scrive il file "request"; il servizio di sistema horizon-update-apply controlla la firma
   Ed25519, prepara il sistema nuovo su /userdata e scrive status.json.
4. reboot(): al riavvio l'initramfs scrive il sistema nuovo nella partizione system (e boot.img).
Eventi per la QML: ("progress", percento), ("downloaded", percorso), ("error", testo).
"""
import glob
import json
import os
import re
import subprocess
import threading
import urllib.request

try:
    import pyotherside
except ImportError:
    class pyotherside:       # noqa: N801
        @staticmethod
        def send(*a):
            print(*a)

REPO = "HorizonDEV-sbx/Horizon-OS-Tablet"
RELEASES = "https://api.github.com/repos/%s/releases?per_page=10" % REPO
UDIR = os.path.expanduser("~/.local/share/horizon-update")
STATUS = os.path.join(UDIR, "status.json")
NAME_RE = re.compile(r"^horizon-os-tablet-update-(\d+(?:\.\d+)*)\.tar$")


def vtuple(v):
    return tuple(int(x) for x in str(v).split(".") if x.isdigit())


def current():
    try:
        return open("/usr/share/horizon/version").read().strip()
    except OSError:
        return "0"


def check():
    """L'aggiornamento più nuovo di quello installato: {version, url|path, notes, size} oppure {}."""
    best, cur, err = None, vtuple(current()), ""
    for path in glob.glob(os.path.expanduser("~/Downloads/horizon-os-tablet-update-*.tar")) + \
            glob.glob(os.path.join(UDIR, "horizon-os-tablet-update-*.tar")):
        m = NAME_RE.match(os.path.basename(path))
        if m and vtuple(m.group(1)) > cur and (not best or vtuple(m.group(1)) > vtuple(best["version"])):
            best = {"version": m.group(1), "path": path, "notes": "", "size": os.path.getsize(path)}
    try:
        req = urllib.request.Request(RELEASES, headers={"User-Agent": "HorizonOS-Tablet-Updates",
                                                        "Accept": "application/vnd.github+json"})
        with urllib.request.urlopen(req, timeout=20) as r:
            rels = json.load(r)
        for rel in rels:
            if rel.get("draft") or rel.get("prerelease"):
                continue
            for a in rel.get("assets", []):
                m = NAME_RE.match(a["name"])
                if m and vtuple(m.group(1)) > cur and (not best or vtuple(m.group(1)) > vtuple(best["version"])):
                    best = {"version": m.group(1), "url": a["browser_download_url"],
                            "notes": rel.get("body") or "", "size": a.get("size", 0)}
    except Exception as e:
        err = str(e)
    if best:
        return best
    return {"error": err} if err else {}


def download(url):
    """Scarica in background; la firma la controlla il servizio di sistema, non questa app."""
    if not url.startswith("https://github.com/" + REPO + "/releases/download/"):
        pyotherside.send("error", "indirizzo non previsto")
        return

    def work():
        os.makedirs(UDIR, exist_ok=True)
        dest = os.path.join(UDIR, url.rsplit("/", 1)[1])
        part = dest + ".part"
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "HorizonOS-Tablet-Updates"})
            with urllib.request.urlopen(req, timeout=60) as r, open(part, "wb") as f:
                total = int(r.headers.get("Content-Length") or 0)
                done, last = 0, -1
                while True:
                    chunk = r.read(1 << 20)
                    if not chunk:
                        break
                    f.write(chunk)
                    done += len(chunk)
                    if total:
                        p = done * 100 // total
                        if p != last:
                            pyotherside.send("progress", p)
                            last = p
            os.replace(part, dest)
            pyotherside.send("downloaded", dest)
        except Exception as e:
            try:
                os.remove(part)
            except OSError:
                pass
            pyotherside.send("error", str(e))
    threading.Thread(target=work, daemon=True).start()


def apply(path):
    os.makedirs(UDIR, exist_ok=True)
    try:
        os.remove(STATUS)
    except OSError:
        pass
    tmp = os.path.join(UDIR, "request.tmp")
    with open(tmp, "w") as f:
        f.write(os.path.abspath(path) + "\n")
    os.replace(tmp, os.path.join(UDIR, "request"))
    return True


def status():
    try:
        with open(STATUS) as f:
            return json.load(f)
    except (OSError, ValueError):
        return {}


def reboot():
    subprocess.Popen(["dbus-send", "--system", "--print-reply", "--dest=org.freedesktop.login1",
                      "/org/freedesktop/login1", "org.freedesktop.login1.Manager.Reboot", "boolean:true"])
