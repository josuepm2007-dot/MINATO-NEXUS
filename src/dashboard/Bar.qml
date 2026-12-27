import Quickshell
import QtQuick
import "../services"
import "../../resources/themes"

PanelWindow {
    id: bar

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 60
    color: "transparent"

    // Auto-ocultar barra superior (toggle en Ajustes, como el Dock):
    // se desliza hacia arriba y reaparece al tocar el borde superior.
    property bool barVisible: true
    property bool barHovered: false

    mask: Region {
        item: (bar.barVisible || !svc.barAutoHide) ? background : topTrigger
    }

    Connections {
        target: svc
        function onBarAutoHideChanged() {
            if (!svc.barAutoHide) {
                hideBarTimer.stop()
                bar.barVisible = true
            } else if (!bar.barHovered && !mainDashboard.panelVisible) {
                hideBarTimer.restart()
            }
        }
    }

    Timer {
        id: hideBarTimer
        interval: 320
        repeat: false
        onTriggered: {
            if (svc.barAutoHide && !bar.barHovered && !mainDashboard.panelVisible)
                bar.barVisible = false
        }
    }

    // Zona sensible del borde superior para revelar la barra oculta.
    Item {
        id: topTrigger
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 6
        HoverHandler {
            onHoveredChanged: {
                if (hovered) {
                    bar.barVisible = true
                    hideBarTimer.stop()
                }
            }
        }
    }

    function pad2(n) {
        return n < 10 ? "0" + n : "" + n
    }

    function formatSpanishClock(d) {
        const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"]
        const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"]
        return days[d.getDay()] + ", " + d.getDate() + " " + months[d.getMonth()] + " · " + pad2(d.getHours()) + ":" + pad2(d.getMinutes())
    }

    function formatSpanishTimeOnly(d) {
        return pad2(d.getHours()) + ":" + pad2(d.getMinutes())
    }

    property string clockText: formatSpanishClock(new Date())
    property string clockTimeOnly: formatSpanishTimeOnly(new Date())
    // Telemetría y escritorios virtuales en BarService; reloj y formato
    // quedan aquí. active: true fijo: la barra siempre está visible y el
    // sondeo original no dependía de visibilidad.
    BarService {
        id: svc
        active: true
    }

    property double lastHoverOpenMs: 0

    readonly property bool hasBattery: {
        let level = Number(svc.battery)
        return svc.battery !== "--" && svc.battery !== "N/D" && svc.battery !== "" && !isNaN(level) && level >= 0
    }

    readonly property bool wifiConnected: svc.wifi !== "" && svc.wifi !== "Desconectado" && svc.wifi !== "N/D" && svc.wifi !== "Conectando"
    readonly property bool wifiConnecting: svc.wifi === "Conectando"

    readonly property string volumeLabel: {
        let level = Number(svc.volume)
        if (svc.volume === "--" || svc.volume === "N/D" || svc.volume === "" || isNaN(level))
            return "N/D"
        return Math.max(0, Math.min(150, Math.round(level))) + "%"
    }

    readonly property string batteryLabel: {
        if (!bar.hasBattery)
            return ""
        return Math.max(0, Math.min(100, Math.round(Number(svc.battery)))) + "%"
    }

    // Breakpoints responsivos calculados contra el ancho disponible real
    readonly property int outerMargin: bar.width > 0 && bar.width < 1050 ? 10 : 16
    readonly property int innerPadding: bar.width > 0 && bar.width < 1100 ? 10 : 14
    readonly property bool ultraCompact: bar.width > 0 && bar.width < 980
    readonly property bool tightWidth: bar.width > 0 && bar.width < 1180
    readonly property int centerWidth: bar.ultraCompact ? 86 : 100
    readonly property real sideBudget: Math.max(120, (background.width - bar.centerWidth) / 2 - bar.innerPadding - 12)
    readonly property bool showWifiSsid: bar.sideBudget >= 380
    readonly property bool showFullDate: bar.sideBudget >= 295
    readonly property int maxSsidWidth: bar.sideBudget >= 460 ? 136 : (bar.sideBudget >= 410 ? 96 : 64)
    readonly property int rightSpacing: bar.ultraCompact ? 6 : (bar.tightWidth ? 8 : 10)


    Timer {
        interval: 1000
        running: true
        repeat: true

        onTriggered: {
            let now = new Date()
            bar.clockText = bar.formatSpanishClock(now)
            bar.clockTimeOnly = bar.formatSpanishTimeOnly(now)
        }
    }

    Rectangle {
        id: background

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: (bar.barVisible || !svc.barAutoHide) ? 8 : -52
            leftMargin: bar.outerMargin
            rightMargin: bar.outerMargin
        }

        height: 42
        radius: 14
        color: "#F7090B14" // opaca: glassBarOpacity 0.97
        Behavior on anchors.topMargin {
            NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
        }

        HoverHandler {
            onHoveredChanged: {
                bar.barHovered = hovered
                if (hovered) {
                    bar.barVisible = true
                    hideBarTimer.stop()
                } else if (svc.barAutoHide && !mainDashboard.panelVisible) {
                    hideBarTimer.restart()
                }
            }
        }
        border.width: 1
        border.color: "#802E9BFF"

        // Reflejo especular superior discreto (Tahoe + Gemini Live Studio)
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: 16
                rightMargin: 16
            }
            height: 1
            color: "#30FFFFFF"
        }

        // Resplandor ambiental sutil violeta en el borde superior
        Rectangle {
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 1
            }
            width: Math.min(340, parent.width * 0.42)
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.35; color: "#55BF6BFF" }
                GradientStop { position: 0.65; color: "#5500E5FF" }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // ZONA IZQUIERDA: Cápsula compacta de escritorios virtuales
        Rectangle {
            id: leftSection
            anchors {
                left: parent.left
                leftMargin: bar.innerPadding
                verticalCenter: parent.verticalCenter
            }
            width: svc.desktopIds.length > 0 ? Math.min(workspaceRow.implicitWidth + 8, bar.sideBudget) : 34
            height: 30
            radius: Theme.radiusSm
            color: "#440F1424"
            border.width: 1
            border.color: "#382E9BFF"
            clip: true

            Text {
                anchors.centerIn: parent
                visible: svc.desktopIds.length === 0
                text: "···"
                color: "#8B96AC"
                font.pixelSize: Theme.fontCaption
                font.weight: Font.Medium
            }

            Row {
                id: workspaceRow
                visible: svc.desktopIds.length > 0
                anchors.centerIn: parent
                spacing: bar.ultraCompact ? 2 : 4

                Repeater {
                    model: svc.desktopIds.length

                    delegate: Rectangle {
                        id: wsTile
                        required property int index
                        readonly property bool isActive: svc.currentDesktopNumber === index + 1

                        width: bar.ultraCompact ? 22 : 24
                        height: 22
                        radius: 7

                        color: isActive
                            ? "#48161C30"
                            : (workspaceMouse.containsMouse ? "#28FFFFFF" : "transparent")

                        border.width: 1
                        border.color: isActive
                            ? "#78BF6BFF"
                            : (workspaceMouse.containsMouse ? "#30BF6BFF" : "transparent")

                        Behavior on color { ColorAnimation { duration: 130 } }
                        Behavior on border.color { ColorAnimation { duration: 130 } }

                        Text {
                            anchors.centerIn: parent
                            text: (index + 1).toString()
                            color: wsTile.isActive
                                ? "#F4F7FB"
                                : (workspaceMouse.containsMouse ? "#C3CCDC" : "#8B96AC")
                            font.pixelSize: Theme.fontCaption
                            font.weight: wsTile.isActive ? Font.DemiBold : Font.Medium
                        }

                        // Punto sutil de foco activo
                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 1.5
                            width: wsTile.isActive ? 8 : 0
                            height: 2
                            radius: 1
                            color: "#BF6BFF"
                            visible: wsTile.isActive

                            Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
                        }

                        MouseArea {
                            id: workspaceMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor

                            onClicked: svc.switchDesktop(index)

                            onWheel: (wheel) => {
                                if (svc.desktopIds.length === 0)
                                    return
                                if (wheel.angleDelta.y > 0)
                                    svc.switchDesktop(svc.currentDesktopNumber - 2)
                                else if (wheel.angleDelta.y < 0)
                                    svc.switchDesktop(svc.currentDesktopNumber)
                                wheel.accepted = true
                            }
                        }
                    }
                }
            }
        }

        // ZONA CENTRAL: Botón MINATO (cápsula Tahoe con acento violeta, hover preservado + clic seguro)
        Rectangle {
            id: centerButton
            width: bar.centerWidth + 12
            height: 28
            radius: 14
            anchors.centerIn: parent

            readonly property bool highlighted: mainDashboardMouse.containsMouse || mainDashboard.panelVisible

            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: centerButton.highlighted ? "#88161C30" : "#580F1424"
                }
                GradientStop {
                    position: 1.0
                    color: centerButton.highlighted ? "#680F1424" : "#3E0F1424"
                }
            }

            border.width: 1
            border.color: centerButton.highlighted ? "#99BF6BFF" : "#35C3CCDC"

            Behavior on border.color { ColorAnimation { duration: 140 } }

            Row {
                anchors.centerIn: parent
                spacing: 6

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: centerButton.highlighted ? "#BF6BFF" : "#BF6BFF"
                    Behavior on color { ColorAnimation { duration: 140 } }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "MINATO"
                    color: centerButton.highlighted ? "#F4F7FB" : "#F4F7FB"
                    font.pixelSize: bar.ultraCompact ? 10 : 11
                    font.bold: true
                    font.letterSpacing: bar.ultraCompact ? 1.8 : 2.2
                }
            }

            MouseArea {
                id: mainDashboardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    let wasVisible = mainDashboard.panelVisible
                    mainDashboard.buttonEntered()
                    if (!wasVisible)
                        bar.lastHoverOpenMs = Date.now()
                }
                onExited: mainDashboard.buttonExited()
                onClicked: {
                    if (!mainDashboard.panelVisible) {
                        mainDashboard.buttonEntered()
                        bar.lastHoverOpenMs = Date.now()
                    } else if (Date.now() - bar.lastHoverOpenMs > 450) {
                        mainDashboard.panelVisible = false
                    }
                }
            }
        }

        // ZONA DERECHA: Telemetría real de monitor.sh + Fecha y hora
        Item {
            id: rightSection
            anchors {
                right: parent.right
                rightMargin: bar.innerPadding
                verticalCenter: parent.verticalCenter
            }
            width: Math.min(rightRow.implicitWidth, bar.sideBudget)
            height: 30
            clip: true

            Row {
                id: rightRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: bar.rightSpacing

                // 1. Wi-Fi (icono vectorial + SSID cuando hay espacio)
                Row {
                    id: wifiPill
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Canvas {
                        id: wifiCanvas
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                        Component.onCompleted: requestPaint()

                        Connections {
                            target: svc
                            function onWifiChanged() { wifiCanvas.requestPaint() }
                            function onSignalChanged() { wifiCanvas.requestPaint() }
                        }

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var s = Math.min(width, height) / 24.0
                            ctx.save()
                            ctx.scale(s, s)
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            var sig = Number(svc.signal)
                            if (isNaN(sig)) sig = 0

                            if (!bar.wifiConnected && !bar.wifiConnecting) {
                                ctx.strokeStyle = "#8B96AC"
                                ctx.lineWidth = 2.0
                                ctx.beginPath()
                                ctx.arc(12, 18, 12.5, Math.PI * 1.25, Math.PI * 1.75, false)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.arc(12, 18, 8.2, Math.PI * 1.25, Math.PI * 1.75, false)
                                ctx.stroke()

                                ctx.strokeStyle = "#FF4D7E"
                                ctx.lineWidth = 2.0
                                ctx.beginPath()
                                ctx.moveTo(5, 5)
                                ctx.lineTo(19, 19)
                                ctx.stroke()
                                ctx.restore()
                                return
                            }

                            var activeCol = "#00E5FF"
                            var dimCol = "#388B96AC"

                            ctx.lineWidth = 2.0
                            ctx.strokeStyle = (bar.wifiConnected && sig >= 70) ? activeCol : dimCol
                            ctx.beginPath()
                            ctx.arc(12, 18.5, 13.0, Math.PI * 1.24, Math.PI * 1.76, false)
                            ctx.stroke()

                            ctx.strokeStyle = (bar.wifiConnected && sig >= 40) ? activeCol : dimCol
                            ctx.beginPath()
                            ctx.arc(12, 18.5, 8.6, Math.PI * 1.23, Math.PI * 1.77, false)
                            ctx.stroke()

                            ctx.strokeStyle = (bar.wifiConnected && sig >= 15) || bar.wifiConnecting ? activeCol : dimCol
                            ctx.beginPath()
                            ctx.arc(12, 18.5, 4.4, Math.PI * 1.22, Math.PI * 1.78, false)
                            ctx.stroke()

                            ctx.fillStyle = activeCol
                            ctx.beginPath()
                            ctx.arc(12, 19.2, 1.6, 0, Math.PI * 2, false)
                            ctx.fill()
                            ctx.restore()
                        }
                    }

                    Text {
                        id: wifiSsidText
                        visible: bar.showWifiSsid
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.wifiConnected ? svc.wifi : (bar.wifiConnecting ? "Conectando" : "Sin red")
                        color: bar.wifiConnected ? "#F4F7FB" : "#8B96AC"
                        font.pixelSize: Theme.fontBodySm
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        width: Math.min(implicitWidth, bar.maxSsidWidth)
                    }
                }

                Rectangle {
                    width: 1
                    height: 14
                    color: "#388B96AC"
                    anchors.verticalCenter: parent.verticalCenter
                }

                // 2. Volumen (icono vectorial + porcentaje real)
                Row {
                    id: volumePill
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Canvas {
                        id: volumeCanvas
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                        Component.onCompleted: requestPaint()

                        Connections {
                            target: svc
                            function onVolumeChanged() { volumeCanvas.requestPaint() }
                        }

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var s = Math.min(width, height) / 24.0
                            ctx.save()
                            ctx.scale(s, s)
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            var lvl = Number(svc.volume)
                            var isMutedOrMissing = (svc.volume === "--" || svc.volume === "N/D" || svc.volume === "" || isNaN(lvl) || lvl <= 0)
                            var iconCol = isMutedOrMissing ? "#8B96AC" : "#2E9BFF"

                            ctx.strokeStyle = iconCol
                            ctx.fillStyle = iconCol
                            ctx.lineWidth = 1.9

                            // Cuerpo del altavoz
                            ctx.beginPath()
                            ctx.moveTo(4, 9.5)
                            ctx.lineTo(8, 9.5)
                            ctx.lineTo(13, 5.2)
                            ctx.lineTo(13, 18.8)
                            ctx.lineTo(8, 14.5)
                            ctx.lineTo(4, 14.5)
                            ctx.closePath()
                            ctx.stroke()

                            if (isMutedOrMissing) {
                                ctx.strokeStyle = "#FF4D7E"
                                ctx.lineWidth = 2.0
                                ctx.beginPath()
                                ctx.moveTo(16.5, 9.5)
                                ctx.lineTo(20.5, 14.5)
                                ctx.moveTo(20.5, 9.5)
                                ctx.lineTo(16.5, 14.5)
                                ctx.stroke()
                            } else {
                                ctx.strokeStyle = iconCol
                                ctx.lineWidth = 1.9
                                ctx.beginPath()
                                ctx.arc(13.5, 12, 3.6, -Math.PI * 0.34, Math.PI * 0.34, false)
                                ctx.stroke()

                                if (lvl > 40) {
                                    ctx.beginPath()
                                    ctx.arc(13.5, 12, 6.8, -Math.PI * 0.38, Math.PI * 0.38, false)
                                    ctx.stroke()
                                }
                            }
                            ctx.restore()
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.volumeLabel
                        color: "#F4F7FB"
                        font.pixelSize: Theme.fontBodySm
                        font.weight: Font.Medium
                    }
                }

                Rectangle {
                    visible: bar.hasBattery
                    width: 1
                    height: 14
                    color: "#388B96AC"
                    anchors.verticalCenter: parent.verticalCenter
                }

                // 3. Batería (visible únicamente si existe batería real)
                Row {
                    id: batteryPill
                    visible: bar.hasBattery
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Canvas {
                        id: batteryCanvas
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter
                        Component.onCompleted: requestPaint()

                        Connections {
                            target: svc
                            function onBatteryChanged() { batteryCanvas.requestPaint() }
                            function onChargingChanged() { batteryCanvas.requestPaint() }
                        }

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var s = Math.min(width, height) / 24.0
                            ctx.save()
                            ctx.scale(s, s)
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            var pct = Number(svc.battery)
                            if (isNaN(pct)) pct = 0
                            pct = Math.max(0, Math.min(100, pct))
                            var isCharging = (svc.charging === "Charging")

                            var strokeCol = isCharging ? "#00E5FF" : (pct <= 15 ? "#FF4D7E" : (pct <= 30 ? "#FFCE3A" : "#C3CCDC"))
                            var fillCol = isCharging ? "#2EE6A8" : (pct <= 15 ? "#FF4D7E" : (pct <= 30 ? "#FFCE3A" : "#00E5FF"))

                            // Contorno de batería
                            ctx.strokeStyle = strokeCol
                            ctx.lineWidth = 1.8
                            ctx.beginPath()
                            ctx.moveTo(5.0, 6.5)
                            ctx.lineTo(16.5, 6.5)
                            ctx.quadraticCurveTo(19.0, 6.5, 19.0, 9.0)
                            ctx.lineTo(19.0, 15.0)
                            ctx.quadraticCurveTo(19.0, 17.5, 16.5, 17.5)
                            ctx.lineTo(5.0, 17.5)
                            ctx.quadraticCurveTo(2.5, 17.5, 2.5, 15.0)
                            ctx.lineTo(2.5, 9.0)
                            ctx.quadraticCurveTo(2.5, 6.5, 5.0, 6.5)
                            ctx.closePath()
                            ctx.stroke()

                            // Terminal positivo
                            ctx.fillStyle = strokeCol
                            ctx.fillRect(19.8, 9.8, 1.8, 4.4)

                            // Nivel de carga real
                            var fillW = Math.max(1.5, 12.5 * (pct / 100.0))
                            ctx.fillStyle = fillCol
                            ctx.fillRect(4.5, 8.5, fillW, 7)

                            // Indicador de carga
                            if (isCharging) {
                                ctx.strokeStyle = "#090B14"
                                ctx.lineWidth = 2.0
                                ctx.beginPath()
                                ctx.moveTo(11.8, 7.6)
                                ctx.lineTo(9.4, 12.0)
                                ctx.lineTo(11.8, 12.0)
                                ctx.lineTo(10.0, 16.4)
                                ctx.stroke()
                            }
                            ctx.restore()
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: bar.batteryLabel
                        color: svc.charging === "Charging" ? "#2EE6A8" : "#F4F7FB"
                        font.pixelSize: Theme.fontBodySm
                        font.weight: Font.Medium
                    }
                }

                Rectangle {
                    width: 1
                    height: 14
                    color: "#388B96AC"
                    anchors.verticalCenter: parent.verticalCenter
                }

                // 4. Buscador y notificaciones (Essentials)
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: searchMouse.containsMouse ? "#28FFFFFF" : "transparent"
                        border.width: 1
                        border.color: searchMouse.containsMouse ? "#552E9BFF" : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "⌕"
                            color: "#00E5FF"
                            font.pixelSize: 16
                        }
                        MouseArea {
                            id: searchMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: essentials.toggleLauncher()
                        }
                    }

                    Rectangle {
                        width: 26; height: 26; radius: 8
                        color: bellMouse.containsMouse || essentials.historyOpen ? "#28FFFFFF" : "transparent"
                        border.width: 1
                        border.color: bellMouse.containsMouse || essentials.historyOpen ? "#55BF6BFF" : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "◔"
                            color: essentials.doNotDisturb ? "#8B96AC" : "#BF6BFF"
                            font.pixelSize: 15
                        }
                        Rectangle {
                            visible: essentials.unreadCount > 0
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: -3
                            anchors.rightMargin: -3
                            width: Math.max(14, badgeText.implicitWidth + 6)
                            height: 14
                            radius: 7
                            color: "#FF4D7E"
                            Text {
                                id: badgeText
                                anchors.centerIn: parent
                                text: essentials.unreadCount > 9 ? "9+" : essentials.unreadCount
                                color: "#FFFFFF"
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }
                        MouseArea {
                            id: bellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: essentials.toggleHistory()
                        }
                    }
                }

                Rectangle {
                    width: 1
                    height: 14
                    color: "#388B96AC"
                    anchors.verticalCenter: parent.verticalCenter
                }

                // 5. Fecha y hora en español
                Text {
                    id: clockLabel
                    anchors.verticalCenter: parent.verticalCenter
                    text: bar.showFullDate ? bar.clockText : bar.clockTimeOnly
                    color: "#F4F7FB"
                    font.pixelSize: Theme.fontBodySm
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    MainDashboard {
        id: mainDashboard
    }

    // Notificaciones, buscador y OSD (opt-in; ver Essentials.qml).
    Essentials {
        id: essentials
    }
}
