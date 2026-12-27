import QtQuick
import "../../resources/themes"
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../modules"
import "../services"

PanelWindow {
    id: root

    property bool panelVisible: false
    property bool windowVisible: false
    property real animProgress: 0.0

    property bool panelPinned: false
    property bool dockAutoHide: false
    property int currentTab: 0
    property int previousTab: 0
    // Dirección del último cambio de pestaña (1 = hacia la derecha).
    property int tabDirection: 1
    property bool hoveringButton: false
    property bool hoveringPanel: false

    property bool confirmReboot: false
    property bool confirmLogout: false

    signal dockAutoHideToggled(bool enabled)
    signal panelPinnedToggled(bool pinned)

    readonly property real availW: screen && screen.width > 0 ? screen.width : 1280
    readonly property real availH: screen && screen.height > 0 ? screen.height : 720
    readonly property bool compactMode: availW < 1040 || availH < 660
    readonly property bool narrowFooter: implicitWidth < 740
    readonly property int minModuleHeight: 428

    Behavior on animProgress {
        NumberAnimation {
            duration: 165
            easing.type: Easing.OutCubic
        }
    }

    // Lectura inicial de banderas y acciones de sesión en SessionService;
    // panelVisible/animación/confirmaciones quedan aquí (visual).
    SessionService {
        id: session
        readPrefsOnStart: true
        onPrefsRead: (dockHide, pinned) => {
            root.dockAutoHide = dockHide
            root.panelPinned = pinned
        }
    }

    anchors { top: true; left: true }
    margins {
        top: 4
        left: Math.max(12, Math.round((availW - implicitWidth) / 2))
    }

    implicitWidth: Math.round(Math.min(912, Math.max(540, availW - 32)))
    implicitHeight: Math.round(Math.min(580, Math.max(390, availH - 144)))
    color: "transparent"
    visible: root.windowVisible
    exclusiveZone: 0
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    mask: Region {
        item: root.panelVisible ? mainFocus : emptyMask
    }

    Item {
        id: emptyMask
        x: 0
        y: 0
        width: 0
        height: 0
    }

    // Desde el buscador universal: abre el Centro de Control en
    // la pestaña pedida.
    function openTab(tab) {
        root.currentTab = Math.max(0, Math.min(5, tab))
        root.panelVisible = true
    }

    function buttonEntered() {
        hoveringButton = true
        hideTimer.stop()
        panelVisible = true
    }

    function buttonExited() {
        hoveringButton = false
        scheduleHide()
    }

    function scheduleHide() {
        if (!panelPinned)
            hideTimer.restart()
    }

    function togglePinned() {
        var next = !root.panelPinned
        root.panelPinned = next
        session.writePanelPinned(next)
        root.panelPinnedToggled(next)
        if (!next && !root.hoveringPanel && !root.hoveringButton)
            root.scheduleHide()
    }

    Timer {
        id: hideTimer
        interval: 220
        repeat: false
        onTriggered: {
            if (!root.hoveringButton && !root.hoveringPanel && !root.panelPinned)
                root.panelVisible = false
        }
    }

    Timer {
        id: closeWindowTimer
        interval: 175
        repeat: false
        onTriggered: {
            if (!root.panelVisible)
                root.windowVisible = false
        }
    }

    Timer {
        id: confirmRebootTimer
        interval: 3200
        repeat: false
        onTriggered: root.confirmReboot = false
    }

    Timer {
        id: confirmLogoutTimer
        interval: 3200
        repeat: false
        onTriggered: root.confirmLogout = false
    }

    onPanelVisibleChanged: {
        if (panelVisible) {
            closeWindowTimer.stop()
            root.windowVisible = true
            root.animProgress = 1.0
            mainFocus.forceActiveFocus()
        } else {
            root.confirmReboot = false
            root.confirmLogout = false
            confirmRebootTimer.stop()
            confirmLogoutTimer.stop()
            root.animProgress = 0.0
            closeWindowTimer.restart()
        }
    }

    onCurrentTabChanged: {
        root.tabDirection = currentTab >= root.previousTab ? 1 : -1
        root.previousTab = currentTab
        tabSlideAnim.restart()
        tabFadeAnim.restart()
    }

    Rectangle {
        id: mainFocus
        anchors.fill: parent
        anchors.margins: 6
        radius: Theme.radiusLg
        color: "#FA090B14" // opaco: glassPanelOpacity 0.98
        border.width: 1
        border.color: Theme.accentGlow

        opacity: root.animProgress
        enabled: root.panelVisible
        transform: Translate {
            y: (1.0 - root.animProgress) * -8
        }

        focus: true

        HoverHandler {
            onHoveredChanged: {
                root.hoveringPanel = hovered
                if (hovered)
                    hideTimer.stop()
                else
                    root.scheduleHide()
            }
        }

        Keys.onEscapePressed: root.panelVisible = false
        Keys.onLeftPressed: (event) => {
            if (mainFocus.activeFocus && root.currentTab > 0) {
                root.currentTab--
                event.accepted = true
            }
        }
        Keys.onRightPressed: (event) => {
            if (mainFocus.activeFocus && root.currentTab < 5) {
                root.currentTab++
                event.accepted = true
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: mainFocus.forceActiveFocus()
            z: -1
        }

        // Luz ambiental discreta superior (identidad MINATO violeta sobre vidrio oscuro)
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: 76
            radius: Theme.radiusLg
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#1A2E9BFF" }
                GradientStop { position: 1.0; color: "transparent" }
            }
            z: 0
        }

        // Reflejo especular superior discreto (alineado con Bar.qml y Dock.qml)
        Rectangle {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                leftMargin: 20
                rightMargin: 20
            }
            height: 1
            color: "#32FFFFFF"
            z: 50
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: root.compactMode ? 9 : 11
            spacing: root.compactMode ? 7 : 9
            z: 10

            // --- CABECERA: CÁPSULA SEGMENTADA HORIZONTAL + FIJAR / CERRAR ---
            RowLayout {
                id: headerBar
                Layout.fillWidth: true
                // OJO: un Layout dentro de otro Layout trae fillHeight: true
                // por defecto en Qt; sin este false la cabecera se estiraba
                // a todo el alto del panel y aplastaba el contenido a ~10px
                // (bug visto en Plasma real, Fase 1).
                Layout.fillHeight: false
                Layout.preferredHeight: root.compactMode ? 38 : 42
                Layout.maximumHeight: root.compactMode ? 38 : 42
                spacing: Theme.spaceSm

                Rectangle {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: 14
                    color: "#590F1424"
                    border.width: 1
                    border.color: "#402E9BFF"

                    // Pastilla neón que se desliza hasta la pestaña activa
                    // (gradiente morado -> azul eléctrico). Va debajo de los
                    // botones: solo pinta el fondo de la selección.
                    Rectangle {
                        id: tabPill
                        readonly property real cellW: Math.max(0, (tabsRow.width - tabsRow.spacing * 5) / 6)
                        x: 4 + root.currentTab * (cellW + tabsRow.spacing)
                        y: 4
                        width: cellW
                        height: parent.height - 8
                        radius: Theme.radiusSm
                        border.width: 1
                        border.color: "#A6BF6BFF"
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#663B1D5E" }
                            GradientStop { position: 0.55; color: "#55161C30" }
                            GradientStop { position: 1.0; color: "#40004D5E" }
                        }
                        Behavior on x {
                            NumberAnimation { duration: 230; easing.type: Easing.OutCubic }
                        }
                    }

                    RowLayout {
                        id: tabsRow
                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: Theme.spaceXs

                        Repeater {
                            model: [
                                { name: "Inicio",    icon: "go-home" },
                                { name: "Música",    icon: "audio-headphones" },
                                { name: "Brillo",    icon: "brightness-high" },
                                { name: "Wi-Fi",     icon: "network-wireless" },
                                { name: "Bluetooth", icon: "bluetooth-active" },
                                { name: "Ajustes",   icon: "preferences-system" }
                            ]

                            Rectangle {
                                id: tabBtn
                                required property int index
                                required property var modelData
                                readonly property bool isActive: root.currentTab === index
                                readonly property bool isHovered: tabMa.containsMouse

                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: Theme.radiusSm
                                scale: tabMa.pressed ? 0.97 : 1.0

                                Behavior on scale {
                                    NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                                }
                                Behavior on border.color {
                                    ColorAnimation { duration: 150 }
                                }

                                gradient: Gradient {
                                    GradientStop {
                                        position: 0.0
                                        color: tabBtn.isActive ? "#00000000" : (tabBtn.isHovered ? "#30FFFFFF" : "#00000000")
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: tabBtn.isActive ? "#00000000" : (tabBtn.isHovered ? "#18FFFFFF" : "#00000000")
                                    }
                                }

                                border.width: 1
                                border.color: tabBtn.isActive ? "#A6BF6BFF" : (tabBtn.isHovered ? "#24FFFFFF" : "transparent")

                                Row {
                                    anchors.centerIn: parent
                                    spacing: root.compactMode ? 4 : 6

                                    IconImage {
                                        source: Quickshell.iconPath(tabBtn.modelData.icon)
                                        implicitSize: root.compactMode ? 13 : 14
                                        anchors.verticalCenter: parent.verticalCenter
                                        opacity: tabBtn.isActive || tabBtn.isHovered ? 1.0 : 0.72
                                    }

                                    Text {
                                        width: Math.max(0, Math.min(implicitWidth, tabBtn.width - (root.compactMode ? 30 : 38)))
                                        elide: Text.ElideRight
                                        text: tabBtn.modelData.name
                                        color: tabBtn.isActive ? "#F4F7FB" : (tabBtn.isHovered ? "#C3CCDC" : "#8B96AC")
                                        font.pixelSize: root.compactMode ? 10 : 11
                                        font.weight: tabBtn.isActive ? Font.DemiBold : Font.Medium
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }

                                MouseArea {
                                    id: tabMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        mainFocus.forceActiveFocus()
                                        root.currentTab = tabBtn.index
                                    }
                                }
                            }
                        }
                    }
                }

                // Controles circulares discretos (Fijar / Cerrar)
                Rectangle {
                    id: pinButton
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    Layout.alignment: Qt.AlignVCenter
                    radius: 17
                    scale: pinMa.pressed ? 0.94 : 1.0
                    color: root.panelPinned
                        ? "#30BF6BFF"
                        : (pinMa.containsMouse ? "#24FFFFFF" : "#800F1424")
                    border.width: 1
                    border.color: root.panelPinned
                        ? "#90BF6BFF"
                        : (pinMa.containsMouse ? "#40FFFFFF" : "#1CFFFFFF")

                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    Canvas {
                        id: pinCanvas
                        width: 14
                        height: 14
                        anchors.centerIn: parent
                        Component.onCompleted: requestPaint()

                        Connections {
                            target: root
                            function onPanelPinnedChanged() { pinCanvas.requestPaint() }
                        }

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var s = Math.min(width, height) / 24.0
                            ctx.save()
                            ctx.scale(s, s)
                            ctx.strokeStyle = root.panelPinned ? "#BF6BFF" : (pinMa.containsMouse ? "#F4F7FB" : "#8B96AC")
                            ctx.fillStyle = root.panelPinned ? "#BF6BFF" : "transparent"
                            ctx.lineWidth = 2.0
                            ctx.lineCap = "round"
                            ctx.lineJoin = "round"

                            ctx.beginPath()
                            ctx.moveTo(14.5, 4.5)
                            ctx.lineTo(19.5, 9.5)
                            ctx.lineTo(16.8, 11.2)
                            ctx.lineTo(15.2, 15.2)
                            ctx.lineTo(8.8, 8.8)
                            ctx.lineTo(12.8, 7.2)
                            ctx.closePath()
                            if (root.panelPinned)
                                ctx.fill()
                            ctx.stroke()

                            ctx.beginPath()
                            ctx.moveTo(12.0, 12.0)
                            ctx.lineTo(5.5, 18.5)
                            ctx.stroke()
                            ctx.restore()
                        }
                    }

                    MouseArea {
                        id: pinMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: pinCanvas.requestPaint()
                        onClicked: {
                            mainFocus.forceActiveFocus()
                            root.togglePinned()
                        }
                    }
                }

                Rectangle {
                    id: closeButton
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    Layout.alignment: Qt.AlignVCenter
                    radius: 17
                    scale: closeMa.pressed ? 0.94 : 1.0
                    color: closeMa.containsMouse ? "#38FF4D7E" : "#800F1424"
                    border.width: 1
                    border.color: closeMa.containsMouse ? "#88FF4D7E" : "#402E9BFF"

                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Behavior on color { ColorAnimation { duration: 140 } }
                    Behavior on border.color { ColorAnimation { duration: 140 } }

                    Canvas {
                        id: closeCanvas
                        width: 13
                        height: 13
                        anchors.centerIn: parent
                        Component.onCompleted: requestPaint()

                        onPaint: {
                            var ctx = getContext("2d")
                            ctx.clearRect(0, 0, width, height)
                            var s = Math.min(width, height) / 24.0
                            ctx.save()
                            ctx.scale(s, s)
                            ctx.strokeStyle = closeMa.containsMouse ? "#FF4D7E" : "#8B96AC"
                            ctx.lineWidth = 2.2
                            ctx.lineCap = "round"
                            ctx.beginPath()
                            ctx.moveTo(6, 6)
                            ctx.lineTo(18, 18)
                            ctx.moveTo(18, 6)
                            ctx.lineTo(6, 18)
                            ctx.stroke()
                            ctx.restore()
                        }
                    }

                    MouseArea {
                        id: closeMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onContainsMouseChanged: closeCanvas.requestPaint()
                        onClicked: root.panelVisible = false
                    }
                }
            }

            // --- CONTENIDO (6 Pestañas conservadas íntegras con suspensión real al ocultarse) ---
            Flickable {
                id: contentScroll
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: moduleHost.height
                boundsBehavior: Flickable.StopAtBounds
                interactive: contentHeight > height + 2

                ScrollBar.vertical: ScrollBar {
                    policy: contentScroll.interactive ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                }

                Item {
                    id: moduleHost
                    width: contentScroll.width
                    height: Math.max(contentScroll.height, root.minModuleHeight)

                    // Transición entre pestañas: el módulo entrante se
                    // desliza desde el lado de su orden y se desvanece.
                    // Solo se anima el contenedor: la pestaña saliente ya
                    // está invisible (visible por currentTab), así que no
                    // queda activa ni intercepta clics.
                    transform: Translate { id: tabSlide }
                    NumberAnimation {
                        id: tabSlideAnim
                        target: tabSlide
                        property: "x"
                        from: root.tabDirection * 22
                        to: 0
                        duration: 230
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        id: tabFadeAnim
                        target: moduleHost
                        property: "opacity"
                        from: 0.35
                        to: 1.0
                        duration: 210
                        easing.type: Easing.OutQuad
                    }

                    OverviewTab {
                        anchors.fill: parent
                        visible: root.windowVisible && root.currentTab === 0
                    }
                    MusicTab {
                        anchors.fill: parent
                        visible: root.windowVisible && root.currentTab === 1
                    }
                    BrightnessTab {
                        anchors.fill: parent
                        visible: root.windowVisible && root.currentTab === 2
                    }
                    WifiTab {
                        anchors.fill: parent
                        visible: root.windowVisible && root.currentTab === 3
                    }
                    BluetoothTab {
                        anchors.fill: parent
                        visible: root.windowVisible && root.currentTab === 4
                    }
                    SettingsTab {
                        anchors.fill: parent
                        visible: root.windowVisible && root.currentTab === 5
                        dockAutoHide: root.dockAutoHide
                        dashboardPinned: root.panelPinned
                        onDockAutoHideToggled: (enabled) => {
                            root.dockAutoHide = enabled
                            root.dockAutoHideToggled(enabled)
                        }
                        onDashboardPinnedToggled: (pinned) => {
                            root.panelPinned = pinned
                            root.panelPinnedToggled(pinned)
                            if (!pinned && !root.hoveringPanel && !root.hoveringButton)
                                root.scheduleHide()
                        }
                    }
                }
            }

            // --- BARRA INFERIOR INTEGRADA DE SESIÓN (sin contorno neón ruidoso) ---
            Item {
                id: footerBar
                Layout.fillWidth: true
                Layout.preferredHeight: root.compactMode ? 32 : 34

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 1
                    color: "#18FFFFFF"
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.topMargin: 4
                    anchors.leftMargin: root.narrowFooter ? 6 : 10
                    anchors.rightMargin: root.narrowFooter ? 6 : 10
                    spacing: root.narrowFooter ? 6 : 8

                    Row {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 7
                        IconImage {
                            source: Quickshell.iconPath("user-identity")
                            implicitSize: 14
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: Quickshell.env("USER") || "Usuario"
                            color: "#C3CCDC"
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 14
                        Layout.alignment: Qt.AlignVCenter
                        color: "#22FFFFFF"
                    }

                    // Botón Cerrar Sesión (confirmación en dos pasos)
                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: logoutRow.implicitWidth + 14
                        implicitHeight: 26
                        radius: 8
                        scale: logoutMa.pressed ? 0.96 : 1.0
                        color: root.confirmLogout
                            ? "#38FF4D7E"
                            : (logoutMa.containsMouse ? "#18FFFFFF" : "transparent")
                        border.width: root.confirmLogout || logoutMa.containsMouse ? 1 : 0
                        border.color: root.confirmLogout ? "#99FF4D7E" : "#26FFFFFF"

                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Row {
                            id: logoutRow
                            anchors.centerIn: parent
                            spacing: 5
                            IconImage {
                                source: Quickshell.iconPath("system-log-out")
                                implicitSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: root.confirmLogout ? "¿Confirmar?" : "Cerrar sesión"
                                color: root.confirmLogout ? "#FF4D7E" : "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                                font.weight: root.confirmLogout ? Font.DemiBold : Font.Normal
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: logoutMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!root.confirmLogout) {
                                    root.confirmLogout = true
                                    root.confirmReboot = false
                                    confirmRebootTimer.stop()
                                    confirmLogoutTimer.restart()
                                } else {
                                    root.confirmLogout = false
                                    confirmLogoutTimer.stop()
                                    session.logoutDetached()
                                }
                            }
                        }
                    }

                    // Botón Reiniciar (confirmación en dos pasos)
                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: rebootRow.implicitWidth + 14
                        implicitHeight: 26
                        radius: 8
                        scale: rebootMa.pressed ? 0.96 : 1.0
                        color: root.confirmReboot
                            ? "#38FFCE3A"
                            : (rebootMa.containsMouse ? "#18FFFFFF" : "transparent")
                        border.width: root.confirmReboot || rebootMa.containsMouse ? 1 : 0
                        border.color: root.confirmReboot ? "#99FFCE3A" : "#26FFFFFF"

                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Row {
                            id: rebootRow
                            anchors.centerIn: parent
                            spacing: 5
                            IconImage {
                                source: Quickshell.iconPath("system-reboot")
                                implicitSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: root.confirmReboot ? "¿Confirmar?" : "Reiniciar"
                                color: root.confirmReboot ? "#FFCE3A" : "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                                font.weight: root.confirmReboot ? Font.DemiBold : Font.Normal
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: rebootMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!root.confirmReboot) {
                                    root.confirmReboot = true
                                    root.confirmLogout = false
                                    confirmLogoutTimer.stop()
                                    confirmRebootTimer.restart()
                                } else {
                                    root.confirmReboot = false
                                    confirmRebootTimer.stop()
                                    session.rebootDetached()
                                }
                            }
                        }
                    }

                    // Botón Bloquear (un solo clic)
                    Rectangle {
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: lockRow.implicitWidth + 14
                        implicitHeight: 26
                        radius: 8
                        scale: lockMa.pressed ? 0.96 : 1.0
                        color: lockMa.containsMouse ? "#18FFFFFF" : "transparent"
                        border.width: lockMa.containsMouse ? 1 : 0
                        border.color: "#26FFFFFF"

                        Behavior on scale { NumberAnimation { duration: 120 } }
                        Behavior on color { ColorAnimation { duration: 140 } }

                        Row {
                            id: lockRow
                            anchors.centerIn: parent
                            spacing: 5
                            IconImage {
                                source: Quickshell.iconPath("system-lock-screen")
                                implicitSize: 13
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: "Bloquear"
                                color: "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: lockMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: session.lockDetached()
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        Layout.alignment: Qt.AlignVCenter
                        text: root.narrowFooter ? "MINATO" : "MINATO · CONTROL CENTER"
                        color: "#8B96AC"
                        font.pixelSize: Theme.fontCaption
                        font.letterSpacing: 1.6
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
