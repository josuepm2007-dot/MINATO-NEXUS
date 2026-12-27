// Essentials — notificaciones, buscador/lanzador y OSD (vista).
//
// Sin comandos directos: el estado vive en NotificationService,
// OsdService y DockService (catálogo + lanzamiento, reutilizado tal
// cual del gestor del dock). Aquí solo se pinta y se capturan
// clics/teclas. Lo instancia Bar (siempre vivo) y expone
// toggleLauncher()/toggleHistory() para sus botones, más IPC
// `qs ipc call launcher toggle` para el atajo global de KWin
// (Meta+Espacio recomendado; ver README).
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../../resources/themes"
import "../services"

Item {
    id: root
    // Sin tamaño ni pintura propia; visible para que las ventanas
    // hijas (PanelWindow) se creen con normalidad.
    width: 0
    height: 0

    property bool launcherOpen: false
    property bool historyOpen: false
    readonly property int unreadCount: notifSvc.unreadCount
    readonly property bool notificationsEnabled: notifSvc.enabled
    readonly property bool doNotDisturb: notifSvc.doNotDisturb

    NotificationService {
        id: notifSvc
        active: true
    }

    OsdService {
        id: osdSvc
        active: true
        onOsdChanged: (kind, percent, muted) => {
            osdWindow.kind = kind
            osdWindow.percent = percent
            osdWindow.muted = muted
            osdWindow.shown = true
            osdHideTimer.restart()
        }
    }

    // Mismo catálogo y mismo lanzamiento que el gestor del dock.
    DockService {
        id: dockSvc
        active: root.launcherOpen
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggleLauncher() }
        function open(): void { root.openLauncher() }
        function close(): void { root.launcherOpen = false }
    }

    function toggleLauncher() {
        if (root.launcherOpen)
            root.launcherOpen = false
        else
            root.openLauncher()
    }

    function openLauncher() {
        root.historyOpen = false
        launcherWindow.query = ""
        launcherWindow.selected = 0
        root.launcherOpen = true
        focusTimer.restart()
    }

    function toggleHistory() {
        root.historyOpen = !root.historyOpen
        if (root.historyOpen) {
            root.launcherOpen = false
            notifSvc.markAllSeen()
        }
    }

    function iconSource(icon) {
        let str = String(icon || "").trim()
        if (!str) return Quickshell.iconPath("application-x-executable")
        return str.startsWith("/") ? "file://" + str : Quickshell.iconPath(str)
    }

    function timeLabel(ms) {
        let d = new Date(ms)
        let h = d.getHours(), m = d.getMinutes()
        return (h < 10 ? "0" + h : h) + ":" + (m < 10 ? "0" + m : m)
    }

    Timer {
        id: focusTimer
        interval: 60
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    // ---------- Popups de notificaciones (arriba a la derecha) ----------
    PanelWindow {
        id: popupWindow
        anchors { top: true; right: true }
        margins { top: 64; right: 16 }
        implicitWidth: 360
        implicitHeight: Math.max(1, popupColumn.implicitHeight)
        color: "transparent"
        visible: notifSvc.popups.length > 0
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: popupColumn }

        Column {
            id: popupColumn
            width: 360
            spacing: 8

            Repeater {
                model: notifSvc.popups
                delegate: Rectangle {
                    id: popupCard
                    required property var modelData
                    width: 360
                    implicitHeight: popupContent.implicitHeight + 24
                    radius: 14
                    color: "#FA0D1120" // opaca
                    border.width: 1
                    border.color: modelData.critical ? "#FF4D7E" : "#66BF6BFF"

                    Timer {
                        // Crítica o expireTimeout=0: fija hasta cerrar.
                        running: !popupCard.modelData.critical
                            && popupCard.modelData.expireTimeout !== 0
                        interval: popupCard.modelData.expireTimeout > 0
                            ? Math.max(3000, Math.min(15000, popupCard.modelData.expireTimeout * 1000))
                            : 6000
                        repeat: false
                        onTriggered: notifSvc.expirePopup(popupCard.modelData.key)
                    }

                    ColumnLayout {
                        id: popupContent
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            IconImage {
                                source: root.iconSource(popupCard.modelData.appIcon)
                                implicitSize: 28
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: popupCard.modelData.summary
                                    color: Theme.textPrimary
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: popupCard.modelData.appName + " · " + root.timeLabel(popupCard.modelData.time)
                                    color: Theme.textMuted
                                    font.pixelSize: 10
                                }
                            }
                            Text {
                                text: "✕"
                                color: Theme.textMuted
                                font.pixelSize: 13
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifSvc.dismiss(popupCard.modelData.key)
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: popupCard.modelData.body.length > 0
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            text: popupCard.modelData.body
                            color: Theme.textSecondary
                            font.pixelSize: 12
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: popupCard.modelData.actions.length > 0
                            Repeater {
                                model: popupCard.modelData.actions
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: 28
                                    radius: 8
                                    color: "#26161C30"
                                    border.width: 1
                                    border.color: "#552E9BFF"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.text
                                        color: Theme.accentElectric
                                        font.pixelSize: 11
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: notifSvc.invokeAction(popupCard.modelData.key, modelData.identifier)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------- Historial de notificaciones ----------
    PanelWindow {
        id: historyWindow
        anchors { top: true; right: true }
        margins { top: 64; right: 16 }
        implicitWidth: 380
        implicitHeight: 520
        color: "transparent"
        visible: root.historyOpen
        exclusiveZone: 0
        focusable: root.historyOpen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.historyOpen
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        Rectangle {
            anchors.fill: parent
            radius: 16
            color: "#FA0D1120"
            border.width: 1
            border.color: "#662E9BFF"
            focus: root.historyOpen
            Keys.onEscapePressed: root.historyOpen = false

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "Notificaciones"
                        color: Theme.textPrimary
                        font.pixelSize: 15
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: notifSvc.history.length > 0
                        text: "Limpiar todo"
                        color: Theme.accentElectric
                        font.pixelSize: 11
                        font.bold: true
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notifSvc.clearAll()
                        }
                    }
                }

                // No molestar
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Text { text: "No molestar"; color: Theme.textPrimary; font.pixelSize: 12; font.bold: true }
                        Text { text: "Sin popups; el historial sigue guardando"; color: Theme.textMuted; font.pixelSize: 10 }
                    }
                    Rectangle {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 22
                        radius: 11
                        color: notifSvc.doNotDisturb ? Theme.accent : "#161C30"
                        border.width: 1
                        border.color: notifSvc.doNotDisturb ? Theme.accent : "#26FFFFFF"
                        Rectangle {
                            width: 16; height: 16; radius: 8
                            anchors.verticalCenter: parent.verticalCenter
                            x: notifSvc.doNotDisturb ? 22 : 3
                            color: "#FFFFFF"
                            Behavior on x { NumberAnimation { duration: 140 } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: notifSvc.setDoNotDisturb(!notifSvc.doNotDisturb)
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !notifSvc.enabled
                    wrapMode: Text.Wrap
                    text: "Las notificaciones de MINATO están apagadas: las sigue mostrando Plasma. Actívalas en Ajustes → «Notificaciones de MINATO»."
                    color: Theme.textMuted
                    font.pixelSize: 11
                }

                Text {
                    Layout.fillWidth: true
                    visible: notifSvc.enabled && notifSvc.history.length === 0
                    text: "Sin notificaciones todavía."
                    color: Theme.textMuted
                    font.pixelSize: 12
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 8
                    model: notifSvc.history
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width
                        implicitHeight: histContent.implicitHeight + 20
                        radius: 12
                        color: "#F20F1424"
                        border.width: 1
                        border.color: modelData.critical ? "#FF4D7E" : "#332E9BFF"

                        RowLayout {
                            id: histContent
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 8
                            IconImage {
                                source: root.iconSource(modelData.appIcon)
                                implicitSize: 26
                                Layout.alignment: Qt.AlignTop
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.summary
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    visible: modelData.body.length > 0
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    text: modelData.body
                                    color: Theme.textSecondary
                                    font.pixelSize: 11
                                }
                                Text {
                                    text: modelData.appName + " · " + root.timeLabel(modelData.time)
                                    color: Theme.textMuted
                                    font.pixelSize: 10
                                }
                            }
                            Text {
                                text: "✕"
                                color: Theme.textMuted
                                font.pixelSize: 12
                                Layout.alignment: Qt.AlignTop
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: notifSvc.dismiss(modelData.key)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---------- Buscador / lanzador ----------
    PanelWindow {
        id: launcherWindow
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        visible: root.launcherOpen
        exclusiveZone: 0
        focusable: root.launcherOpen
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.launcherOpen
            ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        property string query: ""
        property int selected: 0

        function normalizeText(s) {
            return String(s || "").toLowerCase()
                .normalize("NFD").replace(/[\u0300-\u036f]/g, "")
        }

        readonly property var results: {
            let q = normalizeText(query).trim()
            let all = dockSvc.catalog || []
            let filtered = q.length === 0
                ? all.slice(0, 8)
                : all.filter(app =>
                    normalizeText(app.name).indexOf(q) >= 0
                    || normalizeText(app.genericName).indexOf(q) >= 0)
            // Primero las que empiezan por la búsqueda.
            filtered.sort((a, b) => {
                let as = normalizeText(a.name).indexOf(q) === 0 ? 0 : 1
                let bs = normalizeText(b.name).indexOf(q) === 0 ? 0 : 1
                return as - bs
            })
            return filtered.slice(0, 8)
        }

        function launchSelected() {
            let app = results[selected]
            if (!app) return
            root.launcherOpen = false
            dockSvc.launchAppEntry(app)
        }

        Rectangle {
            anchors.fill: parent
            color: "#7305080F"
            MouseArea {
                anchors.fill: parent
                onClicked: root.launcherOpen = false
            }
        }

        Rectangle {
            id: launcherCard
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.round(parent.height * 0.16)
            width: Math.min(560, parent.width - 32)
            implicitHeight: launcherContent.implicitHeight + 28
            radius: 18
            color: "#FA0D1120"
            border.width: 1
            border.color: "#66BF6BFF"

            ColumnLayout {
                id: launcherContent
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text { text: "⌕"; color: Theme.accentElectric; font.pixelSize: 20 }
                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        text: launcherWindow.query
                        color: Theme.textPrimary
                        font.pixelSize: 17
                        clip: true
                        onTextChanged: {
                            launcherWindow.query = text
                            launcherWindow.selected = 0
                        }
                        Keys.onEscapePressed: root.launcherOpen = false
                        Keys.onDownPressed: launcherWindow.selected =
                            Math.min(launcherWindow.results.length - 1, launcherWindow.selected + 1)
                        Keys.onUpPressed: launcherWindow.selected =
                            Math.max(0, launcherWindow.selected - 1)
                        Keys.onReturnPressed: launcherWindow.launchSelected()
                        Keys.onEnterPressed: launcherWindow.launchSelected()

                        Text {
                            anchors.fill: parent
                            visible: searchInput.text.length === 0
                            text: "Buscar aplicaciones…"
                            color: Theme.textMuted
                            font.pixelSize: 17
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#332E9BFF" }

                Text {
                    visible: launcherWindow.results.length === 0
                    text: dockSvc.catalog.length === 0
                        ? "Catálogo vacío: abre el gestor del dock para generarlo."
                        : "Sin resultados para «" + launcherWindow.query + "»."
                    color: Theme.textMuted
                    font.pixelSize: 12
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Repeater {
                        model: launcherWindow.results
                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            Layout.fillWidth: true
                            implicitHeight: 46
                            radius: 11
                            color: index === launcherWindow.selected ? "#2E1B2E4D" : "transparent"
                            border.width: 1
                            border.color: index === launcherWindow.selected ? "#66BF6BFF" : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 10
                                IconImage {
                                    source: root.iconSource(modelData.icon)
                                    implicitSize: 28
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.name
                                        color: Theme.textPrimary
                                        font.pixelSize: 13
                                        font.bold: index === launcherWindow.selected
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        visible: String(modelData.genericName || "").length > 0
                                        elide: Text.ElideRight
                                        text: modelData.genericName
                                        color: Theme.textMuted
                                        font.pixelSize: 10
                                    }
                                }
                                Text {
                                    visible: index === launcherWindow.selected
                                    text: "↵"
                                    color: Theme.accentElectric
                                    font.pixelSize: 13
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: launcherWindow.selected = index
                                onClicked: launcherWindow.launchSelected()
                            }
                        }
                    }
                }

                Text {
                    text: "↑↓ elegir · Enter abrir · Esc cerrar · Atajo global: Meta+Espacio (ver README)"
                    color: Theme.textMuted
                    font.pixelSize: 10
                }
            }
        }
    }

    // ---------- OSD volumen/brillo ----------
    PanelWindow {
        id: osdWindow
        anchors { bottom: true; left: true; right: true }
        margins { bottom: 110 }
        implicitHeight: 64
        color: "transparent"
        visible: shown
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: emptyOsdMask }

        property bool shown: false
        property string kind: "volume"
        property int percent: 0
        property bool muted: false

        Item { id: emptyOsdMask; width: 0; height: 0 }

        Timer {
            id: osdHideTimer
            interval: 1400
            repeat: false
            onTriggered: osdWindow.shown = false
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: 300
            height: 56
            radius: 16
            color: "#FA0D1120"
            border.width: 1
            border.color: "#6600E5FF"

            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10
                IconImage {
                    source: Quickshell.iconPath(osdWindow.kind === "volume"
                        ? (osdWindow.muted || osdWindow.percent === 0
                            ? "audio-volume-muted" : "audio-volume-high")
                        : "video-display-brightness")
                    implicitSize: 22
                }
                Rectangle {
                    Layout.fillWidth: true
                    height: 8
                    radius: 4
                    color: "#26161C30"
                    Rectangle {
                        height: parent.height
                        radius: 4
                        width: parent.width * Math.max(0, Math.min(100, osdWindow.percent)) / 100
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#BF6BFF" }
                            GradientStop { position: 1.0; color: "#00E5FF" }
                        }
                        Behavior on width { NumberAnimation { duration: 120 } }
                    }
                }
                Text {
                    text: osdWindow.muted ? "Silencio" : osdWindow.percent + "%"
                    color: Theme.textPrimary
                    font.pixelSize: 12
                    font.bold: true
                }
            }
        }
    }
}
