import QtQuick
import Quickshell
import Quickshell.Wayland
import "../widgets"

PanelWindow {
    id: root

    property bool panelVisible: false

    anchors { top: true; right: true }
    margins { top: 58; right: 24 }
    implicitWidth: 320
    implicitHeight: 320
    color: "transparent"
    visible: panelVisible
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    function toggle() {
        panelVisible = !panelVisible
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: 8
        radius: 24
        color: "#73090B14"
        border.width: 1
        border.color: "#662E9BFF"

        Column {
            anchors.fill: parent
            anchors.margins: 20
            spacing: 10

            Text {
                text: "CALENDARIO"
                color: "#F4F7FB"
                font.pixelSize: 14
                font.bold: true
                font.letterSpacing: 2
            }

            Rectangle { width: parent.width; height: 1; color: "#332E9BFF" }

            CalendarWidget {
                width: parent.width
                height: 240
            }
        }
    }
}
