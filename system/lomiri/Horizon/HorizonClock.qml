/*
 * Horizon OS Tablet — orologio in alto, al centro della barra superiore di Lomiri.
 * GPL-3.0, come Lomiri.
 */
import QtQuick 2.15
import Lomiri.Components 1.3

Label {
    id: clock
    property date now: new Date()
    text: Qt.formatTime(now, "HH:mm")
    color: "#f3e6f7"
    font.weight: Font.DemiBold
    textSize: Label.Medium
    Timer {
        interval: 1000; running: clock.visible; repeat: true; triggeredOnStart: true
        onTriggered: clock.now = new Date()
    }
}
