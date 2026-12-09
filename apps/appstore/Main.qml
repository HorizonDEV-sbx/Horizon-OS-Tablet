/*
 * App Store di Horizon OS Tablet: app consigliate, ricerca in Flathub e OpenStore, installa e rimuovi.
 * Il lavoro lo fa store.py (pyotherside). Licenza GPL-3.0.
 */
import QtQuick 2.15
import QtQuick.Layouts 1.15
import Lomiri.Components 1.3
import io.thp.pyotherside 1.4

MainView {
    id: root
    applicationName: "horizon-appstore"
    width: units.gu(130); height: units.gu(80)
    theme.name: "Lomiri.Components.Themes.SuruDark"
    backgroundColor: "#160d1b"

    readonly property color accent: "#cc4df0"
    property var featured: []
    property var results: []
    property bool searching: false
    property var progress: ({})       // id -> {p, text}
    property string toast: ""

    function setProgress(id, p, t) { var c = Object.assign({}, progress); c[id] = {p: p, text: t}; progress = c }
    function clearProgress(id) { var c = Object.assign({}, progress); delete c[id]; progress = c }
    function reload() {
        py.call("store.catalog", [], function (c) { featured = c.apps });
        if (search.text.length) doSearch();
    }
    function doSearch() {
        if (!search.text.trim().length) { results = []; return }
        searching = true;
        py.call("store.search", [search.text], function (r) { results = r; searching = false });
    }
    function act(app) {
        if (app.source === "openstore") { Qt.openUrlExternally("openstore://" + app.id); return }
        if (progress[app.id]) return;
        if (app.installed) py.call("store.launch", [app.id]);
        else py.call("store.install", [app.id]);
    }

    Python {
        id: py
        Component.onCompleted: {
            addImportPath(Qt.resolvedUrl("."));
            importModule("store", function () { py.call("store.relink", []); root.reload() });
        }
        onReceived: {
            var kind = data[0], id = data[1];
            if (kind === "progress") root.setProgress(id, data[2], data[3]);
            else { root.clearProgress(id); root.toast = (kind === "done" ? "Fatto: " : "Errore: ") + data[2]; root.reload() }
        }
        onError: root.toast = "Errore: " + traceback.split("\n").slice(-2).join(" ")
    }

    Page {
        anchors.fill: parent
        header: PageHeader {
            title: "App Store"
            StyleHints { backgroundColor: "#1f1226"; foregroundColor: "white"; dividerColor: root.accent }
        }

        Flickable {
            anchors { fill: parent; topMargin: parent.header.height }
            contentHeight: col.height + units.gu(4)
            clip: true
            Column {
                id: col
                x: units.gu(3); width: parent.width - units.gu(6)
                spacing: units.gu(2)
                Item { width: 1; height: units.gu(1) }

                TextField {
                    id: search
                    width: parent.width
                    height: units.gu(6)
                    placeholderText: "Cerca app in Flathub e OpenStore"
                    inputMethodHints: Qt.ImhNoPredictiveText
                    onAccepted: root.doSearch()
                    onTextChanged: if (!text.length) root.results = []
                    primaryItem: Icon { name: "find"; width: units.gu(2.5); height: width }
                }

                Label {
                    visible: root.searching
                    text: "Cerco…"; color: "#d8c8e0"
                }
                Label {
                    text: search.text.length && root.results.length ? "Risultati" : "Consigliate per il tablet"
                    textSize: Label.Large; color: "white"; font.weight: Font.DemiBold
                }

                GridLayout {
                    width: parent.width
                    columns: Math.max(1, Math.floor(width / units.gu(42)))
                    columnSpacing: units.gu(2); rowSpacing: units.gu(2)
                    Repeater {
                        model: search.text.length && root.results.length ? root.results : root.featured
                        delegate: Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: units.gu(12)
                            radius: units.gu(2)
                            color: "#241529"
                            border.color: modelData.installed ? root.accent : "transparent"
                            property var prog: root.progress[modelData.id]
                            RowLayout {
                                anchors { fill: parent; margins: units.gu(1.5) }
                                spacing: units.gu(1.5)
                                Rectangle {
                                    Layout.preferredWidth: units.gu(8); Layout.preferredHeight: units.gu(8)
                                    radius: units.gu(1.8); color: modelData.color || "#3a2443"
                                    Image {
                                        anchors { fill: parent; margins: units.gu(0.8) }
                                        source: modelData.icon || ""
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }
                                }
                                Column {
                                    Layout.fillWidth: true
                                    spacing: units.gu(0.4)
                                    Label { width: parent.width; text: modelData.name; color: "white"; elide: Text.ElideRight; font.weight: Font.DemiBold }
                                    Label { width: parent.width; text: modelData.summary; color: "#cdbbd6"; textSize: Label.Small; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap }
                                    Label {
                                        text: modelData.source === "openstore" ? "OpenStore" : modelData.source === "error" ? "" : ("Flathub" + (modelData.touch ? " · adatta al tocco" : ""))
                                        color: "#9a86a4"; textSize: Label.XSmall
                                    }
                                    ProgressBar {
                                        visible: !!prog; width: parent.width
                                        minimumValue: 0; maximumValue: 100; value: prog ? prog.p : 0
                                    }
                                }
                                Button {
                                    visible: modelData.source !== "error"
                                    Layout.preferredWidth: units.gu(13)
                                    text: prog ? prog.p + "%" : modelData.source === "openstore" ? "Apri" : modelData.installed ? "Apri" : "Installa"
                                    color: modelData.installed || modelData.source === "openstore" ? "#3a2443" : root.accent
                                    enabled: !prog
                                    onClicked: root.act(modelData)
                                }
                            }
                            MouseArea {
                                anchors.fill: parent; z: -1
                                onPressAndHold: if (modelData.installed && modelData.source === "flathub") { removeDialog.app = modelData; removeDialog.visible = true }
                            }
                        }
                    }
                }
                Label {
                    width: parent.width; wrapMode: Text.Wrap; color: "#9a86a4"; textSize: Label.Small
                    text: "Le app di Flathub si installano solo per te. Tieni premuta un'app installata per rimuoverla. Le app di OpenStore si installano dall'app OpenStore."
                }
            }
        }
    }

    Rectangle {
        id: removeDialog
        property var app: null
        visible: false
        anchors.fill: parent
        color: "#aa000000"
        MouseArea { anchors.fill: parent; onClicked: removeDialog.visible = false }
        Rectangle {
            anchors.centerIn: parent
            width: units.gu(50); height: units.gu(22); radius: units.gu(2); color: "#241529"
            Column {
                anchors { fill: parent; margins: units.gu(2.5) }
                spacing: units.gu(2)
                Label { text: removeDialog.app ? "Rimuovere " + removeDialog.app.name + "?" : ""; color: "white"; textSize: Label.Large }
                Label { width: parent.width; wrapMode: Text.Wrap; color: "#cdbbd6"; text: "L'app viene tolta dal tablet. I suoi dati restano nella cartella Home." }
                Row {
                    spacing: units.gu(2); anchors.right: parent.right
                    Button { text: "Annulla"; onClicked: removeDialog.visible = false }
                    Button { text: "Rimuovi"; color: "#c0392b"; onClicked: { py.call("store.remove", [removeDialog.app.id]); removeDialog.visible = false } }
                }
            }
        }
    }

    Rectangle {
        visible: root.toast.length > 0
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: units.gu(12) }
        width: Math.min(parent.width - units.gu(6), toastLabel.implicitWidth + units.gu(4)); height: units.gu(5)
        radius: height / 2; color: "#33203b"
        Label { id: toastLabel; anchors.centerIn: parent; text: root.toast; color: "white"; elide: Text.ElideRight; width: Math.min(implicitWidth, parent.width - units.gu(3)) }
        Timer { running: parent.visible; interval: 4000; onTriggered: root.toast = "" }
    }
}
