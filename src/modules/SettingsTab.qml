import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../resources/themes"
import "../components"
import "../services"

Item {
    id: root

    // Selección visual de la pestaña; el estado/acciones de sistema viven en cfg.
    property string selectedWall: "wp_azul.jpg"

    signal dockAutoHideToggled(bool enabled)
    signal dashboardPinnedToggled(bool pinned)

    SettingsService {
        id: cfg
        active: root.visible
        onDockAutoHideRead: (enabled) => root.dockAutoHideToggled(enabled)
        onDashboardPinnedRead: (pinned) => root.dashboardPinnedToggled(pinned)
    }

    // Estado leído por cfg, expuesto con el mismo nombre que ligaba
    // MainDashboard (dockAutoHide/dashboardPinned) antes de la extracción.
    property alias dockAutoHide: cfg.dockAutoHide
    property alias barAutoHide: cfg.barAutoHide
    property alias dashboardPinned: cfg.dashboardPinned
    property alias osdEnabled: cfg.osdEnabled
    property alias clipboardHistoryEnabled: cfg.clipboardHistoryEnabled

    // La selección se marca aquí y el comando lo ejecuta cfg, en ese orden.
    function applyWallpaperFile(fileName) {
        root.selectedWall = fileName
        cfg.applyWallpaperFile(fileName)
    }

    // Escritura en cfg; la señal y el hint salen de la pestaña, en el orden
    // original (estado -> escritura -> señal -> hint).
    function setDockAutoHide(enabled) {
        cfg.setDockAutoHide(enabled)
        root.dockAutoHideToggled(enabled)
        cfg.statusHint = enabled ? "Auto-ocultar Dock activado" : "Auto-ocultar Dock desactivado"
    }

    function setBarAutoHide(enabled) {
        cfg.setBarAutoHide(enabled)
        cfg.statusHint = enabled ? "Auto-ocultar barra superior activado" : "Auto-ocultar barra superior desactivado"
    }

    function setOsdEnabled(enabled) {
        cfg.setOsdEnabled(enabled)
        cfg.statusHint = enabled
            ? "OSD de MINATO activado (apaga el de Plasma para no duplicar)"
            : "OSD de MINATO apagado"
    }

    function setClipboardHistoryEnabled(enabled) {
        cfg.setClipboardHistoryEnabled(enabled)
        cfg.statusHint = enabled
            ? "Historial del portapapeles activado (solo en este equipo)"
            : "Historial del portapapeles apagado"
    }

    function setDashboardPinned(pinned) {
        cfg.setDashboardPinned(pinned)
        root.dashboardPinnedToggled(pinned)
        cfg.statusHint = pinned ? "Panel fijado en pantalla" : "Panel con cierre automático"
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: "transparent"
        border.width: 0

        // Fondo general del módulo (estilo en tokens.json:
        // gradient por defecto; ver ModuleBackground.qml).
        ModuleBackground {
            anchors.fill: parent
            imageSource: Theme.bgSettings
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 10

            // Left Column: Energía y pantalla + Hardware
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: 8

                // Card 1: Energía y pantalla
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
                            Text { text: "Energía y pantalla"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: cfg.displayResolution.length > 0 ? (cfg.displayResolution.replace("x", "×") + (cfg.edpOutput.length > 0 ? " · " + cfg.edpOutput : "")) : "Panel interno"; color: Theme.textMuted; font.pixelSize: 10 }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    { key: "performance", label: "Rendimiento", hint: "Máximo" },
                                    { key: "balanced", label: "Equilibrado", hint: "Diario" },
                                    { key: "power-saver", label: "Ahorro", hint: "Batería" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 46
                                    implicitHeight: 46
                                    radius: 10
                                    color: cfg.energyProfile === modelData.key ? "#30BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: cfg.energyProfile === modelData.key ? "#77BF6BFF" : "#402E9BFF"
                                    Column {
                                        anchors.centerIn: parent
                                        spacing: 1
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.label; color: Theme.textPrimary; font.pixelSize: 11; font.bold: true }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.hint; color: cfg.energyProfile === modelData.key ? Theme.accent : Theme.textMuted; font.pixelSize: 9 }
                                    }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.setEnergyProfile(modelData.key) }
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
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Frecuencia de pantalla" + (cfg.edpOutput.length > 0 ? " (" + cfg.edpOutput + ")" : ""); color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: cfg.refreshRateHz > 0 ? (cfg.refreshRateHz + " Hz · " + (cfg.refreshRateHz >= 60 ? "Fluidez estándar" : "Ahorro batería")) : "Frecuencia no detectada"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Repeater {
                                model: cfg.refreshRates
                                delegate: Rectangle {
                                    required property int modelData
                                    Layout.preferredWidth: 50
                                    Layout.preferredHeight: 26
                                    Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                    implicitWidth: 50
                                    implicitHeight: 26
                                    radius: 8
                                    color: cfg.refreshRateHz === modelData ? "#28BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: cfg.refreshRateHz === modelData ? "#77BF6BFF" : "#402E9BFF"
                                    Text { anchors.centerIn: parent; text: modelData + " Hz"; color: Theme.textPrimary; font.pixelSize: 11; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.setRefreshRate(modelData) }
                                }
                            }
                        }
                    }
                }

                // Card 2: Hardware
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
                            Text { text: "Hardware"; color: Theme.textPrimary; font.pixelSize: 13; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: cfg.hasKbdBacklight ? "LED detectado" : "Sin LED detectado"; color: Theme.accentBlue; font.pixelSize: 10 }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            opacity: cfg.hasKbdBacklight ? 1.0 : 0.45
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
                                    color: cfg.kbdLevel === modelData.lvl ? "#28BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: cfg.kbdLevel === modelData.lvl ? "#77BF6BFF" : "#402E9BFF"
                                    Text { anchors.centerIn: parent; text: modelData.label; color: Theme.textPrimary; font.pixelSize: 11; font.bold: cfg.kbdLevel === modelData.lvl }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.setKbdBacklight(modelData.lvl) }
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
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: cfg.touchpadEnabled ? "Activo en KWin Wayland" : "Desactivado"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: cfg.touchpadEnabled ? Theme.accent : "#161C30"
                                border.width: 1; border.color: cfg.touchpadEnabled ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: cfg.touchpadEnabled ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.toggleTouchpad() }
                            }
                        }

                        // Tap-to-Click Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            opacity: cfg.touchpadEnabled ? 1.0 : 0.45
                            IconImage { source: Quickshell.iconPath("input-mouse"); implicitSize: 18; Layout.alignment: Qt.AlignVCenter }
                            Text { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter; elide: Text.ElideRight; text: "Tocar para hacer clic (Tap)"; color: Theme.textPrimary; font.pixelSize: 12 }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: (cfg.touchpadEnabled && cfg.touchpadTap) ? Theme.accent : "#161C30"
                                border.width: 1; border.color: (cfg.touchpadEnabled && cfg.touchpadTap) ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: (cfg.touchpadEnabled && cfg.touchpadTap) ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.toggleTouchpadTap() }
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
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: cfg.caffeineOn ? "Evitando suspensión (systemd-inhibit)" : "Suspensión automática normal"; color: cfg.caffeineOn ? Theme.success : Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: cfg.caffeineOn ? Theme.accent : "#161C30"
                                border.width: 1; border.color: cfg.caffeineOn ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: cfg.caffeineOn ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.caffeineOn = !cfg.caffeineOn }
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
                                Text { anchors.centerIn: parent; text: cfg.darkMode ? "Oscuro" : "Claro"; color: Theme.textPrimary; font.pixelSize: 11; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: cfg.toggleTheme() }
                            }
                        }

                        // Scrollable 3-column Wallpaper Grid (all 11 user wallpapers)
                        GridView {
                            id: wallGrid
                            Layout.fillWidth: true
                            Layout.preferredHeight: 44
                            implicitHeight: 44
                            clip: true
                            cellWidth: Math.max(64, Math.floor((width + 6) / 3))
                            cellHeight: 40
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

                        // Auto-ocultar barra superior Pill Toggle
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Auto-ocultar barra superior"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Mostrar barra solo al subir puntero"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: root.barAutoHide ? Theme.accent : "#161C30"
                                border.width: 1; border.color: root.barAutoHide ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.barAutoHide ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setBarAutoHide(!root.barAutoHide)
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


                        // OSD de MINATO (opt-in)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "OSD de MINATO"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Aviso al cambiar volumen/brillo"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: root.osdEnabled ? Theme.accent : "#161C30"
                                border.width: 1; border.color: root.osdEnabled ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.osdEnabled ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setOsdEnabled(!root.osdEnabled)
                                }
                            }
                        }

                        // Historial del portapapeles (opt-in, privacidad)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Historial del portapapeles"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                                Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Buscar textos copiados (solo local)"; color: Theme.textMuted; font.pixelSize: 10 }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                Layout.preferredWidth: 42; Layout.preferredHeight: 22
                                implicitWidth: 42; implicitHeight: 22
                                Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
                                radius: 11
                                color: root.clipboardHistoryEnabled ? Theme.accent : "#161C30"
                                border.width: 1; border.color: root.clipboardHistoryEnabled ? Theme.accent : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: root.clipboardHistoryEnabled ? 22 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setClipboardHistoryEnabled(!root.clipboardHistoryEnabled)
                                }
                            }
                        }

                        Text {
                            visible: cfg.statusHint.length > 0
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: cfg.statusHint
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
                            Text { Layout.maximumWidth: 180; elide: Text.ElideRight; text: cfg.freeDiskLabel; color: Theme.success; font.pixelSize: 11; font.bold: true }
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
                                            if (modelData.key === "suspend") cfg.suspendLaptop()
                                            else if (modelData.key === "reload") cfg.reloadShell()
                                            else if (modelData.key === "clean") cfg.cleanUserCache()
                                            else cfg.launchApp("kinfocenter")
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
                                onClicked: cfg.launchApp("systemsettings")
                            }
                        }
                    }
                }
            }
        }
    }
}
