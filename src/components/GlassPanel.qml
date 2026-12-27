import QtQuick
import "../../resources/themes"

Rectangle {
    id: root

    property color borderAccent: "#FFFFFF"
    property real surfaceOpacity: 0.86
    property real borderOpacity: 0.11
    property real borderWidth: 1
    property int cornerRadius: Theme.radiusMd
    property bool showSpecular: true

    radius: cornerRadius
    clip: true
    color: Qt.rgba(Theme.bgSurface.r, Theme.bgSurface.g, Theme.bgSurface.b, surfaceOpacity)
    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: Qt.rgba(0.085, 0.105, 0.185, Math.min(0.95, root.surfaceOpacity + 0.02))
        }
        GradientStop {
            position: 1.0
            color: Qt.rgba(0.048, 0.060, 0.118, Math.min(0.97, root.surfaceOpacity + 0.05))
        }
    }
    border.width: borderWidth
    border.color: Qt.rgba(borderAccent.r, borderAccent.g, borderAccent.b, borderOpacity)

    // Discreet top specular hairline (macOS Tahoe frosted glass depth)
    Rectangle {
        visible: root.showSpecular
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            leftMargin: Math.max(10, Math.round(root.cornerRadius * 0.75))
            rightMargin: Math.max(10, Math.round(root.cornerRadius * 0.75))
        }
        height: 1
        color: "#22FFFFFF"
        z: 99
    }
}
