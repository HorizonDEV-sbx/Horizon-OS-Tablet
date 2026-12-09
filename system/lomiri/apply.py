#!/usr/bin/env python3
"""Applica Horizon a Lomiri (Ubuntu Touch 24.04) nel sistema in costruzione:
- barra a pillola, menu Start e orologio in alto (system/lomiri/Horizon/*.qml, innestati in Shell.qml);
- accento #cc4df0 nei temi del toolkit (SuruDark e Ambiance);
- Horizon Setup: pagine del Wizard di Lomiri con i colori Horizon, la pagina Horizon Account,
  senza le pagine degli aggiornamenti OTA di UBports (Horizon ha i suoi), italiano proposto se non si sa altro.
Ogni modifica controlla di trovare il testo atteso: se Lomiri cambia, la build si ferma invece di
produrre un sistema rotto. Uso: apply.py <radice del sistema>"""
import os
import re
import shutil
import subprocess
import sys

R = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
LOMIRI = os.path.join(R, "usr/share/lomiri")
ACCENT = "#cc4df0"


def log(msg):
    print("[tablet lomiri]", msg, flush=True)


def patch(rel, pairs, base=LOMIRI):
    path = os.path.join(base, rel)
    s = open(path, encoding="utf-8").read()
    for old, new in pairs:
        if new in s and old not in s:
            continue  # già applicata
        if s.count(old) != 1:
            sys.exit(f"[tablet lomiri] ERRORE: in {rel} il testo atteso compare {s.count(old)} volte: {old[:70]!r}")
        s = s.replace(old, new)
    open(path, "w", encoding="utf-8").write(s)


# --- 1) barra a pillola, Start, orologio ---
dst = os.path.join(LOMIRI, "Horizon")
shutil.rmtree(dst, ignore_errors=True)
shutil.copytree(os.path.join(HERE, "Horizon"), dst)

DOCK = '''
        // ---- Horizon OS Tablet: menu Start, barra a pillola e orologio in alto ----
        readonly property bool horizonVisible: shell.mode !== "greeter" && !greeter.shown && !wizard.active
                                               && !tutorial.running

        HorizonStart {
            id: horizonStart
            objectName: "horizonStart"
            anchors.fill: parent
            anchors.topMargin: panel.panelHeight
            shown: false
            visible: overlay.horizonVisible && opacity > 0
            onClose: shown = false
            onLaunch: {
                shown = false;
                greeter.notifyUserRequestedApp();
                shell.activateApplication(appId);
            }
        }

        HorizonDock {
            id: horizonDock
            objectName: "horizonDock"
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: units.gu(2) }
            visible: overlay.horizonVisible && (shell.atDesktop || horizonStart.shown)
            startOpen: horizonStart.shown
            onStartClicked: horizonStart.shown = !horizonStart.shown
            onLaunch: {
                horizonStart.shown = false;
                greeter.notifyUserRequestedApp();
                shell.activateApplication(appId);
            }
        }

        HorizonClock {
            objectName: "horizonClock"
            anchors { horizontalCenter: parent.horizontalCenter; top: parent.top }
            height: panel.minimizedPanelHeight
            verticalAlignment: Text.AlignVCenter
            visible: overlay.horizonVisible && !panel.fullscreenMode && panel.indicators.fullyClosed
        }

        KeyboardShortcutsOverlay {'''

patch("Shell.qml", [
    ('import "Launcher"\n', 'import "Launcher"\nimport "Horizon"\n'),
    ('\n        KeyboardShortcutsOverlay {', DOCK),
])
log("barra a pillola, menu Start e orologio in alto")

# --- 2) accento Horizon nei temi del toolkit ---
qml = os.path.join(R, "usr/lib/aarch64-linux-gnu/qt5/qml/Lomiri/Components/Themes")
n = 0
for theme in ("SuruDark", "Ambiance"):
    # le tinte stanno in <Tema>Normal.qml (Palette.qml ha solo le differenze per gli stati disattivati)
    p = os.path.join(qml, theme, "1.3", theme + "Normal.qml")
    if not os.path.exists(p):
        continue
    s = open(p, encoding="utf-8").read()
    # focus = contorno degli elementi attivi, activity = barre e interruttori, selection = selezione del testo
    s2, a = re.subn(r'^(\s*(?:focus|activity)\s*:\s*)LomiriColors\.\w+\s*$', r'\g<1>"%s"' % ACCENT, s, flags=re.M)
    s2, b = re.subn(r'^(\s*selection\s*:\s*)Qt\.rgba\(.*\)\s*$', r'\g<1>Qt.rgba(0.8, 0.3, 0.94, 0.4)', s2, flags=re.M)
    if (a, b) != (2, 1):
        sys.exit(f"[tablet lomiri] ERRORE: {p} è cambiato (focus/activity {a}, selection {b})")
    open(p, "w", encoding="utf-8").write(s2)
    n += 1
if not n:
    sys.exit("[tablet lomiri] ERRORE: non ho trovato le tavolozze dei temi di Lomiri")
log(f"accento {ACCENT} in {n} temi")

# --- 3) Horizon Setup (Wizard di Lomiri) ---
pages = os.path.join(LOMIRI, "Wizard/Pages")
for f in ("11-changelog.qml", "79-system-update.qml", "10-welcome-update.qml"):
    p = os.path.join(pages, f)
    if os.path.exists(p):
        os.rename(p, p + ".disabled")
for f in os.listdir(os.path.join(HERE, "Wizard")):
    shutil.copy(os.path.join(HERE, "Wizard", f), os.path.join(pages, f))
patch("Wizard/Pages/10-welcome.qml", [
    ('detectedLang = "en_US"; // fallback to default lang', 'detectedLang = "it_IT"; // Horizon: italiano proposto'),
])
# colori: testata viola Horizon e sfondi del benvenuto dalla foto di Horizon (immagini fatte da branding.py)
for name in ("Desktop_header_bkg.png", "Phone_header_bkg.png", "Desktop_splash_screen_bkg.png", "Phone_splash_screen_bkg.png"):
    src = os.path.join(R, "usr/share/horizon/wizard", name)
    if os.path.exists(src):
        shutil.copy(src, os.path.join(pages, "data", name))
patch("Wizard/Pages.qml", [('color: "#fdfdfd"', 'color: "#fbf6fd"')])
patch("Wizard/Page.qml", [('readonly property color textColor: LomiriColors.slate',
                           'readonly property color textColor: "#2a1633"')])
log("Horizon Setup: lingua, tastiera, Wi-Fi, fuso orario, utente, Horizon Account, sicurezza, pronto")

# --- 4) i QML modificati non devono usare la cache compilata vecchia ---
subprocess.run(["find", LOMIRI, "-name", "*.qmlc", "-delete"], check=False)
