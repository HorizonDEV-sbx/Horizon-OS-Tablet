/*
 * Horizon OS Tablet — menu Start: tutte le app con la ricerca, sopra lo sfondo sfocato.
 * Tocca per aprire, tieni premuto per fissare l'app nella barra (o toglierla).
 * GPL-3.0, come Lomiri.
 */
import QtQuick 2.15
import Lomiri.Components 1.3
import Lomiri.Launcher 0.1
import Utils 0.1   // AppDrawerProxyModel

Rectangle {
    id: root
    signal launch(string appId)
    signal close()
    property bool shown: false
    readonly property color accent: "#cc4df0"
    color: "#E60d0612"
    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: 140 } }
    onShownChanged: {
        if (shown) { search.text = ""; grid.positionViewAtBeginning() }
        else search.focus = false
    }

    AppDrawerModel { id: allApps }
    AppDrawerProxyModel {
        id: sorted
        source: allApps
        filterString: search.displayText
        sortBy: AppDrawerProxyModel.SortByAToZ
    }
    Connections { target: i18n; function onLanguageChanged() { allApps.refresh() } }

    // tocco sullo sfondo = chiudi
    MouseArea { anchors.fill: parent; onClicked: root.close() }

    Column {
        id: head
        anchors { top: parent.top; topMargin: units.gu(7); horizontalCenter: parent.horizontalCenter }
        width: Math.min(parent.width - units.gu(8), units.gu(90))
        spacing: units.gu(2)
        Label {
            text: "Tutte le app"
            color: "#f3e6f7"
            textSize: Label.XLarge
            font.weight: Font.Bold
        }
        TextField {
            id: search
            objectName: "horizonStartSearch"
            width: parent.width
            placeholderText: "Cerca un'app"
            inputMethodHints: Qt.ImhNoPredictiveText
            primaryItem: Icon { height: units.gu(2); width: height; name: "find"; color: "#f3e6f7" }
            onAccepted: if (grid.count > 0) root.launch(sorted.get(0).appId)
        }
    }

    GridView {
        id: grid
        objectName: "horizonStartGrid"
        anchors { top: head.bottom; topMargin: units.gu(3); bottom: parent.bottom; bottomMargin: units.gu(12)
                  horizontalCenter: parent.horizontalCenter }
        width: head.width
        clip: true
        cellWidth: width / Math.max(3, Math.floor(width / units.gu(14)))
        cellHeight: units.gu(15)
        model: sorted
        delegate: Item {
            width: grid.cellWidth; height: grid.cellHeight
            Column {
                anchors.centerIn: parent
                spacing: units.gu(1)
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: units.gu(8); height: width; radius: width / 2
                    color: "#26f3e6f7"
                    Image {
                        anchors.centerIn: parent
                        width: parent.width * 0.7; height: width
                        sourceSize.width: width; sourceSize.height: height
                        source: model.icon
                        asynchronous: true
                    }
                    scale: tap.pressed ? 0.92 : 1
                }
                Label {
                    width: grid.cellWidth - units.gu(1)
                    horizontalAlignment: Text.AlignHCenter
                    text: model.name
                    color: "#f3e6f7"
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                }
            }
            MouseArea {
                id: tap
                anchors.fill: parent
                onClicked: root.launch(model.appId)
                onPressAndHold: {
                    if (typeof LauncherModel.pin === "function") LauncherModel.pin(model.appId, -1)
                }
            }
        }
    }
}
