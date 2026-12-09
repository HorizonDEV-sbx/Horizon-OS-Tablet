"""App Store di Horizon OS Tablet: Flathub (flatpak --user) e OpenStore (app click di Ubuntu Touch).

Lo usa Main.qml con pyotherside. Le app Flatpak si installano solo per l'utente (niente root) e
ricevono un collegamento in ~/.local/share/applications con X-Lomiri-Touch=true, altrimenti Lomiri
non le mostra. Le app di OpenStore si aprono nell'app OpenStore (openstore://ID), che le installa.

Gli eventi per la QML arrivano con pyotherside.send: ("progress", id, percento, testo),
("done", id, testo), ("error", id, testo).
"""
import configparser
import json
import os
import re
import shutil
import subprocess
import threading
import urllib.parse
import urllib.request

try:
    import pyotherside
except ImportError:          # prove fuori dal tablet
    class pyotherside:       # noqa: N801
        @staticmethod
        def send(*a):
            print(*a)

HERE = os.path.dirname(os.path.abspath(__file__))
FLATHUB = "https://dl.flathub.org/repo/flathub.flatpakrepo"
API = "https://flathub.org/api/v2"
OPENSTORE = "https://open-store.io/api/v4/apps"
ARCH = "aarch64"
ID_RE = re.compile(r"^[A-Za-z0-9_-]+(\.[A-Za-z0-9_-]+)+$")
APPS_DIR = os.path.expanduser("~/.local/share/applications")
EXPORTS = os.path.expanduser("~/.local/share/flatpak/exports/share")
UA = {"User-Agent": "HorizonOS-Tablet-AppStore"}
busy = set()


def _get(url, body=None, timeout=20):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, headers=dict(UA, **({"Content-Type": "application/json"} if data else {})))
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)


def catalog():
    """App consigliate (scelte perché funzionano col tocco e su ARM) più lo stato di installazione."""
    with open(os.path.join(HERE, "catalog.json")) as f:
        cat = json.load(f)
    have = installed()
    for a in cat["apps"]:
        a["installed"] = a["id"] in have
        a["source"] = a.get("source", "flathub")
        a.setdefault("icon", "https://dl.flathub.org/repo/appstream/%s/icons/128x128/%s.png" % (ARCH, a["id"]))
        a["touch"] = True
    return cat


def installed():
    if not shutil.which("flatpak"):
        return []
    p = subprocess.run(["flatpak", "--user", "list", "--app", "--columns=application"],
                       capture_output=True, text=True)
    return [x.strip() for x in p.stdout.splitlines() if x.strip()]


def search(text):
    """Cerca in Flathub (solo app per ARM 64 bit) e in OpenStore. Le app adatte al tocco vanno prima."""
    text = text.strip()
    if not text:
        return []
    out, have = [], set(installed())
    try:
        hits = _get(API + "/search", {"query": text}).get("hits", [])
        for h in hits:
            if ARCH not in (h.get("arches") or [ARCH]) or h.get("type") not in (None, "desktop-application"):
                continue
            out.append({"id": h["app_id"], "source": "flathub", "name": h.get("name", h["app_id"]),
                        "summary": h.get("summary", ""), "icon": h.get("icon") or "",
                        "touch": bool(h.get("isMobileFriendly")), "installed": h["app_id"] in have})
    except Exception as e:          # rete assente: lo dice la QML
        out.append({"id": "", "source": "error", "name": "Flathub non risponde", "summary": str(e),
                    "icon": "", "touch": False, "installed": False})
    try:
        q = urllib.parse.urlencode({"search": text, "channel": "noble", "limit": 20})
        for p in _get(OPENSTORE + "?" + q)["data"]["packages"]:
            arch = p.get("architectures") or []
            if arch and not ({"arm64", "all"} & set(arch)):
                continue
            out.append({"id": p["id"], "source": "openstore", "name": p.get("name", p["id"]),
                        "summary": p.get("tagline", ""), "icon": p.get("icon", ""), "touch": True,
                        "installed": False})
    except Exception:
        pass
    out.sort(key=lambda a: (a["source"] == "error", not a["touch"]))
    return out


def _run(app_id, cmd, ok):
    """Comando flatpak in un thread: la percentuale arriva da righe tipo "... 45%"."""
    def work():
        try:
            p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                 bufsize=1, env=dict(os.environ, LC_ALL="C"))
            last = ""
            for line in p.stdout:
                last = line.strip() or last
                m = re.search(r"(\d{1,3})%", line)
                if m:
                    pyotherside.send("progress", app_id, int(m.group(1)), "Scarico…")
            if p.wait() != 0:
                raise RuntimeError(last or "flatpak non è riuscito")
            ok()
            pyotherside.send("done", app_id, "Fatto")
        except Exception as e:
            pyotherside.send("error", app_id, str(e))
        finally:
            busy.discard(app_id)
    busy.add(app_id)
    threading.Thread(target=work, daemon=True).start()


def install(app_id):
    if not ID_RE.match(app_id) or app_id in busy:
        return False
    subprocess.run(["flatpak", "--user", "remote-add", "--if-not-exists", "flathub", FLATHUB])
    pyotherside.send("progress", app_id, 0, "Preparo…")
    _run(app_id, ["flatpak", "--user", "install", "-y", "--noninteractive", "flathub", app_id],
         lambda: link(app_id))
    return True


def remove(app_id):
    if not ID_RE.match(app_id) or app_id in busy:
        return False
    def unlink():
        try:
            os.remove(os.path.join(APPS_DIR, "horizon-flatpak-%s.desktop" % app_id))
        except OSError:
            pass
    _run(app_id, ["flatpak", "--user", "uninstall", "-y", "--noninteractive", app_id], unlink)
    return True


def launch(app_id):
    if ID_RE.match(app_id):
        subprocess.Popen(["lomiri-app-launch", "horizon-flatpak-" + app_id])


def _icon(name):
    for size in ("scalable", "512x512", "256x256", "128x128", "64x64"):
        for ext in ("svg", "png"):
            p = os.path.join(EXPORTS, "icons/hicolor", size, "apps", "%s.%s" % (name, ext))
            if os.path.exists(p):
                return p
    return name


def link(app_id):
    """Collegamento per Lomiri: nome e icona dell'app, Wayland per Mir, tocco attivo."""
    src = os.path.join(EXPORTS, "applications", app_id + ".desktop")
    cp = configparser.RawConfigParser(strict=False, interpolation=None)
    cp.optionxform = str
    name, icon = app_id, app_id
    if os.path.exists(src):
        cp.read(src)
        e = cp["Desktop Entry"] if cp.has_section("Desktop Entry") else {}
        name = e.get("Name[it]", e.get("Name", app_id))
        icon = e.get("Icon", app_id)
    os.makedirs(APPS_DIR, exist_ok=True)
    with open(os.path.join(APPS_DIR, "horizon-flatpak-%s.desktop" % app_id), "w") as f:
        f.write("[Desktop Entry]\nType=Application\nName=%s\nIcon=%s\n"
                "Exec=flatpak run --env=GDK_BACKEND=wayland --env=QT_QPA_PLATFORM=wayland "
                "--env=MOZ_ENABLE_WAYLAND=1 %s\nTerminal=false\nX-Lomiri-Touch=true\n"
                "X-Horizon-Flatpak=%s\n" % (name, _icon(icon), app_id, app_id))


def relink():
    """Ripara i collegamenti mancanti (per esempio app installate con flatpak dal terminale)."""
    for a in installed():
        if not os.path.exists(os.path.join(APPS_DIR, "horizon-flatpak-%s.desktop" % a)):
            link(a)
    return True
