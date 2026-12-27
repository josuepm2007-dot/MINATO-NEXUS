import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../resources/themes"
import "../components"

Item {
    id: root

    // Tailored for XTRATECH XT-N15I312-GR (i3-1215U · BOE 3550 60/48Hz · Kubuntu Plasma 6 Wayland)
    property string energyProfile: "balanced"
    property int refreshRateHz: 60
    property string edpOutput: "eDP-1"
    property string freeDiskLabel: "32 GB libres"
    property int kbdLevel: 1 // 0 = Off, 1 = 50%, 2 = 100%
    property bool hasKbdBacklight: false
    property bool touchpadEnabled: true
    property bool touchpadTap: true
    property string touchpadPath: ""
    property bool caffeineOn: false
    property bool darkMode: true
    property bool dockAutoHide: false
    property bool dashboardPinned: false
    property string selectedWall: "wp_azul.jpg"
    property string statusHint: ""

    signal dockAutoHideToggled(bool enabled)
    signal dashboardPinnedToggled(bool pinned)

    Process {
        id: caffeineInhibitor
        command: [
            "systemd-inhibit",
            "--what=idle:sleep:handle-lid-switch",
            "--who=MINATO-Shell",
            "--why=Modo Cafeína activo",
            "sleep",
            "infinity"
        ]
        running: root.caffeineOn
    }

    Process {
        id: actionRunner
        running: false
        onExited: stateReader.running = true
    }

    Process {
        id: detachedLauncher
        running: false
    }

    Process {
        id: stateReader
        command: [
            "sh", "-c",
            "PWR=$(powerprofilesctl get 2>/dev/null || echo balanced); " +
            "KS=$(kscreen-doctor -o 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g'); " +
            "EDP=$(echo \"$KS\" | grep -oE 'eDP-[0-9]+' | head -n1); [ -z \"$EDP\" ] && EDP='eDP-1'; " +
            "HZ=60; echo \"$KS\" | grep -qE '1920x1080@48[^*]*\\*' && HZ=48; " +
            "FREE=$(df -BG --output=avail / 2>/dev/null | tail -n1 | tr -dc '0-9'); [ -z \"$FREE\" ] && FREE='32'; " +
            "KBD=$(brightnessctl -d '*kbd_backlight*' -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "if [ -n \"$KBD\" ]; then KBDSUP=1; else KBD=0; KBDSUP=0; fi; " +
            "TPATH=$(for p in $(qdbus6 org.kde.KWin 2>/dev/null | grep '/org/kde/KWin/InputDevice/event'); do " +
            "  ISTP=$(qdbus6 org.kde.KWin \"$p\" org.kde.KWin.InputDevice.touchpad 2>/dev/null); " +
            "  if [ \"$ISTP\" = \"true\" ]; then echo \"$p\"; break; fi; " +
            "done); " +
            "if [ -n \"$TPATH\" ]; then " +
            "  TPEN=$(qdbus6 org.kde.KWin \"$TPATH\" org.kde.KWin.InputDevice.enabled 2>/dev/null || echo true); " +
            "  TPTAP=$(qdbus6 org.kde.KWin \"$TPATH\" org.kde.KWin.InputDevice.tapToClick 2>/dev/null || echo true); " +
            "else TPEN=true; TPTAP=true; fi; " +
            "SCHEME=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2>/dev/null); " +
            "DARK=1; echo \"$SCHEME\" | grep -qi 'light' && DARK=0; " +
            "DOCKHIDE=0; [ -f \"$HOME/.config/minato-dock-autohide\" ] && DOCKHIDE=1; " +
            "PINNED=0; [ -f \"$HOME/.config/minato-panel-pinned\" ] && PINNED=1; " +
            "echo \"$PWR|$EDP|$HZ|$FREE|$KBDSUP|$KBD|$TPATH|$TPEN|$TPTAP|$DARK|$DOCKHIDE|$PINNED\""
        ]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                var p = line.trim().split("|")
                if (p.length < 10) return
                if (p[0]) root.energyProfile = p[0]
                if (p[1]) root.edpOutput = p[1]
                root.refreshRateHz = (parseInt(p[2]) === 48) ? 48 : 60
                root.freeDiskLabel = (p[3] || "32") + " GB libres"
                root.hasKbdBacklight = (p[4] === "1")
                var kbdPct = parseInt(p[5]) || 0
                root.kbdLevel = kbdPct === 0 ? 0 : (kbdPct <= 60 ? 1 : 2)
                root.touchpadPath = p[6] || ""
                root.touchpadEnabled = (p[7] !== "false")
                root.touchpadTap = (p[8] !== "false")
                root.darkMode = (p[9] !== "0")
                if (p.length >= 12) {
                    var nextHide = (p[10] === "1")
                    var nextPin = (p[11] === "1")
                    if (root.dockAutoHide !== nextHide) {
                        root.dockAutoHide = nextHide
                        root.dockAutoHideToggled(nextHide)
                    }
                    if (root.dashboardPinned !== nextPin) {
                        root.dashboardPinned = nextPin
                        root.dashboardPinnedToggled(nextPin)
                    }
                }
            }
        }
    }

    Timer {
        interval: 4000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: stateReader.running = true
    }

    function setEnergyProfile(profile) {
        root.energyProfile = profile
        actionRunner.command = ["powerprofilesctl", "set", profile]
        actionRunner.running = true
    }

    function setRefreshRate(hz) {
        root.refreshRateHz = hz
        var outName = root.edpOutput || "eDP-1"
        actionRunner.command = [
            "sh", "-c",
            "kscreen-doctor \"output.$1.mode.1920x1080@$2\" 2>/dev/null || true",
            "_", String(outName), String(hz)
        ]
        actionRunner.running = true
        root.statusHint = "Panel BOE ajustado a " + hz + " Hz"
    }

    function setKbdBacklight(level) {
        if (!root.hasKbdBacklight) {
            root.statusHint = "Tu XTRATECH controla la luz con tecla Fn"
            return
        }
        root.kbdLevel = level
        var pct = level === 0 ? "0" : (level === 1 ? "50%" : "100%")
        actionRunner.command = [
            "sh", "-c",
            "brightnessctl -d '*kbd_backlight*' set \"$1\" 2>/dev/null || true",
            "_", pct
        ]
        actionRunner.running = true
    }

    function toggleTouchpad() {
        var next = !root.touchpadEnabled
        root.touchpadEnabled = next
        if (root.touchpadPath) {
            actionRunner.command = [
                "qdbus6", "org.kde.KWin", root.touchpadPath,
                "org.freedesktop.DBus.Properties.Set", "org.kde.KWin.InputDevice", "enabled",
                next ? "true" : "false"
            ]
            actionRunner.running = true
        }
    }

    function toggleTouchpadTap() {
        if (!root.touchpadEnabled) return
        var next = !root.touchpadTap
        root.touchpadTap = next
        if (root.touchpadPath) {
            actionRunner.command = [
                "qdbus6", "org.kde.KWin", root.touchpadPath,
                "org.freedesktop.DBus.Properties.Set", "org.kde.KWin.InputDevice", "tapToClick",
                next ? "true" : "false"
            ]
            actionRunner.running = true
        }
    }

    function toggleTheme() {
        var nextDark = !root.darkMode
        root.darkMode = nextDark
        var scheme = nextDark ? "BreezeDark" : "BreezeLight"
        actionRunner.command = [
            "sh", "-c",
            "plasma-apply-colorscheme \"$1\" 2>/dev/null || true",
            "_", scheme
        ]
        actionRunner.running = true
    }

    function applyWallpaperFile(fileName) {
        root.selectedWall = fileName
        var wallDir = Qt.resolvedUrl("../../resources/wallpapers").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
        actionRunner.command = [
            "sh", "-c",
            "for D in \"$1\" \"$HOME/Desktop/MINATO/resources/wallpapers\" \"$HOME/.config/quickshell/MINATO/resources/wallpapers\"; do " +
            "  if [ -f \"$D/$2\" ]; then plasma-apply-wallpaperimage \"$D/$2\" 2>/dev/null || true; break; fi; " +
            "done",
            "_", wallDir, String(fileName || "")
        ]
        actionRunner.running = true
        root.statusHint = "Fondo aplicado: " + fileName
    }

    function setDockAutoHide(enabled) {
        root.dockAutoHide = enabled
        Quickshell.execDetached([
            "sh", "-c",
            enabled
                ? "mkdir -p \"$HOME/.config\" && touch \"$HOME/.config/minato-dock-autohide\""
                : "rm -f \"$HOME/.config/minato-dock-autohide\""
        ])
        root.dockAutoHideToggled(enabled)
        root.statusHint = enabled ? "Auto-ocultar Dock activado" : "Auto-ocultar Dock desactivado"
    }

    function setDashboardPinned(pinned) {
        root.dashboardPinned = pinned
        Quickshell.execDetached([
            "sh", "-c",
            pinned
                ? "mkdir -p \"$HOME/.config\" && touch \"$HOME/.config/minato-panel-pinned\""
                : "rm -f \"$HOME/.config/minato-panel-pinned\""
        ])
        root.dashboardPinnedToggled(pinned)
        root.statusHint = pinned ? "Panel fijado en pantalla" : "Panel con cierre automático"
    }

    function cleanUserCache() {
        actionRunner.command = [
            "sh", "-c",
            "rm -rf \"$HOME/.cache/thumbnails\"/* \"$HOME/.local/share/Trash/files\"/* \"$HOME/.local/share/Trash/info\"/* 2>/dev/null || true"
        ]
        actionRunner.running = true
        root.statusHint = "Miniaturas y papelera limpiadas"
    }

    function suspendLaptop() {
        detachedLauncher.command = ["systemctl", "suspend"]
        detachedLauncher.running = true
    }

    function reloadShell() {
        detachedLauncher.command = ["systemctl", "--user", "restart", "minato-shell.service"]
        detachedLauncher.running = true
    }

    function launchApp(cmd) {
        detachedLauncher.command = [
            "sh", "-c",
            "command -v \"$1\" >/dev/null 2>&1 && nohup \"$1\" >/dev/null 2>&1 &",
            "_", String(cmd || "")
        ]
        detachedLauncher.running = true
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: "transparent"
        border.width: 0

        Image {
            anchors.fill: parent
            source: Theme.bgSettings
            fillMode: Image.PreserveAspectCrop
            opacity: Theme.moduleBgOpacity
        }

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
            anchors.margins: 11
            spacing: 10

            // Left Column: Energía + Hardware XTRATECH
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 8

                // Card 1: Energía y Panel BOE
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumHeight: 158
                    Layout.preferredHeight: 158
                    Layout.maximumHeight: 158
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage { source: Quickshell.iconPath("preferences-system-power-management"); implicitSize: 16 }
                            Text { text: "Energía y Panel BOE"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: "i3-1215U · 57 Wh"; color: Theme.textMuted; font.pixelSize: 10 }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    { key: "performance", label: "Rendimiento", hint: "Máximo i3" },
                                    { key: "balanced", label: "Equilibrado", hint: "Diario" },
                                    { key: "power-saver", label: "Ahorro", hint: "Batería" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 46
                                    implicitHeight: 46
                                    radius: 10
                                    color: root.energyProfile === modelData.key ? "#30BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: root.energyProfile === modelData.key ? "#77BF6BFF" : "#402E9BFF"
                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: Theme.textPrimary; font.pixelSize: 11; font.bold: true }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.hint; color: root.energyProfile === modelData.key ? Theme.accent : Theme.textMuted; font.pixelSize: 9 }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setEnergyProfile(modelData.key) }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            IconImage { source: Quickshell.iconPath("video-display"); implicitSize: 16; Layout.alignment: Qt.AlignVCenter }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Frecuencia 1080p (" + root.edpOutput + ")"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.refreshRateHz === 60 ? "60 Hz · Fluidez estándar" : "48 Hz · Ahorro batería"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Repeater {
                                model: [60, 48]
                                delegate: Rectangle {
                                    required property int modelData
                                    Layout.preferredWidth: 50
                                    Layout.preferredHeight: 26
                                    Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                    implicitWidth: 50
                                    implicitHeight: 26
                                    radius: 8
                                    color: root.refreshRateHz === modelData ? "#28BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: root.refreshRateHz === modelData ? "#77BF6BFF" : "#402E9BFF"
                                    Text { anchors.centerIn: parent; text: modelData + " Hz"; color: Theme.textPrimary; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setRefreshRate(modelData) }
                                }
                            }
                        }
                    }
                }

                // Card 2: Hardware XTRATECH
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
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage { source: Quickshell.iconPath("input-keyboard"); implicitSize: 16 }
                            Text { text: "Hardware XTRATECH"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: root.hasKbdBacklight ? "LED detectado" : "Tecla Fn"; color: Theme.accentBlue; font.pixelSize: 10 }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            opacity: root.hasKbdBacklight ? 1.0 : 0.45
                            Repeater {
                                model: [
                                    { lvl: 0, label: "Apagado" },
                                    { lvl: 1, label: "50%" },
                                    { lvl: 2, label: "100%" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    implicitHeight: 28
                                    radius: 8
                                    color: root.kbdLevel === modelData.lvl ? "#28BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: root.kbdLevel === modelData.lvl ? "#77BF6BFF" : "#402E9BFF"
                                    Text { anchors.centerIn: parent; text: modelData.label; color: Theme.textPrimary; font.pixelSize: 11; font.bold: root.kbdLevel === modelData.lvl }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setKbdBacklight(modelData.lvl) }
                                }
                            }
                        }

                        // Touchpad Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            IconImage { source: Quickshell.iconPath("input-touchpad"); implicitSize: 18; Layout.alignment: Qt.AlignVCenter }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Touchpad integrado"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.touchpadEnabled ? "Activo en KWin Wayland" : "Desactivado"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: root.touchpadEnabled ? Theme.accent : "#161C30"
                                border.width: 1; border.color: root.touchpadEnabled ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.touchpadEnabled ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleTouchpad() }
                            }
                        }

                        // Tap-to-Click Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            opacity: root.touchpadEnabled ? 1.0 : 0.45
                            IconImage { source: Quickshell.iconPath("input-mouse"); implicitSize: 18; Layout.alignment: Qt.AlignVCenter }
                            Text { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; elide: Text.ElideRight; text: "Tocar para hacer clic (Tap)"; color: Theme.textPrimary; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: (root.touchpadEnabled && root.touchpadTap) ? Theme.accent : "#161C30"
                                border.width: 1; border.color: (root.touchpadEnabled && root.touchpadTap) ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: (root.touchpadEnabled && root.touchpadTap) ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleTouchpadTap() }
                            }
                        }

                        // Modo Cafeína Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            IconImage { source: Quickshell.iconPath("preferences-desktop-screensaver"); implicitSize: 18; Layout.alignment: Qt.AlignVCenter }
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Modo Cafeína"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.caffeineOn ? "Evitando suspensión (systemd-inhibit)" : "Suspensión automática normal"; color: root.caffeineOn ? Theme.success : Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: root.caffeineOn ? Theme.accent : "#161C30"
                                border.width: 1; border.color: root.caffeineOn ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.caffeineOn ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.caffeineOn = !root.caffeineOn }
                            }
                        }
                    }
                }
            }

            // Right Column: Personalización MINATO + Mantenimiento Kubuntu
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 8

                // Card 3: Apariencia + Miniaturas de Fondo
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
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage { source: Quickshell.iconPath("preferences-desktop-theme"); implicitSize: 16 }
                            Text { text: "Personalización MINATO"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: 78; height: 26; radius: 8
                                color: "#660F1424"
                                border.width: 1; border.color: "#24FFFFFF"
                                Text { anchors.centerIn: parent; text: root.darkMode ? "Oscuro" : "Claro"; color: Theme.textPrimary; font.pixelSize: 11; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleTheme() }
                            }
                        }

                        // Scrollable 3-column Wallpaper Grid (all 11 user wallpapers)
                        GridView {
                            id: wallGrid
                            Layout.fillWidth: true
                            Layout.preferredHeight: 96
                            implicitHeight: 96
                            clip: true
                            cellWidth: Math.max(64, Math.floor((width + 6) / 3))
                            cellHeight: 48
                            boundsBehavior: Flickable.StopAtBounds

                            model: [
                                { file: "wp_azul.jpg", name: "Azul Koi" },
                                { file: "wp_luna_roja.jpg", name: "Luna Roja" },
                                { file: "wp_sakura.jpg", name: "Sakura" },
                                { file: "wp_lluvia.jpg", name: "Calle Lluvia" },
                                { file: "wp_torii.jpg", name: "Torii Ocaso" },
                                { file: "wp_cyber.jpg", name: "Neón Oscuro" },
                                { file: "wp_estacion.jpg", name: "Estación Pixel" },
                                { file: "wp_paraguas.jpg", name: "Shibuya" },
                                { file: "wp_ramen.jpg", name: "Local Pixel" },
                                { file: "wp_fuji.jpg", name: "Fuji Nieve" },
                                { file: "wp_pueblo.jpg", name: "Día Japón" }
                            ]

                            delegate: Item {
                                required property var modelData
                                width: wallGrid.cellWidth
                                height: wallGrid.cellHeight

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.rightMargin: 6
                                    anchors.bottomMargin: 6
                                    radius: 9
                                    clip: true
                                    border.width: root.selectedWall === modelData.file ? 2 : 1
                                    border.color: root.selectedWall === modelData.file ? Theme.accent : Qt.rgba(1, 1, 1, 0.22)

                                    Image {
                                        anchors.fill: parent
                                        source: Qt.resolvedUrl("../../resources/wallpapers/" + modelData.file)
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "transparent" }
                                            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.76) }
                                        }
                                    }
                                    Text {
                                        anchors.bottom: parent.bottom
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.margins: 5
                                        elide: Text.ElideRight
                                        text: modelData.name
                                        color: "#FFFFFF"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.applyWallpaperFile(modelData.file)
                                    }
                                }
                            }
                        }

                        // Auto-ocultar Dock Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Auto-ocultar Dock"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Mostrar Dock solo al bajar puntero"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: root.dockAutoHide ? Theme.accent : "#161C30"
                                border.width: 1; border.color: root.dockAutoHide ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.dockAutoHide ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setDockAutoHide(!root.dockAutoHide)
                                }
                            }
                        }

                        // Mantener panel fijo Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Mantener panel fijo"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "No cerrar al mover el puntero fuera"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: root.dashboardPinned ? Theme.accent : "#161C30"
                                border.width: 1; border.color: root.dashboardPinned ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.dashboardPinned ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setDashboardPinned(!root.dashboardPinned)
                                }
                            }
                        }

                        Text {
                            visible: root.statusHint.length > 0
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.statusHint
                            color: Theme.accentBlue
                            font.pixelSize: 10
                        }
                    }
                }

                // Card 4: Mantenimiento Kubuntu
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumHeight: 138
                    Layout.preferredHeight: 138
                    Layout.maximumHeight: 138
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage { source: Quickshell.iconPath("preferences-system"); implicitSize: 16 }
                            Text { text: "Mantenimiento Kubuntu"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { Layout.maximumWidth: 180; elide: Text.ElideRight; text: root.freeDiskLabel; color: Theme.success; font.pixelSize: 11; font.bold: true }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Repeater {
                                model: [
                                    { key: "suspend", label: "Suspender", icon: "system-suspend", col: "#2E9BFF" },
                                    { key: "reload", label: "Recargar", icon: "view-refresh", col: "#C3CCDC" },
                                    { key: "clean", label: "Limpiar", icon: "edit-clear", col: "#2E9BFF" },
                                    { key: "info", label: "Info PC", icon: "dialog-information", col: "#2E9BFF" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 38
                                    implicitHeight: 38
                                    radius: 10
                                    color: "#660F1424"
                                    border.width: 1
                                    border.color: "#402E9BFF"
                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        IconImage { anchors.horizontalCenter: parent.horizontalCenter; source: Quickshell.iconPath(modelData.icon); implicitSize: 14 }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: modelData.col; font.pixelSize: 10; font.bold: true }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.key === "suspend") root.suspendLaptop()
                                            else if (modelData.key === "reload") root.reloadShell()
                                            else if (modelData.key === "clean") root.cleanUserCache()
                                            else root.launchApp("kinfocenter")
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            implicitHeight: 36
                            radius: 11
                            border.width: 1
                            border.color: "#38FFFFFF"
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: "#BF6BFF" }
                                GradientStop { position: 1.0; color: "#00E5FF" }
                            }
                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                IconImage { source: Quickshell.iconPath("preferences-system"); implicitSize: 15; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Configuración completa de KDE"; color: "#FFFFFF"; font.pixelSize: 12; font.bold: true; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.launchApp("systemsettings")
                            }
                        }
                    }
                }
            }
        }
    }
}
