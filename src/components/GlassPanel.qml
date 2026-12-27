import QtQuick
import "../../resources/themes"

Rectangle {
    id: root

    // Borde fino azul neón por defecto (rol secundario del trío);
    // las tarjetas van OPACAS (glassCardOpacity 0.98): el fondo
    // del módulo no se ve a través de ellas.
    property color borderAccent: Theme.accentBlue
    property real surfaceOpacity: Theme.glassCardOpacity
    property real borderOpacity: 0.38
    property real borderWidth: 1
    property int cornerRadius: Theme.radiusMd
    property bool showSpecular: true

    radius: cornerRadius
    clip: true
    color: Qt.rgba(Theme.bgSurface.r, Theme.bgSurface.g, Theme.bgSurface.b, surfaceOpacity)
    gradient: Gradient {
        GradientStop {
            position: 0.0
            color: Qt.rgba(0.086, 0.110, 0.188, Math.min(1.0, root.surfaceOpacity + 0.02))
        }
        GradientStop {
            position: 1.0
            color: Qt.rgba(0.059, 0.078, 0.141, Math.min(1.0, root.surfaceOpacity + 0.05))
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
        color: "#3300E5FF"
        z: 99
    }
}
