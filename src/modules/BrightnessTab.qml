import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../resources/themes"
import "../components"
import "../services"

Item {
    id: root

    // Selección visual de la pestaña; el estado/acciones de sistema viven en disp.
    property string displayTarget: "edp" // "edp" | "hdmi" | "sync"
    property string activePreset: "custom"
    property double lastInputMs: 0
    readonly property string internalLabel: disp.internalOutputName.length > 0 ? disp.internalOutputName : "Panel integrado"
    readonly property int shownBrightness: root.displayTarget === "hdmi" ? disp.extBrightness : disp.brightness
    readonly property int blueFilterPct: disp.nightOn ? Math.max(0, Math.round(((6500 - disp.kelvin) / 3800.0) * 78)) : 0

    function markInput() {
        root.lastInputMs = Date.now()
    }

    DisplayService {
        id: disp
        active: root.visible
        displayTarget: root.displayTarget
        lastInputMs: root.lastInputMs
        onInputMarked: root.markInput()
        onPresetRequested: (name) => { root.activePreset = name }
    }

    // Repintado del arco: antes onBrightnessChanged/onExtBrightnessChanged en
    // la raíz y requestPaint() dentro de applyHardwareBrightness; el cambio de
    // valor en el servicio dispara el mismo repintado desde aquí.
    Connections {
        target: disp
        function onBrightnessChanged() { brightArc.requestPaint() }
        function onExtBrightnessChanged() { brightArc.requestPaint() }
    }

    onDisplayTargetChanged: brightArc.requestPaint()

    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: "transparent"
        border.width: 0

        // Fondo sutil integrado detrás del vidrio obsidiana
        Image {
            anchors.fill: parent
            source: Theme.bgBrightness
            fillMode: Image.PreserveAspectCrop
            opacity: Theme.moduleBgOpacity
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#73090B14" }
                GradientStop { position: 0.6; color: "#80090B14" }
                GradientStop { position: 1.0; color: "#99090B14" }
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            // 1. Top Bar: Monitor Selector (left) + Quick Presets (right)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 38
                Layout.maximumHeight: 38
                implicitHeight: 38
                spacing: 10

                // Left: Monitor Target Strip
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                    implicitHeight: 38
                    radius: 13
                    color: "#8C0F1424"
                    border.width: 1
                    border.color: "#402E9BFF"

                    RowLayout {
                        id: monitorRow
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 4
                        Repeater {
                            model: [
                                { id: "edp", label: "Panel integrado", icon: "video-display" },
                                { id: "hdmi", label: "Monitor externo", icon: "video-display" },
                                { id: "sync", label: "Sincronizar", icon: "emblem-symbolic-link" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.displayTarget === modelData.id
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 9
                                color: active ? "#30BF6BFF" : "transparent"
                                border.width: 1
                                border.color: active ? "#77BF6BFF" : "transparent"

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    IconImage {
                                        source: Quickshell.iconPath(modelData.icon)
                                        implicitSize: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    Text {
                                        id: mLbl
                                        text: modelData.label
                                        color: active ? "#F4F7FB" : "#C3CCDC"
                                        font.pixelSize: 11
                                        font.bold: active
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.displayTarget = modelData.id
                                }
                            }
                        }
                    }
                }

                // Right: Quick Presets Strip
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                    implicitHeight: 38
                    radius: 13
                    color: "#8C0F1424"
                    border.width: 1
                    border.color: "#402E9BFF"

                    RowLayout {
                        id: presetRow
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 4
                        Repeater {
                            model: [
                                { id: "study", label: "Estudio" },
                                { id: "reading", label: "Lectura" },
                                { id: "cinema", label: "Cine" },
                                { id: "night", label: "Noche" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.activePreset === modelData.id
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 9
                                color: active ? "#34BF6BFF" : "transparent"
                                border.width: 1
                                border.color: active ? "#66C3CCDC" : "transparent"

                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: active ? "#BF6BFF" : "#8B96AC"
                                    }
                                    Text {
                                        id: pLbl
                                        text: modelData.label
                                        color: active ? "#F4F7FB" : "#C3CCDC"
                                        font.pixelSize: 11
                                        font.bold: true
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: disp.applyPreset(modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // 2. Main Middle Content Grid
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // Left Column: Arc Brightness Card + Compact Atenuación/Contraste Card
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    spacing: 9

                    // Brightness Arc Card
                    GlassPanel {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        cornerRadius: 18
                        surfaceOpacity: Theme.glassCardOpacity
                        borderAccent: Theme.accentBlue
                        borderOpacity: 0.38

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: (event) => {
                                var step = event.angleDelta.y > 0 ? 5 : -5
                                root.activePreset = "custom"
                                disp.applyHardwareBrightness(root.shownBrightness + step)
                            }
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 13
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 10

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 4

                                    RowLayout {
                                        spacing: 6
                                        IconImage { source: Quickshell.iconPath("brightness-high"); implicitSize: 18 }
                                        Text { text: "Brillo de pantalla"; color: "#FFFFFF"; font.pixelSize: 16; font.bold: true }
                                    }
                                    Text {
                                        text: root.displayTarget === "hdmi"
                                            ? ("Monitor externo " + disp.extOutputName + (disp.extConnected ? " · Conectado" : " · Sin monitor conectado"))
                                            : (root.displayTarget === "sync"
                                                ? ("Sincronizando " + root.internalLabel + " y " + disp.extOutputName)
                                                : ("Panel integrado" + (disp.internalOutputName.length > 0 ? " " + disp.internalOutputName : "")))
                                        color: (root.displayTarget === "hdmi" && !disp.extConnected) ? "#FFCE3A" : "#C3CCDC"
                                        font.pixelSize: 11
                                    }
                                    Text {
                                        text: "Consumo panel: ~" + (1.1 + (root.shownBrightness / 100) * 4.2).toFixed(1) + " W"
                                        color: Theme.accentElectric
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                }

                                // Interactive Thick Violet Arc Gauge
                                Item {
                                    id: ringArea
                                    Layout.preferredWidth: 130
                                    Layout.preferredHeight: 130
                                    implicitWidth: 130
                                    implicitHeight: 130

                                    function updateFromPoint(mx, my) {
                                        var dx = mx - width / 2
                                        var dy = my - height / 2
                                        var ang = Math.atan2(dy, dx) + Math.PI / 2
                                        if (ang < 0) ang += Math.PI * 2
                                        var pct = Math.max(2, Math.min(100, Math.round((ang / (Math.PI * 2)) * 100)))
                                        root.activePreset = "custom"
                                        disp.applyHardwareBrightness(pct)
                                    }

                                    Canvas {
                                        id: brightArc
                                        anchors.fill: parent
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var cx = width / 2
                                            var cy = height / 2
                                            var r = 51
                                            ctx.lineWidth = 11
                                            ctx.lineCap = "round"

                                            ctx.beginPath()
                                            ctx.arc(cx, cy, r, 0, Math.PI * 2)
                                            ctx.strokeStyle = "rgba(255, 255, 255, 0.08)"
                                            ctx.stroke()

                                            var endAng = -Math.PI / 2 + Math.PI * 2 * (root.shownBrightness / 100.0)
                                            var grad = ctx.createLinearGradient(0, 0, width, height)
                                            grad.addColorStop(0, "#BF6BFF")
                                            grad.addColorStop(1, "#00E5FF")
                                            ctx.beginPath()
                                            ctx.arc(cx, cy, r, -Math.PI / 2, endAng)
                                            ctx.strokeStyle = grad
                                            ctx.stroke()

                                            var kx = cx + r * Math.cos(endAng)
                                            var ky = cy + r * Math.sin(endAng)
                                            ctx.beginPath()
                                            ctx.arc(kx, ky, 7.5, 0, Math.PI * 2)
                                            ctx.fillStyle = "#FFFFFF"
                                            ctx.fill()
                                            ctx.lineWidth = 2.5
                                            ctx.strokeStyle = "#00E5FF"
                                            ctx.stroke()
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: root.shownBrightness + "%"
                                        color: "#00E5FF"
                                        font.pixelSize: 23
                                        font.bold: true
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onPressed: (m) => ringArea.updateFromPoint(m.x, m.y)
                                        onPositionChanged: (m) => { if (pressed) ringArea.updateFromPoint(m.x, m.y) }
                                    }
                                }
                            }

                            // 5 Quick Step Buttons
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 28; implicitHeight: 28; radius: 8
                                    color: "#660F1424"; border.width: 1; border.color: "#402E9BFF"
                                    Text { anchors.centerIn: parent; text: "-10%"; color: "#2E9BFF"; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.activePreset = "custom"; disp.applyHardwareBrightness(root.shownBrightness - 10) } }
                                }
                                Repeater {
                                    model: [25, 50, 75]
                                    delegate: Rectangle {
                                        required property int modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 28; implicitHeight: 28; radius: 8
                                        color: root.shownBrightness === modelData ? "#30BF6BFF" : "#550F1424"
                                        border.width: 1; border.color: root.shownBrightness === modelData ? "#88BF6BFF" : "#382E9BFF"
                                        Text { anchors.centerIn: parent; text: modelData + "%"; color: root.shownBrightness === modelData ? "#FFFFFF" : "#C3CCDC"; font.pixelSize: 11; font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.activePreset = "custom"; disp.applyHardwareBrightness(modelData) } }
                                    }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 28; implicitHeight: 28; radius: 8
                                    color: "#660F1424"; border.width: 1; border.color: "#402E9BFF"
                                    Text { anchors.centerIn: parent; text: "+10%"; color: "#2E9BFF"; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.activePreset = "custom"; disp.applyHardwareBrightness(root.shownBrightness + 10) } }
                                }
                            }
                        }
                    }

                    // Bottom-Left Compact Card: Atenuación & Contraste
                    GlassPanel {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 56
                        implicitHeight: 56
                        cornerRadius: 16
                        surfaceOpacity: Theme.glassCardOpacity
                        borderAccent: Theme.accentBlue
                        borderOpacity: 0.38

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 13
                            anchors.rightMargin: 13
                            spacing: 14

                            // Atenuación
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Atenuación"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                    Item { Layout.fillWidth: true }
                                    Text { text: disp.extraDim + "%"; color: Theme.accentElectric; font.pixelSize: 11; font.bold: true }
                                }
                                Item {
                                    Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width; height: 5; radius: 3; color: "#161C30"
                                        Rectangle {
                                            width: Math.max(4, parent.width * (disp.extraDim / 50.0))
                                            height: parent.height; radius: 3; color: "#00E5FF"
                                        }
                                    }
                                    Rectangle {
                                        width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                        x: Math.max(0, Math.min(parent.width - 12, parent.width * (disp.extraDim / 50.0) - 6))
                                        color: "#FFFFFF"; border.width: 2; border.color: "#00E5FF"
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onPressed: (m) => {
                                            disp.extraDim = Math.max(0, Math.min(50, Math.round((m.x / width) * 50)))
                                            disp.applyHardwareBrightness(disp.brightness)
                                        }
                                        onPositionChanged: (m) => {
                                            if (pressed) {
                                                disp.extraDim = Math.max(0, Math.min(50, Math.round((m.x / width) * 50)))
                                                disp.applyHardwareBrightness(disp.brightness)
                                            }
                                        }
                                    }
                                }
                            }

                            // Contraste
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text { text: "Contraste"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                    Item { Layout.fillWidth: true }
                                    Text { text: disp.contrastPct + "%"; color: Theme.accentElectric; font.pixelSize: 11; font.bold: true }
                                }
                                Item {
                                    Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width; height: 5; radius: 3; color: "#161C30"
                                        Rectangle {
                                            width: Math.max(4, parent.width * ((disp.contrastPct - 85) / 30.0))
                                            height: parent.height; radius: 3; color: Theme.accentElectric
                                        }
                                    }
                                    Rectangle {
                                        width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                        x: Math.max(0, Math.min(parent.width - 12, parent.width * ((disp.contrastPct - 85) / 30.0) - 6))
                                        color: "#FFFFFF"; border.width: 2; border.color: Theme.accentElectric
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onPressed: (m) => disp.applyContrast(85 + (m.x / width) * 30)
                                        onPositionChanged: (m) => { if (pressed) disp.applyContrast(85 + (m.x / width) * 30) }
                                    }
                                }
                            }
                        }
                    }
                }

                // Right Column: 3 Stacked Cards matching Web Preview (Rest Mode + Night Light + Kelvin)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1
                    spacing: 9

                    // Card 1: Modo descanso
                    GlassPanel {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 60
                        implicitHeight: 60
                        cornerRadius: 16
                        surfaceOpacity: Theme.glassCardOpacity
                        borderAccent: Theme.accentBlue
                        borderOpacity: 0.38

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 10
                            IconImage { source: Quickshell.iconPath("preferences-desktop-display-color"); implicitSize: 20 }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text { text: "Modo descanso"; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Baja a 20%, activa tono cálido y atenuación extra"; color: "#C3CCDC"; font.pixelSize: 10 }
                            }
                            Rectangle {
                                width: 44; height: 23; radius: 12
                                color: disp.restMode ? "#BF6BFF" : "#161C30"
                                border.width: 1; border.color: disp.restMode ? "#BF6BFF" : "#26FFFFFF"
                                Rectangle {
                                    width: 17; height: 17; radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: disp.restMode ? 23 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: disp.toggleRestMode() }
                            }
                        }
                    }

                    // Card 2: Luz nocturna + Horario automático
                    GlassPanel {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 92
                        implicitHeight: 92
                        cornerRadius: 16
                        surfaceOpacity: Theme.glassCardOpacity
                        borderAccent: Theme.accentBlue
                        borderOpacity: 0.38

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                IconImage { source: Quickshell.iconPath("weather-clear-night"); implicitSize: 20 }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text { text: "Luz nocturna"; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                                    Text {
                                        Layout.fillWidth: true; elide: Text.ElideRight
                                        text: disp.nightOn ? ("Filtro de luz azul al " + root.blueFilterPct + "%") : "Reduce la fatiga visual de noche"
                                        color: disp.nightOn ? "#BF6BFF" : "#C3CCDC"
                                        font.pixelSize: 10
                                    }
                                }
                                Rectangle {
                                    width: 44; height: 23; radius: 12
                                    color: disp.nightOn ? "#BF6BFF" : "#161C30"
                                    border.width: 1; border.color: disp.nightOn ? "#FFFFFF" : "#26FFFFFF"
                                    Rectangle {
                                        width: 17; height: 17; radius: 9
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: disp.nightOn ? 23 : 3
                                        color: "#FFFFFF"
                                        Behavior on x { NumberAnimation { duration: 140 } }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: disp.applyNightLight(!disp.nightOn, disp.kelvin) }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.10) }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                IconImage { source: Quickshell.iconPath("preferences-system-time"); implicitSize: 13 }
                                Text { text: "Horario automático (19:00 – 06:30)"; color: "#C3CCDC"; font.pixelSize: 10 }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 78; height: 21; radius: 6
                                    color: disp.nightSchedule ? "#28BF6BFF" : "#440F1424"
                                    border.width: 1
                                    border.color: disp.nightSchedule ? "#77BF6BFF" : "#402E9BFF"
                                    Text {
                                        anchors.centerIn: parent
                                        text: disp.nightSchedule ? "Programado" : "Manual"
                                        color: disp.nightSchedule ? "#BF6BFF" : "#8B96AC"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: disp.applyNightLight(disp.nightOn, disp.kelvin, !disp.nightSchedule)
                                    }
                                }
                            }
                        }
                    }

                    // Card 3: Temperatura de color continuous spectrum
                    GlassPanel {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        cornerRadius: 16
                        surfaceOpacity: Theme.glassCardOpacity
                        borderAccent: Theme.accentBlue
                        borderOpacity: 0.38

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                IconImage { source: Quickshell.iconPath("preferences-desktop-theme"); implicitSize: 15 }
                                Text { text: "Temperatura de color"; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                                Item { Layout.fillWidth: true }
                                Text { text: disp.kelvin + "K"; color: Theme.accentElectric; font.pixelSize: 13; font.bold: true }
                            }

                            Item { Layout.fillHeight: true }

                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 20
                                implicitHeight: 20
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 9; radius: 5
                                    border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.20)
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: "#FF9436" }
                                        GradientStop { position: 0.42; color: "#FFD59E" }
                                        GradientStop { position: 0.72; color: "#F4F7FB" }
                                        GradientStop { position: 1.0; color: "#BF6BFF" }
                                    }
                                }
                                Rectangle {
                                    width: 17; height: 17; radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - 17, parent.width * ((disp.kelvin - 2700) / 3800.0) - 8))
                                    color: "#FFFFFF"
                                    border.width: 2; border.color: Theme.bgDeep
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => {
                                        var k = Math.round(2700 + Math.max(0, Math.min(1, m.x / width)) * 3800)
                                        disp.applyNightLight(true, k)
                                    }
                                    onPositionChanged: (m) => {
                                        if (pressed) {
                                            var k = Math.round(2700 + Math.max(0, Math.min(1, m.x / width)) * 3800)
                                            disp.applyNightLight(true, k)
                                        }
                                    }
                                }
                            }

                            Item { Layout.fillHeight: true }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: "2700K Cálida"; color: "#C3CCDC"; font.pixelSize: 10 }
                                Item { Layout.fillWidth: true }
                                Text { text: "4500K Neutra"; color: "#C3CCDC"; font.pixelSize: 10 }
                                Item { Layout.fillWidth: true }
                                Text { text: "6500K Fría"; color: "#C3CCDC"; font.pixelSize: 10 }
                            }
                        }
                    }
                }
            }

            // 3. Bottom Summary & Reset Bar (48px)
            GlassPanel {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: 48
                Layout.preferredHeight: 48
                Layout.maximumHeight: 48
                cornerRadius: 16
                surfaceOpacity: Theme.glassCardOpacity
                borderAccent: Theme.accentBlue
                borderOpacity: 0.38

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 12
                    spacing: 10

                    IconImage { source: Quickshell.iconPath("video-display"); implicitSize: 18 }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.internalLabel + " (" + disp.brightness + "%) · " + (disp.extConnected ? disp.extOutputName : "Monitor externo") + " (" + disp.extBrightness + "%)" + (disp.extConnected ? " · Conectado" : "")
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (disp.displayResolution.length > 0 ? disp.displayResolution.replace("x", "×") : "Panel integrado") + (disp.refreshHzLabel.length > 0 ? " · " + disp.refreshHzLabel : "") + " · " + (disp.nightOn ? (disp.kelvin + "K activo") : "Tono estándar")
                            color: "#C3CCDC"
                            font.pixelSize: 10
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 112; Layout.preferredHeight: 30; implicitWidth: 112; implicitHeight: 30; radius: 9
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        color: "#770F1424"
                        border.width: 1; border.color: "#28FFFFFF"
                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Text { text: "↺"; color: "#2E9BFF"; font.pixelSize: 12; font.bold: true }
                            Text { text: "Restablecer"; color: "#F4F7FB"; font.pixelSize: 11; font.bold: true }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: disp.resetDisplay() }
                    }
                }
            }
        }
    }
}
