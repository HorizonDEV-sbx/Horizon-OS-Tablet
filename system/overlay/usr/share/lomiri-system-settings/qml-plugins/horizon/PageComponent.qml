/*
 * Impostazioni → Horizon: versione, Horizon Account (accesso e uscita), Aggiornamenti, Horizon Kinect.
 * Usa /usr/share/horizon/apps/common (hzaccount.py, lo stesso client del PC, e hztablet.py).
 * GPL-3.0, come lomiri-system-settings.
 */
import QtQuick 2.12
import SystemSettings 1.0
import Lomiri.Components 1.3
import io.thp.pyotherside 1.4

ItemPage {
    id: root
    title: "Horizon"
    flickable: flick

    property string version: ""
    property var acc: ({logged: false})
    property bool busy: false
    property string message: ""
    property bool messageOk: false

    function refresh() { py.call("hztablet.account", [], function (a) { root.acc = a; if (a.server && !server.text) server.text = a.server }) }

    Python {
        id: py
        Component.onCompleted: {
            addImportPath("/usr/share/horizon/apps/common");
            importModule("hztablet", function () {
                importModule("hzaccount", function () {});
                call("hztablet.version", [], function (v) { root.version = v });
                root.refresh();
            });
        }
        onError: { root.busy = false; root.messageOk = false; root.message = "Errore: " + traceback.split("\n").slice(-2).join(" ") }
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.height + units.gu(4)
        Column {
            id: col
            x: units.gu(2); width: parent.width - units.gu(4)
            spacing: units.gu(2)
            Item { width: 1; height: units.gu(1) }

            Row {
                spacing: units.gu(2)
                Image { source: "/usr/share/horizon/logo.svg"; width: units.gu(7); height: width; sourceSize.width: width }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    Label { text: "Horizon OS Tablet " + root.version; textSize: Label.Large; font.weight: Font.DemiBold }
                    Label { text: "Basato su Ubuntu Touch 24.04 (UBports)"; textSize: Label.Small; opacity: 0.7 }
                }
            }

            Label { text: "Horizon Account"; textSize: Label.Large; color: "#cc4df0" }
            Label {
                width: parent.width; wrapMode: Text.Wrap
                text: root.acc.logged
                    ? "Collegato come " + root.acc.email + ". Il tablet («" + root.acc.name + "») compare tra i tuoi dispositivi e lo sfondo si sincronizza."
                    : "Accedi per vedere il tablet tra i tuoi dispositivi sul PC e sincronizzare lo sfondo."
            }
            TextField { id: server; visible: !root.acc.logged; width: parent.width; placeholderText: "Indirizzo del server"; inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoPredictiveText }
            TextField { id: email; visible: !root.acc.logged; width: parent.width; placeholderText: "Email"; inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoPredictiveText }
            TextField { id: password; visible: !root.acc.logged; width: parent.width; placeholderText: "Password"; echoMode: TextInput.Password }
            Button {
                visible: !root.acc.logged
                text: root.busy ? "Accesso…" : "Accedi"
                color: "#cc4df0"
                enabled: !root.busy && server.text && email.text && password.text
                onClicked: {
                    root.busy = true; root.message = "";
                    py.call("hzaccount.login", [server.text, email.text, password.text, null], function () {
                        root.busy = false; root.messageOk = true; root.message = "Accesso fatto."; password.text = ""; root.refresh();
                    });
                }
            }
            Button {
                visible: root.acc.logged
                text: "Esci dall'account"
                onClicked: py.call("hzaccount.logout", [], function () { root.messageOk = true; root.message = "Sei uscito dall'account."; root.refresh() })
            }
            Label { visible: root.message !== ""; width: parent.width; wrapMode: Text.Wrap; color: root.messageOk ? theme.palette.normal.positive : theme.palette.normal.negative; text: root.message }

            Label { text: "Sistema"; textSize: Label.Large; color: "#cc4df0" }
            Button { width: parent.width; text: "Aggiornamenti di Horizon OS"; onClicked: py.call("hztablet.open_app", ["updates"]) }
            Button { width: parent.width; text: "Horizon Kinect (secondo schermo del PC)"; onClicked: py.call("hztablet.open_app", ["kinect"]) }
            Button { width: parent.width; text: "App Store"; onClicked: py.call("hztablet.open_app", ["appstore"]) }
        }
    }
}
