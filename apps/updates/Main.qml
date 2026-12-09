/*
 * Aggiornamenti di Horizon OS Tablet: cerca, scarica, fa controllare la firma, chiede di riavviare.
 * Il lavoro lo fa updates.py (pyotherside). Licenza GPL-3.0.
 */
import QtQuick 2.15
import Lomiri.Components 1.3
import io.thp.pyotherside 1.4

MainView {
    id: root
    applicationName: "horizon-updates"
    width: units.gu(100); height: units.gu(70)
    theme.name: "Lomiri.Components.Themes.SuruDark"
    backgroundColor: "#160d1b"

    readonly property color accent: "#cc4df0"
    property string version: ""
    property var found: null          // {version, url|path, notes, size} o {error}
    property string phase: "idle"     // idle, checking, downloading, checking-sig, ready, error
    property int percent: 0
    property string message: ""

    function check() {
        phase = "checking"; message = "";
        py.call("updates.check", [], function (r) {
            found = r; phase = "idle";
            if (r.error) message = "Non riesco a controllare: " + r.error;
        });
    }
    function start() {
        if (found.path) apply(found.path);
        else { phase = "downloading"; percent = 0; py.call("updates.download", [found.url]) }
    }
    function apply(path) {
        phase = "checking-sig"; message = "Controllo la firma e preparo il sistema nuovo…";
        py.call("updates.apply", [path], function () { poll.start() });
    }

    Python {
        id: py
        Component.onCompleted: {
            addImportPath(Qt.resolvedUrl("."));
            importModule("updates", function () {
                py.call("updates.current", [], function (v) { root.version = v });
                py.call("updates.status", [], function (s) { if (s.state === "ready") { root.phase = "ready"; root.message = "" } else root.check() });
            });
        }
        onReceived: {
            if (data[0] === "progress") root.percent = data[1];
            else if (data[0] === "downloaded") root.apply(data[1]);
            else { root.phase = "error"; root.message = data[1] }
        }
        onError: { root.phase = "error"; root.message = traceback.split("\n").slice(-2).join(" ") }
    }

    Timer {
        id: poll
        interval: 1500; repeat: true
        onTriggered: py.call("updates.status", [], function (s) {
            if (s.state === "ready") { stop(); root.phase = "ready" }
            else if (s.state === "error") { stop(); root.phase = "error"; root.message = s.message }
            else if (s.state === "copying") root.message = "Firma corretta. Preparo il sistema nuovo…";
        })
    }

    Page {
        anchors.fill: parent
        header: PageHeader {
            title: "Aggiornamenti"
            StyleHints { backgroundColor: "#1f1226"; foregroundColor: "white"; dividerColor: root.accent }
        }
        Column {
            anchors { top: parent.header.bottom; left: parent.left; right: parent.right; margins: units.gu(4) }
            spacing: units.gu(2.5)

            Label { text: "Horizon OS Tablet " + root.version; color: "white"; textSize: Label.XLarge; font.weight: Font.DemiBold }

            Label {
                width: parent.width; wrapMode: Text.Wrap; color: "#e8dcef"; textSize: Label.Large
                text: root.phase === "checking" ? "Cerco aggiornamenti…"
                    : root.phase === "downloading" ? "Scarico Horizon OS Tablet " + root.found.version + " (" + root.percent + "%)"
                    : root.phase === "checking-sig" ? "Horizon OS Tablet " + (root.found ? root.found.version : "")
                    : root.phase === "ready" ? "L'aggiornamento è pronto. Si installa al prossimo riavvio (qualche minuto, non spegnere il tablet)."
                    : root.found && root.found.version ? "È disponibile Horizon OS Tablet " + root.found.version
                    : root.phase === "error" ? "L'aggiornamento non è riuscito"
                    : "Il sistema è aggiornato."
            }
            ProgressBar {
                visible: root.phase === "downloading" || root.phase === "checking-sig" || root.phase === "checking"
                width: parent.width
                indeterminate: root.phase !== "downloading"
                minimumValue: 0; maximumValue: 100; value: root.percent
            }
            Label { visible: root.message.length > 0; width: parent.width; wrapMode: Text.Wrap; color: "#cdbbd6"; text: root.message }
            Label {
                visible: !!(root.found && root.found.notes) && root.phase !== "ready"
                width: parent.width; wrapMode: Text.Wrap; color: "#cdbbd6"; textFormat: Text.MarkdownText
                text: root.found && root.found.notes ? root.found.notes : ""
            }
            Row {
                spacing: units.gu(2)
                Button {
                    visible: root.phase === "idle" && !!(root.found && root.found.version)
                    text: root.found && root.found.path ? "Installa" : "Scarica e installa"
                    color: root.accent
                    onClicked: root.start()
                }
                Button {
                    visible: root.phase === "ready"
                    text: "Riavvia ora"; color: root.accent
                    onClicked: py.call("updates.reboot", [])
                }
                Button {
                    visible: root.phase === "idle" || root.phase === "error"
                    text: "Controlla di nuovo"
                    onClicked: root.check()
                }
            }
            Label {
                width: parent.width; wrapMode: Text.Wrap; color: "#9a86a4"; textSize: Label.Small
                text: "Gli aggiornamenti sono firmati da Horizon: un file modificato o non firmato non viene installato. Puoi anche copiare horizon-os-tablet-update-VERSIONE.tar nella cartella Download. Le tue app e i tuoi file restano."
            }
        }
    }
}
