// DockService — capa de servicios QML (Fase 5), extraído de Dock.
//
// Instancia por consumidor, NO singleton: el Dock crea la suya con
// active: true fijo (el Dock está siempre presente y su sondeo original
// corría con running: true sin depender de visibilidad ni de dockVisible;
// ligar active a la visibilidad podría pausarlo con el Dock auto-oculto,
// así que no se hace). Sondeo preservado tal cual: runningPoller
// (dock-manager.py --running) y prefsPoller (bandera autohide) nacen con
// running: true literal, como antes, y el temporizador de 2500 ms los
// relanza; `active` solo gobierna ese temporizador. El relanzamiento de
// runningPoller sigue condicionado a que no haya arrastre en curso:
// dragActive entra por binding desde el Dock (solo lectura aquí), igual
// que el parseo de --running solo resincroniza el modelo sin arrastre.
//
// Sin UI: solo estado de datos (apps, catalog, runningApps,
// unpinnedRunningApps, appsRevision, autoHideEnabled), procesos
// (appLauncher, repairRunner --ensure, catalogRescanRunner --scan,
// runningPoller, prefsPoller), FileView de apps/catálogo con las rutas
// de usuario de la Fase 4 intactas, parseo y acciones (launchAppEntry
// con minato-action.sh, toggleKickoff, rescanCatalog, add/remove/move
// y saveApps, que escribe vía appsFile.setText). El
// ListModel del Dock vive aquí (dockModel) porque syncDockModel lo
// reconstruye desde los datos; el Dock solo lo pinta. Los avisos que
// antes pintaba showToast salen por toastRequested y el Dock los pinta
// con su toast visual, mismos textos.
//
// Queda en Dock lo visual/interacción: hover/zoom, arrastre
// (dragActive/dragX...), menú contextual, toast visual y su
// temporizador, hideDockTimer,
// dockVisible (la bandera leída es de aquí; la visibilidad de la
// ventana, del Dock), iconSource (presentación con Quickshell.iconPath)
// y la geometría de slots. Mismos comandos, intervalos y textos que
// tenía el Dock; solo cambian showToast -> toastRequested y el id del
// ListModel (dockModelInternal, expuesto como dockModel).
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // true fijo desde Dock (siempre presente); gobierna el temporizador
    // de sondeo de 2500 ms. Los procesos conservan su running: true
    // literal de arranque.
    property bool active: false

    // Entrada desde el Dock (binding); no escribir desde el servicio.
    property bool dragActive: false

    // El Dock lo pinta con su toast visual (showToast).
    signal toastRequested(string message, bool isError)

    property var apps: []
    property var catalog: []
    property var runningApps: []
    property var unpinnedRunningApps: []
    property int appsRevision: 0

    // Bandera leída por prefsPoller; dockVisible queda en el Dock.
    property bool autoHideEnabled: false

    // Modelo de slots que pinta el Dock; lo reconstruye syncDockModel.
    property alias dockModel: dockModelInternal
    ListModel { id: dockModelInternal }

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

    // Partes del comando como array JS plano, o null si no es válido.
    // OJO: cuando la entrada viene del delegate del gestor de apps
    // (ListView con modelo JS), Qt convierte el array anidado
    // `command` en un QVariantList: typeof es "object", tiene length
    // e índices, pero Array.isArray() da false. Exigir Array.isArray
    // rechazaba TODAS las entradas del gestor y Abrir/Fijar no hacían
    // nada (Quitar sí valía porque solo usa el índice). Verificado
    // con runtime Qt real en la Fase 1.
    function commandParts(rawCommand) {
        if (!rawCommand || typeof rawCommand !== "object"
                || typeof rawCommand.length !== "number")
            return null
        let parts = []
        for (let i = 0; i < rawCommand.length; i++) {
            let part = String(rawCommand[i] || "").trim()
            if (part.length > 0) parts.push(part)
        }
        return parts.length > 0 ? parts : null
    }

    // Categorías freedesktop del catálogo .desktop (para el
    // lanzador estilo Kickoff); pueden venir como array JS o
    // QVariantList desde un delegate, igual que command.
    function categoryParts(rawCategories) {
        if (!rawCategories || typeof rawCategories !== "object"
                || typeof rawCategories.length !== "number")
            return []
        let parts = []
        for (let i = 0; i < rawCategories.length; i++) {
            let part = String(rawCategories[i] || "").trim()
            if (part.length > 0) parts.push(part)
        }
        return parts
    }

    function appKey(app) {
        if (!app) return ""
        let name = String(app.name || "").trim().toLowerCase()
        let parts = root.commandParts(app.command)
        return name + "|" + (parts ? parts.join(" ") : "")
    }

    function sanitizeAppEntry(raw) {
        if (!raw || typeof raw !== "object") return null
        let name = String(raw.name || "").trim()
        let cmd = root.commandParts(raw.command)
        if (!name || !cmd) return null
        let binBase = cmd[0].split("/").pop() || name.toLowerCase()
        return {
            name: name,
            icon: String(raw.icon || "").trim() || "application-x-executable",
            command: cmd,
            desktopId: String(raw.desktopId || "").trim() || binBase,
            wmClass: String(raw.wmClass || "").trim() || binBase,
            genericName: String(raw.genericName || "").trim(),
            categories: root.categoryParts(raw.categories)
        }
    }

    function isAppRunning(app) {
        if (!app || !Array.isArray(root.runningApps)) return false
        let targetName = String(app.name || "").toLowerCase()
        let targetDesktop = String(app.desktopId || "").toLowerCase()
        let targetParts = root.commandParts(app.command)
        let targetCmd = targetParts ? targetParts.join(" ") : ""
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
        console.log("[MINATO Dock] guardar fijadas (" + root.apps.length
            + ") en " + root.userAppsPath)
        appsFile.setText(JSON.stringify(root.apps, null, 2) + "\n")
    }

    // Firma de los slots ya pintados. El sondeo de apps abiertas corre
    // cada 2,5 s; reconstruir el modelo (clear+append) recreaba todos
    // los delegados del Dock en cada sondeo, rompiendo hover, clics y
    // arrastre a mitad de gesto (bug visto en Plasma real, Fase 1).
    // Solo se reconstruye si la lista de slots cambió de verdad; el
    // estado "abierta" se actualiza por binding sin tocar el modelo.
    property string dockModelSignature: ""

    function syncDockModel() {
        let slots = []

        // Acceso rápido 1: Inicio (Lanzador universal / Menú KDE) + separador sutil
        slots.push({
            slotType: "inicio",
            appName: "Inicio",
            pinned: false,
            appKeyStr: "__inicio__"
        })
        slots.push({
            slotType: "divider",
            appName: "",
            pinned: false,
            appKeyStr: "__inicio_divider__"
        })

        // Aplicaciones fijadas (incluyendo Música, Terminal, Código, Archivos, Configuración, Navegador + personalizadas)
        for (let i = 0; i < root.apps.length; i++) {
            slots.push({
                slotType: "app",
                appName: String(root.apps[i].name),
                pinned: true,
                appKeyStr: root.appKey(root.apps[i])
            })
        }

        // Aplicaciones abiertas no fijadas tras separador discreto
        if (root.unpinnedRunningApps.length > 0) {
            slots.push({
                slotType: "divider",
                appName: "",
                pinned: false,
                appKeyStr: "__running_divider__"
            })
            for (let j = 0; j < root.unpinnedRunningApps.length; j++) {
                let uApp = root.unpinnedRunningApps[j]
                slots.push({
                    slotType: "app",
                    appName: String(uApp.name),
                    pinned: false,
                    appKeyStr: root.appKey(uApp)
                })
            }
        }

        let signature = slots.map(s => s.slotType + "|" + s.appKeyStr + "|" + s.pinned).join("\n")
        if (signature === root.dockModelSignature && dockModelInternal.count === slots.length)
            return
        root.dockModelSignature = signature

        // Actualización incremental, NUNCA clear()+append(): reconstruir
        // el modelo destruye todos los delegados, incluido el que está
        // ejecutando el gesto (p. ej. onReleased tras moveApp al soltar
        // un arrastre). Su contexto QML muere a mitad del handler y las
        // referencias siguientes a ids externos (root) dan
        // "ReferenceError: root is not defined" (Fase 1, Plasma real).
        // Con move/insert/remove los delegados existentes sobreviven.
        let slotKey = s => s.slotType + "|" + s.appKeyStr + "|" + s.pinned
        let desiredKeys = slots.map(slotKey)

        for (let r = dockModelInternal.count - 1; r >= 0; r--) {
            if (desiredKeys.indexOf(slotKey(dockModelInternal.get(r))) === -1)
                dockModelInternal.remove(r)
        }
        for (let k = 0; k < slots.length; k++) {
            let current = -1
            for (let j = k; j < dockModelInternal.count; j++) {
                if (slotKey(dockModelInternal.get(j)) === desiredKeys[k]) {
                    current = j
                    break
                }
            }
            if (current === -1) {
                dockModelInternal.insert(k, slots[k])
            } else {
                if (current !== k)
                    dockModelInternal.move(current, k, 1)
                if (dockModelInternal.get(k).appName !== slots[k].appName)
                    dockModelInternal.setProperty(k, "appName", slots[k].appName)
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

    // El reordenamiento por arrastre se aplica una sola vez al soltar
    // (moveApp): mover en vivo reconstruía el modelo y destruía el
    // delegado que estaba recibiendo el gesto.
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
        console.log("[MINATO Dock] quitar índice=" + index
            + " de " + root.apps.length + " fijadas")
        if (index < 0 || index >= root.apps.length) return
        let list = root.apps.slice()
        let removed = list.splice(index, 1)[0]
        root.apps = list
        root.appsRevision++
        root.syncDockModel()
        root.saveApps()
        if (removed)
            root.toastRequested("Quitada del Dock: " + removed.name, false)
    }

    function addApp(app) {
        let norm = root.sanitizeAppEntry(app)
        if (!norm) {
            console.log("[MINATO Dock] fijar: entrada inválida " + JSON.stringify(app))
            root.toastRequested("Entrada de aplicación inválida", true)
            return
        }
        console.log("[MINATO Dock] fijar: " + norm.name
            + " comando=" + norm.command.join(" "))
        if (root.apps.some(item => root.appKey(item) === root.appKey(norm) || item.name === norm.name)) {
            // Antes esto volvía en silencio y parecía que fijar no
            // hacía nada (Fase 1); ahora avisa.
            console.log("[MINATO Dock] fijar: ya estaba fijada " + norm.name)
            root.toastRequested("Ya está fijada en el Dock: " + norm.name, false)
            return
        }

        let list = root.apps.slice()
        list.push(norm)
        root.apps = list
        root.appsRevision++
        root.syncDockModel()
        root.saveApps()
        root.toastRequested("Fijada en el Dock: " + norm.name, false)
    }

    function launchAppEntry(app) {
        let norm = root.sanitizeAppEntry(app)
        if (!norm) {
            console.log("[MINATO Dock] abrir: entrada inválida " + JSON.stringify(app))
            root.toastRequested("No se pudo abrir: comando inválido", true)
            return
        }
        let appId = norm.desktopId || norm.wmClass || norm.command[0].split("/").pop()
        let args = ["/bin/bash", root.minatoActionScript, appId, "toggle", ...norm.command]
        console.log("[MINATO Dock] abrir: " + norm.name + " appId=" + appId
            + " comando=" + norm.command.join(" ")
            + " script=" + root.minatoActionScript)

        if (!appLauncher.running) {
            appLauncher.pendingAppName = norm.name
            appLauncher.command = args
            appLauncher.running = true
        } else {
            console.log("[MINATO Dock] abrir: lanzador ocupado, execDetached " + norm.name)
            Quickshell.execDetached(args)
        }
    }

    // Antes era el execDetached literal en los dos onClicked del Dock
    // (botón Inicio con clic derecho y botón «Menú KDE» del gestor).
    function toggleKickoff() {
        Quickshell.execDetached(["/bin/bash", root.kickoffScript])
    }

    // Lanzador MINATO estilo Kickoff (vive en Essentials, instancia
    // de Bar): se abre/cierra por IPC, como el atajo global.
    function toggleLauncher() {
        Quickshell.execDetached(["qs", "ipc", "call", "launcher", "toggle"])
    }

    // Antes era la guarda literal del botón «Recargar» del gestor.
    function rescanCatalog() {
        if (!catalogRescanRunner.running)
            catalogRescanRunner.running = true
    }

    Process {
        id: appLauncher
        property string pendingAppName: ""
        property string lastErr: ""
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                // Resultado de minato-action.sh (OK:launched/RESTORED/
                // MINIMIZED...) para cerrar el diagnóstico en el log.
                console.log("[MINATO Dock] resultado abrir "
                    + appLauncher.pendingAppName + ": " + this.text.trim())
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                appLauncher.lastErr = this.text.trim()
            }
        }
        onExited: (exitCode) => {
            console.log("[MINATO Dock] lanzador salió código=" + exitCode
                + " app=" + appLauncher.pendingAppName
                + (appLauncher.lastErr ? " err=" + appLauncher.lastErr : ""))
            if (exitCode !== 0) {
                let detail = appLauncher.lastErr
                if (detail.indexOf("ERR:not_found:") === 0)
                    root.toastRequested("No se encontró el ejecutable para " + appLauncher.pendingAppName, true)
                else
                    root.toastRequested("Error al abrir " + appLauncher.pendingAppName + " (código " + exitCode + ")", true)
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
                root.toastRequested("Catálogo universal actualizado", false)
            } else {
                root.toastRequested("No se pudo actualizar el catálogo", true)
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
        running: root.active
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
            root.toastRequested("apps.json corrupto; restaurando configuración segura...", true)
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
}
