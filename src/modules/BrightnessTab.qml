import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../resources/themes"
import "../components"

Item {
    id: root

    property int brightness: 80
    property int extBrightness: 75
    property string displayTarget: "edp" // "edp" | "hdmi" | "sync"
    property bool restMode: false
    property bool nightOn: false
    property bool nightSchedule: false
    property int kelvin: 4200
    property int extraDim: 0
    property int contrastPct: 100
    property string activePreset: "custom"
    property string refreshHzLabel: ""
    property bool extConnected: false
    property string extOutputName: "HDMI-1"
    property string internalOutputName: ""
    readonly property string displayResolutionEnv: String(Quickshell.env("MINATO_DISPLAY_RESOLUTION") || "").trim()
    readonly property string configuredResolution: /^[0-9]{3,5}x[0-9]{3,5}$/.test(displayResolutionEnv) ? displayResolutionEnv : ""
    property string displayResolution: configuredResolution
    readonly property string internalLabel: internalOutputName.length > 0 ? internalOutputName : "Panel integrado"

    property int savedBrightness: 80
    property int savedKelvin: 4200
    property bool savedNightOn: false
    property int savedExtraDim: 0
    property double lastInputMs: 0

    readonly property int shownBrightness: root.displayTarget === "hdmi" ? root.extBrightness : root.brightness
    readonly property int blueFilterPct: root.nightOn ? Math.max(0, Math.round(((6500 - root.kelvin) / 3800.0) * 78)) : 0

    function markInput() {
        root.lastInputMs = Date.now()
    }

    Process {
        id: brightReader
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "BRI=''; " +
            "if command -v qdbus6 >/dev/null 2>&1; then " +
            "  BC=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightness 2>/dev/null || true); " +
            "  BM=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax 2>/dev/null || true); " +
            "  if [ -n \"$BC\" ] && [ -n \"$BM\" ] && [ \"$BM\" -gt 0 ] 2>/dev/null; then BRI=$(( BC * 100 / BM )); fi; " +
            "fi; " +
            "[ -z \"$BRI\" ] && BRI=$(brightnessctl -c backlight -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "[ -z \"$BRI\" ] && BRI=$(brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "NL=$(kreadconfig6 --file kwinrc --group NightColor --key Active 2>/dev/null || echo false); " +
            "NM=$(kreadconfig6 --file kwinrc --group NightColor --key Mode 2>/dev/null || echo Constant); " +
            "NT=$(kreadconfig6 --file kwinrc --group NightColor --key NightTemperature 2>/dev/null || echo 4200); " +
            "KS=$(kscreen-doctor -o 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g'); " +
            "INT_NAME=$(printf '%s\\n' \"$KS\" | awk '/^Output:/{if($3 ~ /^(eDP|LVDS|DSI)/){print $3; exit}}'); " +
            "MODES=$(printf '%s\\n' \"$KS\" | awk '/^Output:/{cur=($3 ~ /^(eDP|LVDS|DSI)/)} cur && /Modes:/{sub(/^[^:]*:/,\"\"); print; exit}'); " +
            "EXT_LINE=$(printf '%s\\n' \"$KS\" | awk '/Output:/{out=$3} /connected/{if(out ~ /HDMI|DP-/ && out !~ /eDP/) {print out; exit}}'); " +
            "EXT_CONN=0; EXT_NAME='HDMI-1'; " +
            "if [ -n \"$EXT_LINE\" ]; then EXT_CONN=1; EXT_NAME=\"$EXT_LINE\"; " +
            "elif grep -q '^connected' /sys/class/drm/card*-HDMI*/status 2>/dev/null; then EXT_CONN=1; EXT_NAME='HDMI-1'; fi; " +
            "echo \"${BRI:-80}|$NL|$NT|$NM|$EXT_CONN|$EXT_NAME|$INT_NAME|$MODES\""
        ]
        running: false
        stdout: SplitParser {
            onRead: (data) => {
                if ((Date.now() - root.lastInputMs) <= 1800) return
                var parts = data.trim().split("|")
                var val = parseInt(parts[0])
                if (!isNaN(val) && val > 0) {
                    root.brightness = val
                    root.savedBrightness = val
                }
                if (parts.length >= 3) {
                    root.nightOn = (parts[1] === "true")
                    var k = parseInt(parts[2])
                    if (!isNaN(k) && k >= 2500) root.kelvin = k
                }
                if (parts.length >= 4) {
                    root.nightSchedule = (parts[3] === "Times" || parts[3] === "Automatic")
                }
                if (parts.length >= 6) {
                    root.extConnected = (parts[4] === "1")
                    if (parts[5] && parts[5].length > 0) root.extOutputName = parts[5]
                }
                if (parts.length >= 8)
                    root.applyInternalModes(parts[6], parts[7])
            }
        }
    }

    Timer {
        interval: 2500
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!brightReader.running)
                brightReader.running = true
        }
    }

    // Resolución y Hz actuales de la salida interna según kscreen-doctor
    // (modo marcado con *); sin detección se conserva el respaldo de
    // MINATO_DISPLAY_RESOLUTION y no se inventa ninguna cifra.
    function applyInternalModes(outputName, modesLine) {
        if (outputName && outputName.length > 0)
            root.internalOutputName = outputName
        var tokens = String(modesLine || "").trim().split(/\s+/)
        for (var i = 0; i < tokens.length; i++) {
            var m = tokens[i].match(/([0-9]+x[0-9]+)@([0-9]+(?:\.[0-9]+)?)(.*)$/)
            if (m && m[3].indexOf("*") >= 0) {
                root.displayResolution = m[1]
                var hz = Math.round(parseFloat(m[2]))
                root.refreshHzLabel = hz > 0 ? (hz + "Hz") : ""
                return
            }
        }
        if (root.configuredResolution.length > 0)
            root.displayResolution = root.configuredResolution
    }

    function applyExternalBrightness(clamped) {
        var effectiveExt = Math.max(2, Math.round(clamped * (1 - root.extraDim * 0.008)))
        var safeOut = root.extOutputName.replace(/[^A-Za-z0-9._-]/g, "")
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; PCT=\"$1\"; OUT=\"$2\"; " +
            "if command -v kscreen-doctor >/dev/null 2>&1; then " +
            "  kscreen-doctor \"output.$OUT.brightness.$PCT\" >/dev/null 2>&1 || kscreen-doctor \"output.HDMI-1.brightness.$PCT\" >/dev/null 2>&1 || kscreen-doctor \"output.HDMI-A-1.brightness.$PCT\" >/dev/null 2>&1 || true; " +
            "fi; " +
            "if command -v qdbus6 >/dev/null 2>&1; then " +
            "  for D in $(qdbus6 org.kde.ScreenBrightness 2>/dev/null | grep -E '/display[0-9]+' || true); do " +
            "    LBL=$(qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.Label 2>/dev/null || true); " +
            "    IS_INT=$(qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.IsInternal 2>/dev/null || echo true); " +
            "    if [ \"$IS_INT\" = \"false\" ] || printf '%s' \"$LBL\" | grep -qiE 'HDMI|DP'; then " +
            "      MAXD=$(qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.MaxBrightness 2>/dev/null || echo 100); " +
            "      VALD=$(( MAXD * PCT / 100 )); " +
            "      qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.SetBrightness \"$VALD\" 0 >/dev/null 2>&1 || true; " +
            "    fi; " +
            "  done; " +
            "fi; " +
            "if command -v ddcutil >/dev/null 2>&1; then ddcutil setvcp 10 \"$PCT\" --noverify >/dev/null 2>&1 || true; fi",
            "_", String(effectiveExt), safeOut
        ])
    }

    function applyContrast(pct) {
        root.markInput()
        var c = Math.max(85, Math.min(115, Math.round(pct)))
        root.contrastPct = c
        var vcpContrast = Math.max(20, Math.min(100, Math.round(50 + (c - 100) * 2)))
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v ddcutil >/dev/null 2>&1; then ddcutil setvcp 12 \"$1\" --noverify >/dev/null 2>&1 || true; fi",
            "_", String(vcpContrast)
        ])
    }

    function applyHardwareBrightness(pct) {
        root.markInput()
        var clamped = Math.max(2, Math.min(100, Math.round(pct)))
        if (root.displayTarget === "hdmi") {
            root.extBrightness = clamped
            brightArc.requestPaint()
            root.applyExternalBrightness(clamped)
            return
        }
        if (root.displayTarget === "sync") {
            root.brightness = clamped
            root.extBrightness = clamped
            root.applyExternalBrightness(clamped)
        } else {
            root.brightness = clamped
        }
        brightArc.requestPaint()
        var effective = Math.max(2, Math.round(clamped * (1 - root.extraDim * 0.008)))
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; PCT=\"$1\"; " +
            "if command -v qdbus6 >/dev/null 2>&1 && MAX=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax 2>/dev/null) && [ -n \"$MAX\" ] && [ \"$MAX\" -gt 0 ] 2>/dev/null; then " +
            "  VAL=$(( MAX * PCT / 100 )); " +
            "  qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.setBrightness \"$VAL\" >/dev/null 2>&1 || true; " +
            "fi; " +
            "brightnessctl -c backlight set \"${PCT}%\" >/dev/null 2>&1 || brightnessctl set \"${PCT}%\" >/dev/null 2>&1 || true",
            "_", String(effective)
        ])
    }

    function applyNightLight(enabled, tempK, useSchedule) {
        root.markInput()
        root.nightOn = enabled
        root.kelvin = Math.max(2700, Math.min(6500, Math.round(tempK)))
        if (useSchedule !== undefined) root.nightSchedule = useSchedule
        var modeStr = root.nightSchedule ? "Times" : "Constant"
        Quickshell.execDetached([
            "sh", "-c",
            "kwriteconfig6 --file kwinrc --group NightColor --key Active \"$1\" && " +
            "kwriteconfig6 --file kwinrc --group NightColor --key Mode \"$2\" && " +
            "kwriteconfig6 --file kwinrc --group NightColor --key NightTemperature \"$3\" && " +
            "qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true",
            "_", (enabled ? "true" : "false"), modeStr, String(root.kelvin)
        ])
    }

    function toggleRestMode() {
        root.restMode = !root.restMode
        if (root.restMode) {
            root.savedBrightness = root.brightness
            root.savedKelvin = root.kelvin
            root.savedNightOn = root.nightOn
            root.savedExtraDim = root.extraDim
            root.activePreset = "night"
            root.extraDim = 15
            root.applyHardwareBrightness(20)
            root.applyNightLight(true, 3500)
        } else {
            root.activePreset = "custom"
            root.extraDim = root.savedExtraDim
            root.applyHardwareBrightness(root.savedBrightness)
            root.applyNightLight(root.savedNightOn, root.savedKelvin)
        }
    }

    function applyPreset(name) {
        root.activePreset = name
        if (name === "study") {
            root.restMode = false
            root.extraDim = 0
            root.applyHardwareBrightness(88)
            root.applyNightLight(false, 6000)
        } else if (name === "reading") {
            root.restMode = false
            root.extraDim = 0
            root.applyHardwareBrightness(56)
            root.applyNightLight(true, 4100)
        } else if (name === "cinema") {
            root.restMode = false
            root.extraDim = 10
            root.applyHardwareBrightness(42)
            root.applyNightLight(false, 5200)
        } else if (name === "night") {
            root.restMode = true
            root.extraDim = 18
            root.applyHardwareBrightness(20)
            root.applyNightLight(true, 3200)
        }
    }

    function resetDisplay() {
        root.restMode = false
        root.activePreset = "custom"
        root.extraDim = 0
        root.contrastPct = 100
        root.nightSchedule = false
        root.applyHardwareBrightness(80)
        root.applyNightLight(false, 4200, false)
    }

    onBrightnessChanged: brightArc.requestPaint()
    onExtBrightnessChanged: brightArc.requestPaint()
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
                Layout.preferredHeight: 38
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
                                    onClicked: root.applyPreset(modelData.id)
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
                                root.applyHardwareBrightness(root.shownBrightness + step)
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
                                            ? ("Monitor externo " + root.extOutputName + (root.extConnected ? " · Conectado" : " · Sin monitor conectado"))
                                            : (root.displayTarget === "sync"
                                                ? ("Sincronizando " + root.internalLabel + " y " + root.extOutputName)
                                                : ("Panel integrado" + (root.internalOutputName.length > 0 ? " " + root.internalOutputName : "")))
                                        color: (root.displayTarget === "hdmi" && !root.extConnected) ? "#FFCE3A" : "#C3CCDC"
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
                                        root.applyHardwareBrightness(pct)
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
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.activePreset = "custom"; root.applyHardwareBrightness(root.shownBrightness - 10) } }
                                }
                                Repeater {
                                    model: [25, 50, 75]
                                    delegate: Rectangle {
                                        required property int modelData
                                        Layout.fillWidth: true; Layout.preferredHeight: 28; implicitHeight: 28; radius: 8
                                        color: root.shownBrightness === modelData ? "#30BF6BFF" : "#550F1424"
                                        border.width: 1; border.color: root.shownBrightness === modelData ? "#88BF6BFF" : "#382E9BFF"
                                        Text { anchors.centerIn: parent; text: modelData + "%"; color: root.shownBrightness === modelData ? "#FFFFFF" : "#C3CCDC"; font.pixelSize: 11; font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.activePreset = "custom"; root.applyHardwareBrightness(modelData) } }
                                    }
                                }
                                Rectangle {
                                    Layout.fillWidth: true; Layout.preferredHeight: 28; implicitHeight: 28; radius: 8
                                    color: "#660F1424"; border.width: 1; border.color: "#402E9BFF"
                                    Text { anchors.centerIn: parent; text: "+10%"; color: "#2E9BFF"; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.activePreset = "custom"; root.applyHardwareBrightness(root.shownBrightness + 10) } }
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
                                    Text { text: root.extraDim + "%"; color: Theme.accentElectric; font.pixelSize: 11; font.bold: true }
                                }
                                Item {
                                    Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width; height: 5; radius: 3; color: "#161C30"
                                        Rectangle {
                                            width: Math.max(4, parent.width * (root.extraDim / 50.0))
                                            height: parent.height; radius: 3; color: "#00E5FF"
                                        }
                                    }
                                    Rectangle {
                                        width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                        x: Math.max(0, Math.min(parent.width - 12, parent.width * (root.extraDim / 50.0) - 6))
                                        color: "#FFFFFF"; border.width: 2; border.color: "#00E5FF"
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onPressed: (m) => {
                                            root.extraDim = Math.max(0, Math.min(50, Math.round((m.x / width) * 50)))
                                            root.applyHardwareBrightness(root.brightness)
                                        }
                                        onPositionChanged: (m) => {
                                            if (pressed) {
                                                root.extraDim = Math.max(0, Math.min(50, Math.round((m.x / width) * 50)))
                                                root.applyHardwareBrightness(root.brightness)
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
                                    Text { text: root.contrastPct + "%"; color: Theme.accentElectric; font.pixelSize: 11; font.bold: true }
                                }
                                Item {
                                    Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: parent.width; height: 5; radius: 3; color: "#161C30"
                                        Rectangle {
                                            width: Math.max(4, parent.width * ((root.contrastPct - 85) / 30.0))
                                            height: parent.height; radius: 3; color: Theme.accentElectric
                                        }
                                    }
                                    Rectangle {
                                        width: 12; height: 12; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                        x: Math.max(0, Math.min(parent.width - 12, parent.width * ((root.contrastPct - 85) / 30.0) - 6))
                                        color: "#FFFFFF"; border.width: 2; border.color: Theme.accentElectric
                                    }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onPressed: (m) => root.applyContrast(85 + (m.x / width) * 30)
                                        onPositionChanged: (m) => { if (pressed) root.applyContrast(85 + (m.x / width) * 30) }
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
                                color: root.restMode ? "#BF6BFF" : "#161C30"
                                border.width: 1; border.color: root.restMode ? "#BF6BFF" : "#26FFFFFF"
                                Rectangle {
                                    width: 17; height: 17; radius: 9
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.restMode ? 23 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleRestMode() }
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
                                        text: root.nightOn ? ("Filtro de luz azul al " + root.blueFilterPct + "%") : "Reduce la fatiga visual de noche"
                                        color: root.nightOn ? "#BF6BFF" : "#C3CCDC"
                                        font.pixelSize: 10
                                    }
                                }
                                Rectangle {
                                    width: 44; height: 23; radius: 12
                                    color: root.nightOn ? "#BF6BFF" : "#161C30"
                                    border.width: 1; border.color: root.nightOn ? "#FFFFFF" : "#26FFFFFF"
                                    Rectangle {
                                        width: 17; height: 17; radius: 9
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: root.nightOn ? 23 : 3
                                        color: "#FFFFFF"
                                        Behavior on x { NumberAnimation { duration: 140 } }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.applyNightLight(!root.nightOn, root.kelvin) }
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
                                    color: root.nightSchedule ? "#28BF6BFF" : "#440F1424"
                                    border.width: 1
                                    border.color: root.nightSchedule ? "#77BF6BFF" : "#402E9BFF"
                                    Text {
                                        anchors.centerIn: parent
                                        text: root.nightSchedule ? "Programado" : "Manual"
                                        color: root.nightSchedule ? "#BF6BFF" : "#8B96AC"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.applyNightLight(root.nightOn, root.kelvin, !root.nightSchedule)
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
                                Text { text: root.kelvin + "K"; color: Theme.accentElectric; font.pixelSize: 13; font.bold: true }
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
                                    x: Math.max(0, Math.min(parent.width - 17, parent.width * ((root.kelvin - 2700) / 3800.0) - 8))
                                    color: "#FFFFFF"
                                    border.width: 2; border.color: Theme.bgDeep
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => {
                                        var k = Math.round(2700 + Math.max(0, Math.min(1, m.x / width)) * 3800)
                                        root.applyNightLight(true, k)
                                    }
                                    onPositionChanged: (m) => {
                                        if (pressed) {
                                            var k = Math.round(2700 + Math.max(0, Math.min(1, m.x / width)) * 3800)
                                            root.applyNightLight(true, k)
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
                            text: root.internalLabel + " (" + root.brightness + "%) · " + (root.extConnected ? root.extOutputName : "Monitor externo") + " (" + root.extBrightness + "%)" + (root.extConnected ? " · Conectado" : "")
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (root.displayResolution.length > 0 ? root.displayResolution.replace("x", "×") : "Panel integrado") + (root.refreshHzLabel.length > 0 ? " · " + root.refreshHzLabel : "") + " · " + (root.nightOn ? (root.kelvin + "K activo") : "Tono estándar")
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
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.resetDisplay() }
                    }
                }
            }
        }
    }
}
