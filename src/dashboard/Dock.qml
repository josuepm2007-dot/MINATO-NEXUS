import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import "../../resources/themes"

PanelWindow {
    id: root

    implicitWidth: Math.max(580, dockContainer.width + 48)
    implicitHeight: root.managerOpen ? 506 : (root.contextMenuOpen ? 236 : 132)

    anchors { left: true; bottom: true }
    margins { left: Math.max(0, Math.round(((screen && screen.width > 0 ? screen.width : 1280) - implicitWidth) / 2)); bottom: 0 }

    exclusionMode: ExclusionMode.Ignore
    focusable: root.managerOpen || root.contextMenuOpen
    color: "transparent"

    property real hoverX: -1
    property int iconSize: 48
    property real maxZoom: 1.40
    property real zoomRadius: 198

    property var apps: []
    property var catalog: []
    property var runningApps: []
    property var unpinnedRunningApps: []
    property int appsRevision: 0

    property bool managerOpen: false
    property string searchText: ""
    property bool autoHideEnabled: false
    property bool dockVisible: true

    property bool dragActive: false
    property bool dragMoved: false
    property string draggedAppName: ""
    property string draggedIcon: ""
    property real dragX: 0
    property real dragY: 0

    property bool contextMenuOpen: false
    property var contextApp: null
    property bool contextIsPinned: false
    property int contextAppIndex: -1
    property real contextMenuX: 0

    property string toastMessage: ""
    property bool toastIsError: false

    ListModel { id: dockModel }

    readonly property string dockManagerScript: Qt.resolvedUrl("../../scripts/applications/dock-manager.py").toString().replace(/^file:\/\//, "")
    readonly property string minatoActionScript: Qt.resolvedUrl("../../scripts/applications/minato-action.sh").toString().replace(/^file:\/\//, "")
    readonly property string kickoffScript: Qt.resolvedUrl("../../scripts/applications/minato-kickoff-toggle.sh").toString().replace(/^file:\/\//, "")

    // Configuración de usuario fuera del repo (Fase 4): el lanzador exporta
    // MINATO_CONFIG_HOME/MINATO_CACHE_HOME; sin ellos se deriva de XDG/HOME
    // con la misma regla que user-config.py y dock-manager.py. El repo solo
    // guarda la plantilla genérica de aplicaciones fijadas.
    function envPath(name) {
        let value = Quickshell.env(name)
        if (!value)
            return ""
        value = String(value).trim()
        while (value.length > 1 && value.endsWith("/"))
            value = value.substring(0, value.length - 1)
        return value
    }

    readonly property string userConfigHome: {
        let override = root.envPath("MINATO_CONFIG_HOME")
        if (override)
            return override
        let xdg = root.envPath("XDG_CONFIG_HOME")
        return (xdg ? xdg : root.envPath("HOME") + "/.config") + "/minato-nexus"
    }
    readonly property string userCacheHome: {
        let override = root.envPath("MINATO_CACHE_HOME")
        if (override)
            return override
        let xdg = root.envPath("XDG_CACHE_HOME")
        return (xdg ? xdg : root.envPath("HOME") + "/.cache") + "/minato-nexus"
    }
    readonly property string userAppsPath: root.userConfigHome + "/apps.json"
    readonly property string userCatalogPath: root.userCacheHome + "/apps-catalog.json"

    function showToast(msg, isErr) {
        root.toastMessage = msg
        root.toastIsError = !!isErr
        toastClearTimer.restart()
    }

    Timer {
        id: toastClearTimer
        interval: 3400
        repeat: false
        onTriggered: root.toastMessage = ""
    }

    Timer {
        id: hideDockTimer
        interval: 320
        repeat: false
        running: false
        onTriggered: {
            if (root.autoHideEnabled && !root.managerOpen && !root.contextMenuOpen && !dockHover.hovered)
                root.dockVisible = false
        }
    }

    onManagerOpenChanged: {
        if (root.managerOpen) {
            root.contextMenuOpen = false
            hideDockTimer.stop()
            root.dockVisible = true
        } else if (root.autoHideEnabled) {
            hideDockTimer.restart()
        }
    }

    onAutoHideEnabledChanged: {
        if (!root.autoHideEnabled) {
            hideDockTimer.stop()
            root.dockVisible = true
        } else if (!root.managerOpen && !dockHover.hovered) {
            hideDockTimer.restart()
        }
    }

    function iconSource(icon) {
        if (!icon) return ""
        let str = String(icon).trim()
        if (!str) return ""
        return str.startsWith("/") ? "file://" + str : Quickshell.iconPath(str)
    }

    function appKey(app) {
        if (!app) return ""
        let name = String(app.name || "").trim().toLowerCase()
        let cmd = Array.isArray(app.command) ? app.command.join(" ") : ""
        return name + "|" + cmd
    }

    function sanitizeAppEntry(raw) {
        if (!raw || typeof raw !== "object") return null
        let name = String(raw.name || "").trim()
        if (!name || !Array.isArray(raw.command)) return null
        let cmd = []
        for (let i = 0; i < raw.command.length; i++) {
            let part = String(raw.command[i] || "").trim()
            if (part.length > 0) cmd.push(part)
        }
        if (cmd.length === 0) return null
        let binBase = cmd[0].split("/").pop() || name.toLowerCase()
        return {
            name: name,
            icon: String(raw.icon || "").trim() || "application-x-executable",
            command: cmd,
            desktopId: String(raw.desktopId || "").trim() || binBase,
            wmClass: String(raw.wmClass || "").trim() || binBase,
            genericName: String(raw.genericName || "").trim()
        }
    }

    function isAppRunning(app) {
        if (!app || !Array.isArray(root.runningApps)) return false
        let targetName = String(app.name || "").toLowerCase()
        let targetDesktop = String(app.desktopId || "").toLowerCase()
        let targetCmd = Array.isArray(app.command) ? app.command.join(" ") : ""
        for (let i = 0; i < root.runningApps.length; i++) {
            let r = root.runningApps[i]
            if (targetDesktop && String(r.desktopId || "").toLowerCase() === targetDesktop)
                return true
            if (String(r.name || "").toLowerCase() === targetName)
                return true
            if (targetCmd && Array.isArray(r.command) && r.command.join(" ") === targetCmd)
                return true
        }
        return false
    }

    function saveApps() {
        // Solo escribe el apps.json del usuario (userAppsPath), nunca el repo.
        appsFile.setText(JSON.stringify(root.apps, null, 2) + "\n")
    }

    function syncDockModel() {
        dockModel.clear()

        // Acceso rápido 1: Inicio (Lanzador universal / Menú KDE) + separador sutil
        dockModel.append({
            slotType: "inicio",
            appName: "Inicio",
            pinned: false,
            appKeyStr: "__inicio__"
        })
        dockModel.append({
            slotType: "divider",
            appName: "",
            pinned: false,
            appKeyStr: "__inicio_divider__"
        })

        // Aplicaciones fijadas (incluyendo Música, Terminal, Código, Archivos, Configuración, Navegador + personalizadas)
        for (let i = 0; i < root.apps.length; i++) {
            dockModel.append({
                slotType: "app",
                appName: String(root.apps[i].name),
                pinned: true,
                appKeyStr: root.appKey(root.apps[i])
            })
        }

        // Aplicaciones abiertas no fijadas tras separador discreto
        if (root.unpinnedRunningApps.length > 0) {
            dockModel.append({
                slotType: "divider",
                appName: "",
                pinned: false,
                appKeyStr: "__running_divider__"
            })
            for (let j = 0; j < root.unpinnedRunningApps.length; j++) {
                let uApp = root.unpinnedRunningApps[j]
                dockModel.append({
                    slotType: "app",
                    appName: String(uApp.name),
                    pinned: false,
                    appKeyStr: root.appKey(uApp)
                })
            }
        }
    }

    function resolveAppForRow(row) {
        if (!row || row.slotType !== "app") return null
        if (row.pinned) {
            let idx = root.apps.findIndex(item => root.appKey(item) === row.appKeyStr)
            return idx >= 0 ? root.apps[idx] : null
        }
        let uIdx = root.unpinnedRunningApps.findIndex(item => root.appKey(item) === row.appKeyStr)
        return uIdx >= 0 ? root.unpinnedRunningApps[uIdx] : null
    }

    function slotWidthForType(slotType) {
        if (slotType === "inicio") return 56
        if (slotType === "divider") return 14
        return 58
    }

    function slotXAt(modelIndex) {
        let pos = 0
        for (let i = 0; i < modelIndex && i < dockModel.count; i++) {
            pos += slotWidthForType(dockModel.get(i).slotType)
        }
        return pos
    }

    function totalDockRowWidth() {
        let total = 0
        for (let i = 0; i < dockModel.count; i++) {
            total += slotWidthForType(dockModel.get(i).slotType)
        }
        return Math.max(120, total)
    }

    function previewMoveApp(from, to) {
        if (from < 0 || to < 0 ||
            from >= root.apps.length || to >= root.apps.length ||
            from === to)
            return

        let list = root.apps.slice()
        let moved = list.splice(from, 1)[0]
        list.splice(to, 0, moved)

        root.apps = list
        root.appsRevision++
        root.syncDockModel()
    }

    function updateDragTarget(pointerX) {
        if (!root.dragActive)
            return

        let bestIndex = -1
        let bestDistance = Number.MAX_VALUE

        for (let i = 0; i < dockRepeater.count; i++) {
            let slot = dockRepeater.itemAt(i)
            if (!slot || !slot.isPinnedSlot)
                continue

            let center = slot.x + slot.width / 2
            let distance = Math.abs(pointerX - center)
            if (distance < bestDistance) {
                bestDistance = distance
                bestIndex = slot.pinnedIndex
            }
        }

        let currentIndex = root.apps.findIndex(item => item.name === root.draggedAppName)
        if (currentIndex >= 0 && bestIndex >= 0 && currentIndex !== bestIndex)
            root.previewMoveApp(currentIndex, bestIndex)
    }

    function moveApp(from, to) {
        let list = root.apps.slice()
        if (from < 0 || to < 0 || from >= list.length || to >= list.length || from === to)
            return
        let item = list.splice(from, 1)[0]
        list.splice(to, 0, item)
        root.apps = list
        root.appsRevision++
        root.syncDockModel()
        root.saveApps()
    }

    function removeApp(index) {
        if (index < 0 || index >= root.apps.length) return
        let list = root.apps.slice()
        let removed = list.splice(index, 1)[0]
        root.apps = list
        root.appsRevision++
        root.syncDockModel()
        root.saveApps()
        if (removed)
            root.showToast("Quitada del Dock: " + removed.name, false)
    }

    function addApp(app) {
        let norm = root.sanitizeAppEntry(app)
        if (!norm) {
            root.showToast("Entrada de aplicación inválida", true)
            return
        }
        if (root.apps.some(item => root.appKey(item) === root.appKey(norm) || item.name === norm.name))
            return

        let list = root.apps.slice()
        list.push(norm)
        root.apps = list
        root.appsRevision++
        root.syncDockModel()
        root.saveApps()
        root.showToast("Fijada en el Dock: " + norm.name, false)
    }

    function launchAppEntry(app) {
        let norm = root.sanitizeAppEntry(app)
        if (!norm) {
            root.showToast("No se pudo abrir: comando inválido", true)
            return
        }
        let appId = norm.desktopId || norm.wmClass || norm.command[0].split("/").pop()
        let args = ["/bin/bash", root.minatoActionScript, appId, "toggle", ...norm.command]

        if (!appLauncher.running) {
            appLauncher.pendingAppName = norm.name
            appLauncher.command = args
            appLauncher.running = true
        } else {
            Quickshell.execDetached(args)
        }
    }

    Process {
        id: appLauncher
        property string pendingAppName: ""
        property string lastErr: ""
        running: false
        stderr: StdioCollector {
            onStreamFinished: {
                appLauncher.lastErr = this.text.trim()
            }
        }
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                let detail = appLauncher.lastErr
                if (detail.indexOf("ERR:not_found:") === 0)
                    root.showToast("No se encontró el ejecutable para " + appLauncher.pendingAppName, true)
                else
                    root.showToast("Error al abrir " + appLauncher.pendingAppName + " (código " + exitCode + ")", true)
            }
            appLauncher.lastErr = ""
        }
    }

    // repair/scan/running delegan en dock-manager.py sin rutas explícitas:
    // él resuelve apps/catálogo del usuario (MINATO_*/XDG) y nunca el repo.
    Process {
        id: repairRunner
        command: ["python3", "-B", root.dockManagerScript, "--ensure", "--quiet"]
        running: false
        onExited: (code) => {
            if (code === 0) {
                appsFile.reload()
                catalogFile.reload()
            }
        }
    }

    Process {
        id: catalogRescanRunner
        command: ["python3", "-B", root.dockManagerScript, "--scan", "--quiet"]
        running: false
        onExited: (code) => {
            if (code === 0) {
                catalogFile.reload()
                root.showToast("Catálogo universal actualizado", false)
            } else {
                root.showToast("No se pudo actualizar el catálogo", true)
            }
        }
    }

    Process {
        id: runningPoller
        command: ["python3", "-B", root.dockManagerScript, "--running"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let parsed = JSON.parse(this.text)
                    if (parsed && Array.isArray(parsed.running)) {
                        root.runningApps = parsed.running
                        let unpinned = []
                        for (let i = 0; i < parsed.running.length; i++) {
                            let r = parsed.running[i]
                            let isPinned = root.apps.some(p =>
                                root.appKey(p) === root.appKey(r) ||
                                (p.desktopId && r.desktopId && String(p.desktopId).toLowerCase() === String(r.desktopId).toLowerCase()) ||
                                String(p.name || "").toLowerCase() === String(r.name || "").toLowerCase()
                            )
                            if (!isPinned)
                                unpinned.push(r)
                        }
                        root.unpinnedRunningApps = unpinned
                        if (!root.dragActive)
                            root.syncDockModel()
                    }
                } catch (e) {}
            }
        }
    }

    Process {
        id: prefsPoller
        command: ["sh", "-c", "{ [ -f \"$HOME/.config/minato-nexus/dock-autohide\" ] || [ -f \"$HOME/.config/minato-dock-autohide\" ]; } && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.autoHideEnabled = (this.text.trim() === "1")
            }
        }
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: {
            if (!runningPoller.running && !root.dragActive)
                runningPoller.running = true
            if (!prefsPoller.running)
                prefsPoller.running = true
        }
    }

    FileView {
        id: catalogFile
        // Catálogo generado en la caché del usuario, no en el repo.
        path: root.userCatalogPath
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                let parsed = JSON.parse(text())
                if (Array.isArray(parsed)) {
                    let cleanCat = []
                    for (let i = 0; i < parsed.length; i++) {
                        let norm = root.sanitizeAppEntry(parsed[i])
                        if (norm) cleanCat.push(norm)
                    }
                    root.catalog = cleanCat
                }
            } catch (e) {
                if (!repairRunner.running)
                    repairRunner.running = true
            }
        }
    }

    function loadApps() {
        try {
            let loadedApps = JSON.parse(appsFile.text())
            if (!Array.isArray(loadedApps)) {
                if (!repairRunner.running) repairRunner.running = true
                return
            }
            let sanitized = []
            let seen = {}
            for (let i = 0; i < loadedApps.length; i++) {
                let norm = root.sanitizeAppEntry(loadedApps[i])
                if (!norm) continue
                let key = root.appKey(norm)
                if (seen[key]) continue
                seen[key] = true
                sanitized.push(norm)
            }
            if (sanitized.length === 0) {
                if (!repairRunner.running) repairRunner.running = true
                return
            }
            root.apps = sanitized
            root.appsRevision++
            root.syncDockModel()
        } catch (e) {
            root.showToast("apps.json corrupto; restaurando configuración segura...", true)
            if (!repairRunner.running)
                repairRunner.running = true
        }
    }

    FileView {
        id: appsFile
        // Aplicaciones fijadas del usuario, no la plantilla del repo.
        path: root.userAppsPath
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.loadApps()
    }

    Component.onCompleted: root.syncDockModel()

    Rectangle {
        id: fullWindowMask
        anchors.fill: parent
        visible: root.managerOpen || root.contextMenuOpen
        color: "transparent"

        MouseArea {
            anchors.fill: parent
            enabled: root.contextMenuOpen
            onClicked: root.contextMenuOpen = false
        }
    }

    Rectangle {
        id: triggerZone
        anchors.bottom: parent.bottom
        width: parent.width
        height: 6
        color: "transparent"
        HoverHandler {
            onHoveredChanged: {
                if (hovered) {
                    root.dockVisible = true
                    hideDockTimer.stop()
                }
            }
        }
    }

    mask: Region {
        item: (root.managerOpen || root.contextMenuOpen)
            ? fullWindowMask
            : (root.dockVisible ? dockContainer : triggerZone)
    }

    // Banner discreto de estado o error de lanzamiento
    Rectangle {
        visible: root.toastMessage.length > 0 && !root.managerOpen
        z: 30
        anchors.horizontalCenter: dockContainer.horizontalCenter
        anchors.bottom: dockContainer.top
        anchors.bottomMargin: 8
        width: Math.min(460, parent.width - 24, toastText.implicitWidth + 26)
        height: 28
        radius: Theme.radiusSm
        color: root.toastIsError ? "#EE090B14" : "#99090B14"
        border.width: 1
        border.color: root.toastIsError ? "#FF4D7E" : "#66BF6BFF"

        Text {
            id: toastText
            anchors.fill: parent
            anchors.leftMargin: 13
            anchors.rightMargin: 13
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: root.toastMessage
            color: root.toastIsError ? "#F4F7FB" : "#F4F7FB"
            font.pixelSize: Theme.fontCaption
            font.weight: Font.Medium
        }
    }

    Item {
        id: dockContainer
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.max(220, dockRow.width + 24)
        height: 104

        anchors.bottomMargin: root.dockVisible ? 0 : -132
        Behavior on anchors.bottomMargin {
            NumberAnimation { duration: 160; easing.type: Easing.OutQuad }
        }

        // Cápsula flotante estilo macOS Tahoe + Gemini Live Studio (vidrio obsidiana, hairline 1px y halo superior sutil)
        Rectangle {
            id: dockSurface
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 8
            width: parent.width
            height: 68
            radius: 20
            color: "#7A090B14"
            border.width: 1
            border.color: "#80BF6BFF"

            // Brillo especular superior discreto
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                height: 1
                color: "#2CFFFFFF"
            }

            // Sutil halo violeta en el borde superior
            Rectangle {
                anchors.top: parent.top
                anchors.topMargin: 1
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(80, parent.width * 0.56)
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.35; color: "#55BF6BFF" }
                    GradientStop { position: 0.65; color: "#5500E5FF" }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
        }

        Item {
            id: dockRow
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 11
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.totalDockRowWidth()
            height: 98

            Repeater {
                id: dockRepeater
                model: dockModel
                delegate: Item {
                    id: dockItem
                    required property int index
                    required property string slotType
                    required property string appName
                    required property bool pinned
                    required property string appKeyStr

                    property bool isInicioSlot: slotType === "inicio"
                    property bool isDivider: slotType === "divider"
                    property bool isAppSlot: slotType === "app"
                    property var appObj: isAppSlot ? root.resolveAppForRow({ slotType: slotType, pinned: pinned, appKeyStr: appKeyStr }) : null
                    property int pinnedIndex: pinned ? root.apps.findIndex(item => root.appKey(item) === appKeyStr) : -1
                    property bool isPinnedSlot: isAppSlot && pinned && pinnedIndex >= 0
                    property bool runningNow: appObj ? (!pinned || root.isAppRunning(appObj)) : false

                    width: root.slotWidthForType(slotType)
                    height: 98
                    x: root.slotXAt(index)

                    Behavior on x { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    property real magnification: {
                        if ((!isAppSlot && !isInicioSlot) || root.hoverX < 0) return 1.0
                        let center = dockItem.x + dockItem.width / 2
                        let distance = Math.abs(root.hoverX - center)
                        let influence = Math.max(0, 1 - distance / root.zoomRadius)
                        return 1 + (root.maxZoom - 1) * influence
                    }

                    // Separador vertical limpio y discreto
                    Rectangle {
                        visible: dockItem.isDivider
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 16
                        width: 1
                        height: 28
                        color: "#458B96AC"
                    }

                    // Acceso 1: Botón Inicio (Estilo Gemini Live Studio + Catálogo universal / Kickoff)
                    Item {
                        id: inicioContainer
                        visible: dockItem.isInicioSlot
                        width: root.iconSize
                        height: root.iconSize
                        x: (parent.width - width) / 2
                        y: 44 - (dockItem.magnification - 1) * 26
                        scale: dockItem.magnification
                        transformOrigin: Item.Bottom

                        Behavior on scale { NumberAnimation { duration: 55; easing.type: Easing.OutQuad } }
                        Behavior on y { NumberAnimation { duration: 55; easing.type: Easing.OutQuad } }

                        Rectangle {
                            anchors.fill: parent
                            radius: 14
                            color: root.managerOpen || inicioMa.containsMouse ? "#45161C30" : "#800F1424"
                            border.width: 1
                            border.color: root.managerOpen ? "#99BF6BFF" : (inicioMa.containsMouse ? "#66BF6BFF" : "#402E9BFF")

                            Behavior on color { ColorAnimation { duration: 130 } }
                            Behavior on border.color { ColorAnimation { duration: 130 } }

                            Grid {
                                anchors.centerIn: parent
                                columns: 2
                                spacing: Theme.spaceXs

                                Repeater {
                                    model: 4
                                    Rectangle {
                                        width: 7
                                        height: 7
                                        radius: 2
                                        color: root.managerOpen ? "#33BF6BFF" : "transparent"
                                        border.width: 1.5
                                        border.color: root.managerOpen ? "#BF6BFF" : "#C3CCDC"
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: inicioMa
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: function(mouse) {
                                root.contextMenuOpen = false
                                if (mouse.button === Qt.RightButton)
                                    Quickshell.execDetached(["/bin/bash", root.kickoffScript])
                                else
                                    root.managerOpen = !root.managerOpen
                            }
                        }
                    }

                    // Tooltip para Inicio
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 0
                        width: inicioTipText.implicitWidth + 20
                        height: 25
                        radius: 9
                        color: "#D9090B14"
                        border.width: 1
                        border.color: "#28FFFFFF"
                        opacity: dockItem.isInicioSlot && inicioMa.containsMouse && !root.dragActive ? 1 : 0
                        visible: dockItem.isInicioSlot && opacity > 0

                        Text {
                            id: inicioTipText
                            anchors.centerIn: parent
                            text: "Inicio"
                            color: "#F4F7FB"
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.Medium
                        }
                    }

                    // Contenedor unificado de icono (48 px + loseta squircle Tahoe)
                    Item {
                        id: iconContainer
                        visible: dockItem.isAppSlot && dockItem.appObj !== null && !(root.dragActive && dockItem.pinned && dockItem.appName === root.draggedAppName)
                        width: root.iconSize
                        height: root.iconSize
                        x: (parent.width - width) / 2
                        y: 44 - (dockItem.magnification - 1) * 26
                        scale: dockItem.magnification
                        transformOrigin: Item.Bottom

                        Behavior on scale { NumberAnimation { duration: 55; easing.type: Easing.OutQuad } }
                        Behavior on y { NumberAnimation { duration: 55; easing.type: Easing.OutQuad } }

                        property string resolvedIconSrc: dockItem.appObj ? root.iconSource(dockItem.appObj.icon) : ""
                        property bool iconFailed: resolvedIconSrc.length === 0 || appIconImg.status === Image.Error

                        Rectangle {
                            id: iconTile
                            anchors.fill: parent
                            radius: 14
                            color: hoverArea.containsMouse ? "#45161C30" : (dockItem.runningNow ? "#940F1424" : "#780F1424")
                            border.width: 1
                            border.color: hoverArea.containsMouse
                                ? "#88BF6BFF"
                                : (dockItem.runningNow ? "#3AFFFFFF" : "#1CFFFFFF")

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            IconImage {
                                id: appIconImg
                                anchors.fill: parent
                                anchors.margins: 7
                                visible: !iconContainer.iconFailed
                                source: iconContainer.resolvedIconSrc
                                asynchronous: true
                                mipmap: true
                            }

                            // Respaldo limpio si la app no tiene icono estándar
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 7
                                visible: iconContainer.iconFailed
                                radius: Theme.radiusSm
                                color: "#0F1424"
                                border.width: 1
                                border.color: "#55BF6BFF"

                                Text {
                                    anchors.centerIn: parent
                                    text: dockItem.appObj && dockItem.appObj.name ? String(dockItem.appObj.name).charAt(0).toUpperCase() : "?"
                                    color: "#F4F7FB"
                                    font.pixelSize: Theme.fontBodyLg
                                    font.bold: true
                                }
                            }
                        }
                    }

                    // Indicador discreto debajo de aplicaciones abiertas
                    Rectangle {
                        visible: dockItem.isAppSlot && dockItem.runningNow
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 1
                        width: dockItem.pinned ? 12 : 8
                        height: 3
                        radius: 1.5
                        color: dockItem.pinned ? "#BF6BFF" : "#BF6BFF"
                    }

                    Rectangle {
                        id: appTooltip
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 0
                        width: tooltipText.implicitWidth + 20
                        height: 25
                        radius: 9
                        color: "#D9090B14"
                        border.width: 1
                        border.color: "#28FFFFFF"

                        opacity: hoverArea.containsMouse && !root.dragActive ? 1 : 0
                        visible: dockItem.isAppSlot && opacity > 0

                        Text {
                            id: tooltipText
                            anchors.centerIn: parent
                            text: dockItem.appObj
                                ? dockItem.appObj.name + (dockItem.runningNow ? " · Abierta" : "")
                                : ""
                            color: "#F4F7FB"
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.Medium
                        }
                    }

                    MouseArea {
                        id: hoverArea
                        visible: dockItem.isAppSlot
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor

                        property real pressX: 0
                        property real pressY: 0

                        onPressed: function(mouse) {
                            if (mouse.button === Qt.RightButton) {
                                if (dockItem.appObj) {
                                    let p = hoverArea.mapToItem(root, mouse.x, 0)
                                    root.contextApp = dockItem.appObj
                                    root.contextIsPinned = dockItem.pinned
                                    root.contextAppIndex = dockItem.pinnedIndex
                                    root.contextMenuX = Math.max(12, Math.min(root.width - 216, p.x - 90))
                                    root.contextMenuOpen = true
                                }
                                return
                            }
                            pressX = mouse.x
                            pressY = mouse.y
                            root.dragMoved = false
                        }

                        onPositionChanged: function(mouse) {
                            if (!pressed || !(mouse.buttons & Qt.LeftButton))
                                return

                            if (!dockItem.isPinnedSlot)
                                return

                            if (!root.dragActive) {
                                let dx = mouse.x - pressX
                                let dy = mouse.y - pressY
                                if (dx * dx + dy * dy < 100)
                                    return

                                let app = dockItem.appObj
                                if (!app)
                                    return

                                root.draggedAppName = app.name
                                root.draggedIcon = app.icon
                                root.dragActive = true
                                root.dragMoved = true
                                root.contextMenuOpen = false
                            }

                            let point = hoverArea.mapToItem(dockContainer, mouse.x, mouse.y)
                            root.dragX = point.x
                            root.dragY = point.y

                            let rowPoint = hoverArea.mapToItem(dockRow, mouse.x, mouse.y)
                            root.updateDragTarget(rowPoint.x)
                        }

                        onReleased: function(mouse) {
                            if (mouse.button === Qt.RightButton)
                                return
                            if (root.dragActive)
                                root.saveApps()
                            root.dragActive = false
                            root.draggedAppName = ""
                            root.draggedIcon = ""
                        }

                        onCanceled: {
                            if (root.dragActive)
                                root.saveApps()
                            root.dragActive = false
                            root.dragMoved = false
                            root.draggedAppName = ""
                            root.draggedIcon = ""
                        }

                        onClicked: function(mouse) {
                            if (mouse.button === Qt.RightButton)
                                return
                            if (root.dragMoved) {
                                root.dragMoved = false
                                return
                            }
                            root.contextMenuOpen = false
                            if (dockItem.appObj)
                                root.launchAppEntry(dockItem.appObj)
                        }
                    }
                }
            }
        }

        Item {
            id: dragPreview
            z: 1000
            visible: root.dragActive
            width: root.iconSize
            height: root.iconSize
            x: root.dragX - width / 2
            y: root.dragY - height / 2
            scale: 1.12

            Rectangle {
                anchors.fill: parent
                radius: 13
                color: "#A60F1424"
                border.width: 1
                border.color: "#88BF6BFF"

                IconImage {
                    anchors.fill: parent
                    anchors.margins: 7
                    visible: root.iconSource(root.draggedIcon).length > 0 && status !== Image.Error
                    source: root.iconSource(root.draggedIcon)
                    asynchronous: true
                    mipmap: true
                }

                Text {
                    anchors.centerIn: parent
                    visible: root.iconSource(root.draggedIcon).length === 0
                    text: root.draggedAppName ? root.draggedAppName.charAt(0).toUpperCase() : "?"
                    color: "#FFFFFF"
                    font.pixelSize: Theme.fontBodyLg
                    font.bold: true
                }
            }
        }

        HoverHandler {
            id: dockHover
            onHoveredChanged: {
                if (hovered) {
                    hideDockTimer.stop()
                } else {
                    if (root.autoHideEnabled && !root.managerOpen && !root.contextMenuOpen)
                        hideDockTimer.restart()
                    root.hoverX = -1
                }
            }
            onPointChanged: {
                root.hoverX = point.position.x - dockRow.x
            }
        }
    }

    // Menú contextual de icono (fijar/quitar/reordenar/abrir)
    Rectangle {
        id: contextMenuPanel
        visible: root.contextMenuOpen && root.contextApp !== null
        z: 40
        x: root.contextMenuX
        anchors.bottom: dockContainer.top
        anchors.bottomMargin: 8
        width: 204
        height: ctxCol.implicitHeight + 16
        radius: Theme.radiusMd
        color: "#D9090B14"
        border.width: 1
        border.color: "#26FFFFFF"

        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
            height: 1
            color: "#28FFFFFF"
        }

        Column {
            id: ctxCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            spacing: 3

            Text {
                width: parent.width
                text: root.contextApp ? root.contextApp.name : ""
                color: "#C3CCDC"
                font.pixelSize: Theme.fontCaption
                font.bold: true
                elide: Text.ElideRight
                leftPadding: 8
                topPadding: 2
                bottomPadding: 2
            }

            Rectangle { width: parent.width; height: 1; color: "#1AFFFFFF" }

            Rectangle {
                width: parent.width; height: 29; radius: 8
                color: openItemMa.containsMouse ? "#28BF6BFF" : "transparent"
                Text { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: "Abrir / Enfocar"; color: "#F4F7FB"; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
                MouseArea {
                    id: openItemMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        let target = root.contextApp
                        root.contextMenuOpen = false
                        root.launchAppEntry(target)
                    }
                }
            }

            Rectangle {
                visible: root.contextIsPinned && root.contextAppIndex > 0
                width: parent.width; height: 29; radius: 8
                color: leftItemMa.containsMouse ? "#28BF6BFF" : "transparent"
                Text { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: "Mover a la izquierda"; color: "#F4F7FB"; font.pixelSize: Theme.fontCaption }
                MouseArea {
                    id: leftItemMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.moveApp(root.contextAppIndex, root.contextAppIndex - 1)
                        root.contextMenuOpen = false
                    }
                }
            }

            Rectangle {
                visible: root.contextIsPinned && root.contextAppIndex >= 0 && root.contextAppIndex < root.apps.length - 1
                width: parent.width; height: 29; radius: 8
                color: rightItemMa.containsMouse ? "#28BF6BFF" : "transparent"
                Text { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: "Mover a la derecha"; color: "#F4F7FB"; font.pixelSize: Theme.fontCaption }
                MouseArea {
                    id: rightItemMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.moveApp(root.contextAppIndex, root.contextAppIndex + 1)
                        root.contextMenuOpen = false
                    }
                }
            }

            Rectangle {
                visible: !root.contextIsPinned
                width: parent.width; height: 29; radius: 8
                color: pinItemMa.containsMouse ? "#28BF6BFF" : "transparent"
                Text { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: "Fijar en el Dock"; color: "#2E9BFF"; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
                MouseArea {
                    id: pinItemMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.addApp(root.contextApp)
                        root.contextMenuOpen = false
                    }
                }
            }

            Rectangle {
                visible: root.contextIsPinned
                width: parent.width; height: 29; radius: 8
                color: unpinItemMa.containsMouse ? "#28FF4D7E" : "transparent"
                Text { anchors.verticalCenter: parent.verticalCenter; leftPadding: 8; text: "Quitar del Dock"; color: "#FF4D7E"; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
                MouseArea {
                    id: unpinItemMa
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        root.removeApp(root.contextAppIndex)
                        root.contextMenuOpen = false
                    }
                }
            }
        }
    }

    // Gestor universal de aplicaciones (.desktop)
    Rectangle {
        id: appManagerPanel
        visible: root.managerOpen
        z: 20
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        width: Math.min(584, parent.width - 16)
        height: Math.min(386, parent.height - 16)
        radius: 20
        color: "#D9090B14"
        border.width: 1
        border.color: "#26FFFFFF"

        Rectangle {
            anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 18; rightMargin: 18 }
            height: 1
            color: "#2CFFFFFF"
        }

        Text { x: 22; y: 18; text: "Inicio · Aplicaciones"; color: "#F4F7FB"; font.pixelSize: Theme.fontTitle; font.weight: Font.DemiBold }
        Text {
            x: 22; y: 42
            text: root.catalog.length + " aplicaciones disponibles (.desktop)"
            color: "#8B96AC"; font.pixelSize: Theme.fontCaption
        }

        Rectangle {
            anchors.right: rescanBtn.left
            anchors.top: parent.top
            anchors.rightMargin: 8
            anchors.topMargin: 18
            width: 88; height: 30; radius: Theme.radiusSm
            color: kickoffBtnMa.containsMouse ? "#32BF6BFF" : "#780F1424"
            border.width: 1; border.color: kickoffBtnMa.containsMouse ? "#88BF6BFF" : "#4D2E9BFF"
            Text { anchors.centerIn: parent; text: "Menú KDE"; color: "#C3CCDC"; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
            MouseArea {
                id: kickoffBtnMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.managerOpen = false
                    Quickshell.execDetached(["/bin/bash", root.kickoffScript])
                }
            }
        }

        Rectangle {
            id: rescanBtn
            anchors.right: closeManagerBtn.left
            anchors.top: parent.top
            anchors.rightMargin: 8
            anchors.topMargin: 18
            width: 82; height: 30; radius: Theme.radiusSm
            color: rescanMa.containsMouse ? "#28BF6BFF" : "#780F1424"
            border.width: 1; border.color: rescanMa.containsMouse ? "#88BF6BFF" : "#4D2E9BFF"
            Text { anchors.centerIn: parent; text: "Recargar"; color: "#2E9BFF"; font.pixelSize: Theme.fontCaption; font.weight: Font.Medium }
            MouseArea {
                id: rescanMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!catalogRescanRunner.running)
                        catalogRescanRunner.running = true
                }
            }
        }

        Rectangle {
            id: closeManagerBtn
            anchors.right: parent.right; anchors.top: parent.top
            anchors.rightMargin: 18; anchors.topMargin: 18
            width: 30; height: 30; radius: 15
            color: closeMgrMa.containsMouse ? "#30FF4D7E" : "#18FFFFFF"
            border.width: 1
            border.color: closeMgrMa.containsMouse ? "#66FF4D7E" : "#452E9BFF"
            Text { anchors.centerIn: parent; text: "×"; color: "#F4F7FB"; font.pixelSize: 17 }
            MouseArea { id: closeMgrMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.managerOpen = false }
        }

        Rectangle {
            id: searchBox
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
            anchors.leftMargin: 18; anchors.rightMargin: 18; anchors.topMargin: 68
            height: 36; radius: 11
            color: "#880F1424"
            border.width: 1
            border.color: appSearchInput.activeFocus ? "#77BF6BFF" : "#452E9BFF"

            TextInput {
                id: appSearchInput
                focus: root.managerOpen
                anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                color: "#F4F7FB"; font.pixelSize: Theme.fontBodySm
                onTextChanged: root.searchText = text
            }

            Text {
                anchors.left: parent.left; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter
                visible: appSearchInput.text.length === 0
                text: "Buscar aplicación por nombre, categoría o comando..."; color: "#8B96AC"; font.pixelSize: Theme.fontBodySm
            }
        }

        ListView {
            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top; anchors.bottom: parent.bottom
            anchors.leftMargin: 18; anchors.rightMargin: 18; anchors.topMargin: 114; anchors.bottomMargin: 16
            clip: true; spacing: 5
            model: root.catalog.filter(function(app) {
                let q = root.searchText.trim().toLowerCase()
                if (!q) return true
                let haystack = (
                    String(app.name || "") + " " +
                    String(app.genericName || "") + " " +
                    String(app.desktopId || "") + " " +
                    (Array.isArray(app.categories) ? app.categories.join(" ") : "")
                ).toLowerCase()
                return haystack.indexOf(q) !== -1
            })

            delegate: Rectangle {
                width: ListView.view ? ListView.view.width : 0; height: 48
                radius: 12
                color: "#550F1424"
                border.width: 1
                border.color: "#302E9BFF"

                property bool alreadyAdded: {
                    const rev = root.appsRevision
                    return root.apps.some(item => item.name === modelData.name || root.appKey(item) === root.appKey(modelData))
                }
                property int dockIndex: root.apps.findIndex(item => item.name === modelData.name || root.appKey(item) === root.appKey(modelData))
                property string catIconSrc: root.iconSource(modelData.icon)
                property bool catIconBroken: catIconSrc.length === 0 || catIconImg.status === Image.Error

                Row {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 10

                    Item {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 30; height: 30

                        IconImage {
                            id: catIconImg
                            anchors.fill: parent
                            visible: !catIconBroken
                            source: catIconSrc
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: catIconBroken
                            radius: 9
                            color: "#0F1424"
                            border.width: 1
                            border.color: "#44BF6BFF"
                            Text {
                                anchors.centerIn: parent
                                text: modelData.name ? String(modelData.name).charAt(0).toUpperCase() : "?"
                                color: "#F4F7FB"
                                font.pixelSize: Theme.fontBody
                                font.bold: true
                            }
                        }
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(60, parent.width - 274)
                        Text {
                            width: parent.width
                            text: modelData.name
                            color: "#F4F7FB"; font.pixelSize: Theme.fontBodySm; font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: String(modelData.genericName || "").length > 0
                            text: String(modelData.genericName || "")
                            color: "#8B96AC"; font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; width: 64; height: 28; radius: 8
                        color: "#22BF6BFF"
                        border.width: 1; border.color: "#55BF6BFF"
                        Text { anchors.centerIn: parent; text: "Abrir"; color: "#2E9BFF"; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.launchAppEntry(modelData) }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter; width: 72; height: 28; radius: 8
                        color: alreadyAdded ? "#24161C30" : "#1EBF6BFF"; opacity: alreadyAdded ? 0.65 : 1
                        border.width: 1
                        border.color: alreadyAdded ? "#4D2E9BFF" : "#55BF6BFF"
                        Text { anchors.centerIn: parent; text: alreadyAdded ? "Fijada" : "Fijar"; color: alreadyAdded ? "#8B96AC" : "#2E9BFF"; font.pixelSize: Theme.fontCaption; font.weight: Font.DemiBold }
                        MouseArea { anchors.fill: parent; enabled: !alreadyAdded; cursorShape: Qt.PointingHandCursor; onClicked: root.addApp(modelData) }
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 68
                        height: 28
                        radius: 8
                        color: "#1EFF4D7E"
                        opacity: alreadyAdded ? 1 : 0.35
                        border.width: 1
                        border.color: "#44FF4D7E"

                        Text {
                            anchors.centerIn: parent
                            text: "Quitar"
                            color: "#FF4D7E"
                            font.pixelSize: Theme.fontCaption
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: alreadyAdded
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.removeApp(dockIndex)
                        }
                    }
                }
            }
        }
    }
}
