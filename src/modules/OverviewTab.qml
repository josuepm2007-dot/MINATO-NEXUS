import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../resources/themes"
import "../components"
import "../services"

Item {
    id: root

    // ---------- Reloj (inicializado de inmediato, sin "--:--") ----------
    property string clockTime: ""
    property string clockAp: ""
    property string clockDate: ""

    // ---------- Control de interacción y calendario ----------
    property double lastInputMs: 0
    property double lastDndInputMs: 0
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    property var calendarCells: []

    readonly property var monthNames: [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]
    readonly property var fullDays: ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"]
    readonly property var shortMonths: ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]

    function markUserInput() {
        root.lastInputMs = Date.now()
    }

    function updateClock() {
        var now = new Date()
        var h24 = now.getHours()
        var m = now.getMinutes()
        root.clockTime = (h24 < 10 ? "0" : "") + h24 + ":" + (m < 10 ? "0" : "") + m
        root.clockAp = ""
        var dayWord = root.fullDays[now.getDay()]
        dayWord = dayWord.charAt(0).toUpperCase() + dayWord.slice(1)
        root.clockDate = dayWord + ", " + now.getDate() + " de " + root.shortMonths[now.getMonth()] + " de " + now.getFullYear()
    }

    function rebuildCalendar() {
        var first = new Date(root.viewYear, root.viewMonth, 1)
        var offset = (first.getDay() + 6) % 7
        var daysInMonth = new Date(root.viewYear, root.viewMonth + 1, 0).getDate()
        var daysInPrev = new Date(root.viewYear, root.viewMonth, 0).getDate()
        var today = new Date()
        var isThisMonth = (today.getFullYear() === root.viewYear && today.getMonth() === root.viewMonth)
        var out = []
        var nextDay = 1
        for (var i = 0; i < 42; i++) {
            var d = i - offset + 1
            if (d < 1) {
                out.push({ d: daysInPrev + d, inMonth: false, today: false })
            } else if (d > daysInMonth) {
                out.push({ d: nextDay++, inMonth: false, today: false })
            } else {
                out.push({ d: d, inMonth: true, today: isThisMonth && d === today.getDate() })
            }
        }
        root.calendarCells = out
    }

    function shiftMonth(delta) {
        var m = root.viewMonth + delta
        if (m < 0) {
            root.viewMonth = 11
            root.viewYear = root.viewYear - 1
        } else if (m > 11) {
            root.viewMonth = 0
            root.viewYear = root.viewYear + 1
        } else {
            root.viewMonth = m
        }
        root.rebuildCalendar()
    }

    function fmtSec(sec) {
        var t = Math.max(0, Math.floor(sec))
        var m = Math.floor(t / 60)
        var s = t % 60
        return m + ":" + (s < 10 ? "0" : "") + s
    }

    Component.onCompleted: {
        updateClock()
        rebuildCalendar()
        if (root.visible)
            sys.refreshAllVisible()
    }

    onVisibleChanged: {
        if (root.visible) {
            updateClock()
            sys.refreshAllVisible()
        }
    }

    // Estado/acciones de sistema en sys; la pestaña solo pinta (reloj,
    // calendario y fmtSec quedan aquí). lastInputMs/lastDndInputMs son de
    // la pestaña y entran al servicio por binding.
    SystemService {
        id: sys
        active: root.visible
        lastInputMs: root.lastInputMs
        lastDndInputMs: root.lastDndInputMs
        onInputMarked: root.markUserInput()
        onDndInputMarked: root.lastDndInputMs = Date.now()
    }

    // ---------- Temporizador del reloj (suspendido si root.visible === false) ----------
    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateClock()
    }

    // ---------- Superficie base integrada con MainDashboard (sin doble marco de acento) ----------
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMd
        clip: true
        color: "transparent"
        border.width: 0

        // Fondo gráfico sutil estilo MINATO Tahoe (integrado detrás del vidrio esmerilado)
        Image {
            anchors.fill: parent
            source: Theme.bgOverview
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: Theme.moduleBgOpacity
        }

        // Velo obsidiana profundo para jerarquía visual limpia
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#73090B14" }
                GradientStop { position: 0.55; color: "#80090B14" }
                GradientStop { position: 1.0; color: "#99090B14" }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: Theme.spaceMd
            spacing: Theme.spaceMd

            // ================= COLUMNA 1: Reloj + Volumen/Brillo + CPU/RAM/Temp + Batería =================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: Theme.spaceSm

                // Tarjeta 1: Reloj Digital + Fecha + MINATO Control Center + Captura
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 96
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        RowLayout {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2
                            Text {
                                text: (root.clockTime || "00:00").split(":")[0]
                                color: "#F4F7FB"
                                font.pixelSize: 40
                                font.bold: true
                            }
                            Text {
                                text: ":" + ((root.clockTime || "00:00").split(":")[1] || "00")
                                color: "#BF6BFF"
                                font.pixelSize: 40
                                font.bold: true
                            }
                            Text {
                                visible: root.clockAp.length > 0
                                text: root.clockAp
                                color: "#BF6BFF"
                                font.pixelSize: Theme.fontBodySm
                                font.bold: true
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: 7
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.clockDate
                            color: "#C3CCDC"
                            font.pixelSize: Theme.fontBodySm
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "MINATO · CONTROL CENTER"
                            color: Theme.accentBlue
                            font.pixelSize: Theme.fontCaption
                            font.letterSpacing: 2.0
                            font.bold: true
                        }
                    }

                    // Botón de captura de pantalla (Spectacle) con respaldo vectorial
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 9
                        width: 26; height: 26; radius: 7
                        color: shotMa.containsMouse ? "#33BF6BFF" : "#18FFFFFF"
                        border.width: 1
                        border.color: shotMa.containsMouse ? "#88BF6BFF" : "#44BF6BFF"

                        Behavior on color { ColorAnimation { duration: 130 } }

                        IconImage {
                            id: shotIcon
                            anchors.centerIn: parent
                            source: Quickshell.iconPath("spectacle")
                            implicitSize: 14
                            visible: status === Image.Ready
                        }
                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            visible: shotIcon.status !== Image.Ready
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = "#C3CCDC"
                                ctx.lineWidth = 1.5
                                ctx.strokeRect(2, 3, 10, 8)
                                ctx.beginPath(); ctx.arc(7, 7, 2.2, 0, Math.PI * 2); ctx.stroke()
                            }
                        }
                        MouseArea {
                            id: shotMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sys.launchDetached("spectacle")
                        }
                    }
                }

                // Tarjeta 2: Sliders de Volumen (con Mute en icono) y Brillo
                GlassPanel {
                    Layout.fillWidth: true
                    // Alto real del contenido: márgenes 10+10, dos controles de
                    // 36 (fila 20 + spacing 2 + slider 14) y spacing 6 = 98.
                    // Con 80 el control de Brillo sobresalía de la caja.
                    implicitHeight: 98
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Control de Volumen + Botón Mute en icono
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                spacing: 6

                                Rectangle {
                                    width: 20; height: 20; radius: 6
                                    color: muteMa.containsMouse ? "#28BF6BFF" : "transparent"
                                    border.width: muteMa.containsMouse ? 1 : 0
                                    border.color: "#55BF6BFF"

                                    Canvas {
                                        id: volIconCanvas
                                        anchors.centerIn: parent
                                        width: 14; height: 14
                                        Component.onCompleted: requestPaint()

                                        Connections {
                                            target: sys
                                            function onVolumeMutedChanged() { volIconCanvas.requestPaint() }
                                            function onVolumePctChanged() { volIconCanvas.requestPaint() }
                                        }

                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var s = 14.0 / 24.0
                                            ctx.save()
                                            ctx.scale(s, s)
                                            ctx.lineCap = "round"
                                            ctx.lineJoin = "round"

                                            var isMute = sys.volumeMuted || sys.volumePct === 0
                                            var col = isMute ? Theme.danger : Theme.accentElectric
                                            ctx.strokeStyle = col
                                            ctx.lineWidth = 2.1

                                            ctx.beginPath()
                                            ctx.moveTo(4, 9.5)
                                            ctx.lineTo(8, 9.5)
                                            ctx.lineTo(13, 5.2)
                                            ctx.lineTo(13, 18.8)
                                            ctx.lineTo(8, 14.5)
                                            ctx.lineTo(4, 14.5)
                                            ctx.closePath()
                                            ctx.stroke()

                                            if (isMute) {
                                                ctx.beginPath()
                                                ctx.moveTo(16.5, 9.5); ctx.lineTo(20.5, 14.5)
                                                ctx.moveTo(20.5, 9.5); ctx.lineTo(16.5, 14.5)
                                                ctx.stroke()
                                            } else {
                                                ctx.beginPath()
                                                ctx.arc(13.5, 12, 3.6, -Math.PI * 0.34, Math.PI * 0.34, false)
                                                ctx.stroke()
                                                if (sys.volumePct > 40 || sys.volumePct < 0) {
                                                    ctx.beginPath()
                                                    ctx.arc(13.5, 12, 6.8, -Math.PI * 0.38, Math.PI * 0.38, false)
                                                    ctx.stroke()
                                                }
                                            }
                                            ctx.restore()
                                        }
                                    }

                                    MouseArea {
                                        id: muteMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: sys.toggleMute()
                                    }
                                }

                                Text {
                                    text: "Volumen"
                                    color: "#F4F7FB"
                                    font.pixelSize: Theme.fontBodySm
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: sys.volumeMuted
                                        ? (sys.volumePct >= 0 ? ("Mudo (" + sys.volumePct + "%)") : "Silenciado")
                                        : (sys.volumePct >= 0 ? (sys.volumePct + "%") : "N/D")
                                    color: sys.volumeMuted ? Theme.danger : Theme.accentElectric
                                    font.pixelSize: Theme.fontCaption
                                    font.bold: true
                                }
                            }

                            Item {
                                id: volSliderItem
                                Layout.fillWidth: true
                                Layout.preferredHeight: 14
                                implicitHeight: 14
                                readonly property real volRatio: sys.volumePct > 0 ? (sys.volumePct / 100.0) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 5; radius: 2.5
                                    color: "#161C30"
                                    Rectangle {
                                        width: volSliderItem.volRatio > 0 ? Math.max(6, parent.width * volSliderItem.volRatio) : 0
                                        height: parent.height; radius: 2.5
                                        opacity: sys.volumeMuted ? 0.45 : 1.0
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 0.65; color: "#00E5FF" }
                                            GradientStop { position: 1.0; color: "#BF6BFF" }
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 12; height: 12; radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - 12, parent.width * volSliderItem.volRatio - 6))
                                    color: "#FFFFFF"
                                    border.width: 2
                                    border.color: sys.volumeMuted ? "#FF4D7E" : "#00E5FF"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => sys.setVolume((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) sys.setVolume((m.x / width) * 100) }
                                }
                            }
                        }

                        // Control de Brillo
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: false
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: false
                                spacing: 6

                                Item {
                                    width: 20; height: 20
                                    IconImage {
                                        id: briIcon
                                        anchors.centerIn: parent
                                        source: Quickshell.iconPath("brightness-high")
                                        implicitSize: 13
                                        visible: status === Image.Ready
                                    }
                                    Canvas {
                                        anchors.centerIn: parent
                                        width: 14; height: 14
                                        visible: briIcon.status !== Image.Ready
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            ctx.strokeStyle = "#BF6BFF"
                                            ctx.lineWidth = 1.6
                                            ctx.beginPath(); ctx.arc(7, 7, 3, 0, Math.PI * 2); ctx.stroke()
                                        }
                                    }
                                }
                                Text { text: "Brillo"; color: "#F4F7FB"; font.pixelSize: Theme.fontBodySm; font.bold: true }
                                Item { Layout.fillWidth: true }
                                Text { text: sys.brightnessPct >= 0 ? (sys.brightnessPct + "%") : "N/D"; color: "#00E5FF"; font.pixelSize: Theme.fontCaption; font.bold: true }
                            }

                            Item {
                                id: briSliderItem
                                Layout.fillWidth: true
                                Layout.preferredHeight: 14
                                implicitHeight: 14
                                readonly property real briRatio: sys.brightnessPct > 0 ? (sys.brightnessPct / 100.0) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 5; radius: 2.5
                                    color: "#161C30"
                                    Rectangle {
                                        width: briSliderItem.briRatio > 0 ? Math.max(6, parent.width * briSliderItem.briRatio) : 0
                                        height: parent.height; radius: 2.5
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: "#00E5FF" }
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 12; height: 12; radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - 12, parent.width * briSliderItem.briRatio - 6))
                                    color: "#FFFFFF"
                                    border.width: 2; border.color: "#00E5FF"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => sys.setBrightness((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) sys.setBrightness((m.x / width) * 100) }
                                }
                            }
                        }
                    }
                }

                // Tarjeta 3: Indicadores circulares CPU, RAM y Temperatura
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 86
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: Theme.spaceXs

                        Repeater {
                            model: [
                                { kind: "cpu", label: "CPU", ring: "#00E5FF" },
                                { kind: "ram", label: "RAM", ring: "#00E5FF" },
                                { kind: "temp", label: "Temp.", ring: "#00E5FF" }
                            ]
                            delegate: ColumnLayout {
                                required property var modelData
                                readonly property real fracVal: modelData.kind === "cpu"
                                    ? (sys.cpuPct > 0 ? sys.cpuPct / 100.0 : 0)
                                    : (modelData.kind === "ram"
                                        ? (sys.ramPct > 0 ? sys.ramPct / 100.0 : 0)
                                        : (sys.tempC > 0 ? Math.min(1.0, sys.tempC / 100.0) : 0))
                                readonly property string displayVal: modelData.kind === "cpu"
                                    ? (sys.cpuPct >= 0 ? (sys.cpuPct + "%") : "N/D")
                                    : (modelData.kind === "ram"
                                        ? (sys.ramPct >= 0 ? (sys.ramPct + "%") : "N/D")
                                        : (sys.tempC >= 0 ? (sys.tempC + "°") : "N/D"))
                                // Tres apartados en tercios iguales y
                                // centrados en vertical en la tarjeta
                                // (antes quedaban pegados arriba y el
                                // reparto no era explícito, Fase 1).
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.fillHeight: false
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.fillWidth: false
                                    Layout.preferredWidth: 50
                                    Layout.preferredHeight: 50
                                    implicitWidth: 50
                                    implicitHeight: 50

                                    Canvas {
                                        id: ringCanvas
                                        anchors.fill: parent
                                        property real pct: fracVal
                                        property color strokeCol: modelData.ring
                                        Component.onCompleted: requestPaint()
                                        onPctChanged: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var cx = width / 2
                                            var cy = height / 2
                                            var r = 20
                                            ctx.lineWidth = 4.2
                                            ctx.lineCap = "round"

                                            ctx.beginPath()
                                            ctx.arc(cx, cy, r, 0, Math.PI * 2)
                                            ctx.strokeStyle = "#161C30"
                                            ctx.stroke()

                                            if (pct > 0) {
                                                ctx.beginPath()
                                                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.03, Math.min(1, pct)))
                                                ctx.strokeStyle = strokeCol
                                                ctx.stroke()
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: displayVal
                                        color: "#F4F7FB"
                                        font.pixelSize: Theme.fontCaption
                                        font.bold: true
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData.label
                                    color: "#C3CCDC"
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sys.launchDetached("plasma-systemmonitor")
                    }
                }

                // Tarjeta 4: Batería y GPU
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 66
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: Theme.spaceXs

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage {
                                id: batIcon
                                source: Quickshell.iconPath("battery-good")
                                implicitSize: 13
                                visible: status === Image.Ready
                            }
                            Text { text: "Batería"; color: "#F4F7FB"; font.pixelSize: Theme.fontBody; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: sys.batteryPct >= 0 ? (sys.batteryPct + "%") : "N/D"; color: "#00E5FF"; font.pixelSize: Theme.fontBodySm; font.bold: true }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6; radius: 3
                            color: "#161C30"
                            Rectangle {
                                width: sys.batteryPct > 0 ? Math.max(6, parent.width * (sys.batteryPct / 100)) : 0
                                height: parent.height; radius: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#BF6BFF" }
                                    GradientStop { position: 1.0; color: "#00E5FF" }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: sys.batteryPct >= 0
                                    ? (sys.hasAcInfo ? (sys.onAc ? "Conectada a corriente" : "En batería") : sys.batteryStatus)
                                    : (sys.hasAcInfo ? (sys.onAc ? "AC conectado (sin batería)" : "Sin batería") : "Sin batería · N/D")
                                color: "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: sys.gpuPct >= 0 ? ("GPU " + sys.gpuPct + "%") : "GPU N/D"
                                color: "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                            }
                        }
                    }
                }
            }

            // ================= COLUMNA 2: Clima + Almacenamiento + Calendario =================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: Theme.spaceSm

                // Tarjeta 1: Clima (actualización cada 30 min + botón manual + estado)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 96
                    radius: Theme.radiusMd
                    color: "#DB0F1424"
                    border.width: 1
                    border.color: "#402E9BFF"

                    Rectangle {
                        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                        height: 1
                        color: "#22FFFFFF"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: Theme.spaceSm

                        Item {
                            width: 28; height: 28
                            IconImage {
                                id: curWeatherIcon
                                anchors.centerIn: parent
                                source: Quickshell.iconPath(sys.weatherIconName)
                                implicitSize: 26
                                visible: status === Image.Ready
                            }
                            Canvas {
                                anchors.centerIn: parent
                                width: 24; height: 24
                                visible: curWeatherIcon.status !== Image.Ready
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.strokeStyle = "#BF6BFF"
                                    ctx.lineWidth = 1.8
                                    ctx.beginPath()
                                    ctx.arc(10, 13, 4.5, Math.PI * 0.5, Math.PI * 1.65)
                                    ctx.arc(14.5, 11, 4.5, Math.PI * 1.1, Math.PI * 0.25)
                                    ctx.stroke()
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: sys.weatherTemp
                                color: "#F4F7FB"
                                font.pixelSize: Theme.fontDisplay
                                font.bold: true
                            }
                            Text {
                                text: sys.weatherDesc
                                color: sys.weatherError && !sys.weatherHasValidData ? Theme.warning : Theme.accentBlue
                                font.pixelSize: Theme.fontCaption
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                            Text {
                                text: sys.weatherLoading
                                    ? (sys.weatherLabel + " · Actualizando…")
                                    : (sys.weatherStatusMsg.length > 0 ? (sys.weatherLabel + " · " + sys.weatherStatusMsg) : sys.weatherLabel)
                                color: "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle { width: 1; Layout.fillHeight: true; color: "#358B96AC" }

                        Row {
                            spacing: 6
                            Repeater {
                                model: sys.weatherForecast.length > 0 ? sys.weatherForecast : [
                                    { d: "--", icon: "weather-none-available", t: "N/D" },
                                    { d: "--", icon: "weather-none-available", t: "N/D" },
                                    { d: "--", icon: "weather-none-available", t: "N/D" }
                                ]
                                delegate: Column {
                                    required property var modelData
                                    spacing: 2
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.d; color: "#C3CCDC"; font.pixelSize: Theme.fontCaption }
                                    Item {
                                        width: 15; height: 15
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        IconImage {
                                            id: fcIcon
                                            anchors.centerIn: parent
                                            source: Quickshell.iconPath(modelData.icon)
                                            implicitSize: 15
                                            visible: status === Image.Ready
                                        }
                                        Canvas {
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            visible: fcIcon.status !== Image.Ready
                                            Component.onCompleted: requestPaint()
                                            onPaint: {
                                                var ctx = getContext("2d")
                                                ctx.clearRect(0, 0, width, height)
                                                ctx.strokeStyle = "#C3CCDC"
                                                ctx.lineWidth = 1.4
                                                ctx.beginPath(); ctx.arc(7, 7, 4, 0, Math.PI * 2); ctx.stroke()
                                            }
                                        }
                                    }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t; color: "#F4F7FB"; font.pixelSize: Theme.fontCaption }
                                }
                            }
                        }
                    }

                    // Botón discreto de actualización manual de clima
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 5
                        width: 18; height: 18; radius: 6
                        color: weatherRefreshMa.containsMouse ? "#30BF6BFF" : "transparent"
                        border.width: weatherRefreshMa.containsMouse ? 1 : 0
                        border.color: "#55BF6BFF"

                        Canvas {
                            id: weatherRefreshCanvas
                            anchors.centerIn: parent
                            width: 11; height: 11
                            opacity: sys.weatherLoading ? 0.95 : 0.72
                            Component.onCompleted: requestPaint()

                            Connections {
                                target: sys
                                function onWeatherLoadingChanged() { weatherRefreshCanvas.requestPaint() }
                            }

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = sys.weatherLoading ? "#00E5FF" : "#C3CCDC"
                                ctx.lineWidth = 1.5
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                ctx.arc(5.5, 5.5, 3.6, 0.4, Math.PI * 1.75, false)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(7.4, 2.3); ctx.lineTo(9.2, 2.5); ctx.lineTo(8.5, 4.3)
                                ctx.stroke()
                            }
                        }

                        MouseArea {
                            id: weatherRefreshMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!sys.weatherLoading)
                                    sys.refreshWeather(true)
                            }
                        }
                    }
                }

                // Tarjeta 2: Almacenamiento
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 68
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: Theme.spaceXs

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage {
                                id: diskIcon
                                source: Quickshell.iconPath("drive-harddisk")
                                implicitSize: 13
                                visible: status === Image.Ready
                            }
                            Text { text: "Almacenamiento"; color: "#F4F7FB"; font.pixelSize: Theme.fontBody; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: sys.storagePct >= 0 ? (sys.storagePct + "%") : "N/D"; color: "#00E5FF"; font.pixelSize: Theme.fontBodySm; font.bold: true }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6; radius: 3
                            color: "#161C30"
                            Rectangle {
                                width: sys.storagePct > 0 ? Math.max(6, parent.width * (sys.storagePct / 100)) : 0
                                height: parent.height; radius: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#BF6BFF" }
                                    GradientStop { position: 1.0; color: "#00E5FF" }
                                }
                            }
                        }

                        Text {
                            text: sys.storageLabel
                            color: "#C3CCDC"
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: sys.launchDetached("dolphin")
                    }
                }

                // Tarjeta 3: Calendario mensual interactivo
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 186
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: Theme.spaceXs

                        RowLayout {
                            Layout.fillWidth: true
                            Rectangle {
                                width: 22; height: 22; radius: 6
                                color: prevCalMa.containsMouse ? "#33BF6BFF" : "transparent"
                                Text { anchors.centerIn: parent; text: "‹"; color: "#2E9BFF"; font.pixelSize: 16; font.bold: true }
                                MouseArea { id: prevCalMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(-1) }
                            }
                            Item { Layout.fillWidth: true }
                            Row {
                                spacing: 5
                                IconImage {
                                    source: Quickshell.iconPath("office-calendar")
                                    implicitSize: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: status === Image.Ready
                                }
                                Text {
                                    text: root.monthNames[root.viewMonth] + " " + root.viewYear
                                    color: "#F4F7FB"
                                    font.pixelSize: Theme.fontBody
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: 22; height: 22; radius: 6
                                color: nextCalMa.containsMouse ? "#33BF6BFF" : "transparent"
                                Text { anchors.centerIn: parent; text: "›"; color: "#2E9BFF"; font.pixelSize: 16; font.bold: true }
                                MouseArea { id: nextCalMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(1) }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 7
                            Repeater {
                                model: ["Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom"]
                                delegate: Text {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData
                                    color: "#BF6BFF"
                                    font.pixelSize: Theme.fontCaption
                                    font.bold: true
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 7
                            rowSpacing: 1
                            columnSpacing: 1

                            Repeater {
                                model: root.calendarCells
                                delegate: Item {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 20; height: 20; radius: Theme.radiusSm
                                        visible: modelData.today
                                        border.width: 1; border.color: "#FFFFFF"
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: "#00E5FF" }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: String(modelData.d)
                                        color: modelData.today ? "#FFFFFF" : (modelData.inMonth ? "#F4F7FB" : "#8B96AC")
                                        font.pixelSize: Theme.fontCaption
                                        font.bold: modelData.today
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ================= COLUMNA 3: Reproductor Musical + Wi-Fi + Bluetooth + Avión + DND =================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: Theme.spaceSm

                // Tarjeta 1: Reproductor musical compacto
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 152
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ClippingRectangle {
                                width: 48; height: 48; radius: 12
                                contentUnderBorder: true
                                border.width: 1; border.color: "#2AFFFFFF"
                                color: "#0F1424"
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#BF6BFF" }
                                        GradientStop { position: 1.0; color: "#00E5FF" }
                                    }
                                }
                                Image {
                                    id: miniCoverImg
                                    anchors.fill: parent
                                    source: sys.mprisCoverUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    visible: status === Image.Ready
                                }
                                IconImage {
                                    id: miniAudioFallback
                                    anchors.centerIn: parent
                                    visible: miniCoverImg.status !== Image.Ready && status === Image.Ready
                                    source: Quickshell.iconPath("audio-x-generic")
                                    implicitSize: 22
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: miniCoverImg.status !== Image.Ready && miniAudioFallback.status !== Image.Ready
                                    text: "♪"
                                    color: "#F4F7FB"
                                    font.pixelSize: 20
                                    font.bold: true
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        color: Theme.accent
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: sys.mprisSource.length > 0
                                            ? (sys.mprisSource + " · " + (sys.mprisPlaying ? "Reproduciendo" : "En pausa"))
                                            : "Sin fuente activa"
                                        color: sys.mprisPlaying ? "#BF6BFF" : "#8B96AC"
                                        font.pixelSize: Theme.fontCaption
                                        font.bold: true
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: sys.mprisTitle
                                    color: "#F4F7FB"
                                    font.pixelSize: Theme.fontBody
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: sys.mprisArtist
                                    color: "#C3CCDC"
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Item {
                                id: mediaSliderItem
                                Layout.fillWidth: true
                                Layout.preferredHeight: 10
                                implicitHeight: 10
                                readonly property real mediaRatio: sys.mprisLenSec > 0 ? Math.min(1, sys.mprisPosSec / sys.mprisLenSec) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 4; radius: 2
                                    color: "#161C30"
                                    Rectangle {
                                        width: mediaSliderItem.mediaRatio > 0 ? Math.max(4, parent.width * mediaSliderItem.mediaRatio) : 0
                                        height: parent.height; radius: 2
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: "#00E5FF" }
                                        }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (m) => {
                                        if (sys.mprisLenSec <= 0) return
                                        var sec = Math.floor((m.x / width) * sys.mprisLenSec)
                                        sys.runPlayerctl(["position", String(sec)])
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: root.fmtSec(sys.mprisPosSec); color: "#8B96AC"; font.pixelSize: Theme.fontCaption }
                                Item { Layout.fillWidth: true }
                                Text { text: sys.mprisLenSec > 0 ? root.fmtSec(sys.mprisLenSec) : "--:--"; color: "#8B96AC"; font.pixelSize: Theme.fontCaption }
                            }
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 18

                            Item {
                                width: 26; height: 26
                                Canvas {
                                    anchors.centerIn: parent
                                    width: 12; height: 12
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.fillStyle = "#F4F7FB"
                                        ctx.fillRect(1, 2, 2, 8)
                                        ctx.beginPath(); ctx.moveTo(11, 2); ctx.lineTo(4, 6); ctx.lineTo(11, 10); ctx.closePath(); ctx.fill()
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: sys.runPlayerctl(["previous"])
                                }
                            }

                            Rectangle {
                                width: 38; height: 38; radius: 19
                                color: playMa.containsMouse ? Theme.bgElevated : Theme.bgSurface
                                border.width: 1.5
                                border.color: playMa.containsMouse ? Theme.accent : Theme.accent

                                Behavior on border.color { ColorAnimation { duration: 130 } }

                                Canvas {
                                    id: miniPlayCanvas
                                    anchors.centerIn: parent
                                    width: 14; height: 14
                                    property bool playing: sys.mprisPlaying
                                    onPlayingChanged: requestPaint()
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.fillStyle = "#FFFFFF"
                                        if (playing) {
                                            ctx.fillRect(2, 1, 3.5, 12)
                                            ctx.fillRect(8.5, 1, 3.5, 12)
                                        } else {
                                            ctx.beginPath(); ctx.moveTo(3, 1); ctx.lineTo(13, 7); ctx.lineTo(3, 13); ctx.closePath(); ctx.fill()
                                        }
                                    }
                                }
                                MouseArea {
                                    id: playMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        sys.mprisPlaying = !sys.mprisPlaying
                                        sys.runPlayerctl(["play-pause"])
                                    }
                                }
                            }

                            Item {
                                width: 26; height: 26
                                Canvas {
                                    anchors.centerIn: parent
                                    width: 12; height: 12
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.fillStyle = "#F4F7FB"
                                        ctx.beginPath(); ctx.moveTo(1, 2); ctx.lineTo(8, 6); ctx.lineTo(1, 10); ctx.closePath(); ctx.fill()
                                        ctx.fillRect(9, 2, 2, 8)
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: sys.runPlayerctl(["next"])
                                }
                            }
                        }
                    }
                }

                // Tarjeta 2: Controles rápidos Wi-Fi, Bluetooth, Modo avión y No molestar
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 224
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Repeater {
                            model: [
                                {
                                    key: "wifi",
                                    title: "Wi-Fi",
                                    icon: "network-wireless",
                                    sub: sys.airplaneOn ? "Modo avión" : (sys.wifiOn ? (sys.wifiSsid || "Activado") : "Desactivado"),
                                    active: sys.wifiOn && !sys.airplaneOn,
                                    accent: "#BF6BFF"
                                },
                                {
                                    key: "bt",
                                    title: "Bluetooth",
                                    icon: "bluetooth-active",
                                    sub: sys.btOn ? (sys.btDeviceName || "Activado") : "Desactivado",
                                    active: sys.btOn,
                                    accent: "#BF6BFF"
                                },
                                {
                                    key: "air",
                                    title: "Modo avión",
                                    icon: "network-offline",
                                    sub: sys.airplaneOn ? "Activado" : "Desactivado",
                                    active: sys.airplaneOn,
                                    accent: "#BF6BFF"
                                },
                                {
                                    key: "dnd",
                                    title: "No molestar",
                                    icon: "notifications-disabled",
                                    sub: !sys.dndAvailable ? (sys.dndStatusMsg || "No disponible") : (sys.dndStatusMsg.length > 0 ? sys.dndStatusMsg : (sys.dndOn ? "Activado" : "Desactivado")),
                                    active: sys.dndAvailable && sys.dndOn,
                                    accent: "#BF6BFF"
                                }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                color: modelData.active
                                    ? "#590F1424"
                                    : (tileMa.containsMouse ? "#730F1424" : "#59090B14")
                                readonly property color accentCol: modelData.accent
                                border.width: 1
                                border.color: modelData.active ? Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.55) : "#382E9BFF"

                                Behavior on color { ColorAnimation { duration: 130 } }
                                Behavior on border.color { ColorAnimation { duration: 130 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 9
                                    spacing: 10

                                    Rectangle {
                                        width: 34; height: 34; radius: Theme.radiusSm
                                        color: modelData.active ? "#2C161C30" : "#18FFFFFF"
                                        border.width: 1
                                        border.color: modelData.active ? "#44BF6BFF" : "#402E9BFF"

                                        IconImage {
                                            id: toggleIconImg
                                            anchors.centerIn: parent
                                            source: Quickshell.iconPath(modelData.icon)
                                            implicitSize: 17
                                            visible: status === Image.Ready
                                        }
                                        Canvas {
                                            anchors.centerIn: parent
                                            width: 16; height: 16
                                            visible: toggleIconImg.status !== Image.Ready
                                            Component.onCompleted: requestPaint()
                                            onPaint: {
                                                var ctx = getContext("2d")
                                                ctx.clearRect(0, 0, width, height)
                                                ctx.strokeStyle = modelData.active ? modelData.accent : "#C3CCDC"
                                                ctx.lineWidth = 1.6
                                                ctx.beginPath(); ctx.arc(8, 8, 5, 0, Math.PI * 2); ctx.stroke()
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.title
                                            color: "#F4F7FB"
                                            font.pixelSize: Theme.fontBody
                                            font.bold: true
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.sub
                                            color: modelData.active ? "#BF6BFF" : "#C3CCDC"
                                            font.pixelSize: Theme.fontCaption
                                        }
                                    }

                                    Rectangle {
                                        width: 40; height: 22; radius: 11
                                        color: modelData.active ? Theme.accent : "#161C30"
                                        border.width: 1
                                        border.color: modelData.active ? Theme.accent : "#26FFFFFF"

                                        Rectangle {
                                            width: 16; height: 16; radius: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: modelData.active ? 20 : 3
                                            color: "#FFFFFF"
                                            Behavior on x { NumberAnimation { duration: 140 } }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: tileMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.key === "wifi") sys.toggleWifi()
                                        else if (modelData.key === "bt") sys.toggleBluetooth()
                                        else if (modelData.key === "air") sys.toggleAirplane()
                                        else sys.toggleDnd()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
