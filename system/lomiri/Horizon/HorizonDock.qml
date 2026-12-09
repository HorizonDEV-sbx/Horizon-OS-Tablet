/*
 * Horizon OS Tablet — barra a pillola sospesa (al posto della Home di Lomiri).
 * Start apre tutte le app; nei cerchi le app fissate e quelle aperte (puntino viola);
 * tieni premuto un cerchio per fissare o togliere l'app. Dati: LauncherModel di Lomiri
 * (le stesse app fissate del launcher laterale, che resta disponibile con lo scorrimento dal bordo).
 * GPL-3.0, come Lomiri.
 */
import QtQuick 2.15
import Lomiri.Components 1.3
import Lomiri.Launcher 0.1

Item {
    id: dock
    signal launch(string appId)
    signal startClicked()
    property bool startOpen: false
    readonly property color accent: "#cc4df0"
    readonly property real cell: units.gu(6.5)

    width: pill.width
    height: cell + units.gu(2.4)

    Rectangle {
        id: pill
        anchors.centerIn: parent
        height: parent.height
        width: row.width + units.gu(2.4)
        radius: height / 2
        color: "#E6140A1A"
        border.color: Qt.rgba(0.8, 0.3, 0.94, 0.55)
        border.width: units.dp(1.5)

        Row {
            id: row
            anchors.centerIn: parent
            spacing: units.gu(1.2)

            // --- Start ---
            Rectangle {
                id: start
                objectName: "horizonStartButton"
                width: startLabel.width + dock.cell + units.gu(1)
                height: dock.cell
                radius: height / 2
                color: dock.startOpen ? Qt.lighter(dock.accent, 1.15) : Qt.rgba(0.8, 0.3, 0.94, 0.78)
                Rectangle {
                    id: startDot
                    x: units.gu(0.6); anchors.verticalCenter: parent.verticalCenter
                    width: dock.cell - units.gu(1.2); height: width; radius: width / 2
                    color: "#0d0612"
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.52; height: width; radius: width / 2
                        color: "transparent"; border.color: "#f3e6f7"; border.width: units.dp(3)
                    }
                }
                Label {
                    id: startLabel
                    anchors { left: startDot.right; leftMargin: units.gu(1); verticalCenter: parent.verticalCenter }
                    text: "Start"
                    color: "#f3e6f7"
                    font.weight: Font.Bold
                    textSize: Label.Large
                }
                MouseArea { anchors.fill: parent; onClicked: dock.startClicked() }
            }

            Rectangle { width: units.dp(1); height: dock.cell * 0.6; anchors.verticalCenter: parent.verticalCenter; color: "#33f3e6f7" }

            // --- app fissate e aperte ---
            ListView {
                id: apps
                objectName: "horizonDockApps"
                orientation: ListView.Horizontal
                interactive: contentWidth > width
                spacing: units.gu(1.2)
                height: dock.cell + units.gu(1.4)
                width: Math.min(contentWidth, dock.parent ? dock.parent.width * 0.7 : units.gu(80))
                anchors.verticalCenter: parent.verticalCenter
                model: LauncherModel
                delegate: Item {
                    width: dock.cell
                    height: apps.height
                    Rectangle {
                        id: circle
                        width: dock.cell; height: width; radius: width / 2
                        color: model.focused ? "#40cc4df0" : "#26f3e6f7"
                        border.color: model.focused ? dock.accent : "transparent"
                        border.width: units.dp(2)
                        Image {
                            anchors.centerIn: parent
                            width: parent.width * 0.68; height: width
                            sourceSize.width: width; sourceSize.height: height
                            source: model.icon
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        scale: press.pressed ? 0.92 : 1
                        Behavior on scale { NumberAnimation { duration: 90 } }
                    }
                    // puntino viola delle app aperte
                    Rectangle {
                        visible: model.running
                        anchors { horizontalCenter: parent.horizontalCenter; top: circle.bottom; topMargin: units.gu(0.4) }
                        width: units.gu(0.8); height: width; radius: width / 2
                        color: dock.accent
                    }
                    MouseArea {
                        id: press
                        anchors.fill: circle
                        onClicked: dock.launch(model.appId)
                        onPressAndHold: {
                            if (model.pinned) LauncherModel.requestRemove(model.appId)
                            else if (typeof LauncherModel.pin === "function") LauncherModel.pin(model.appId, -1)
                        }
                    }
                }
            }
        }
    }
}
