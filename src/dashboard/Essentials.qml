// Essentials — lanzador estilo Kickoff y OSD (vista).
//
// El lanzador sigue la idea de las capturas de Josué del menú de
// KDE: avatar+nombre y «Buscar...» arriba; columna izquierda con
// Favoritos, Todas las aplicaciones y las categorías reales del
// catálogo .desktop; rejilla de favoritos/categoría a la derecha;
// abajo Aplicaciones/Lugares y acciones de sesión. Al escribir,
// resultados por categorías (Aplicaciones, Preferencias del
// sistema, Ventanas, Lugares, Portapapeles, Acciones y ayuda de
// MINATO y Calculadora), como el buscador universal anterior.
// Clic derecho en una app la fija/quita del Dock.
//
// Las notificaciones NO viven aquí: las muestra Plasma, como
// siempre (Josué pidió quitar las de MINATO).
//
// Sin comandos directos: aplicaciones/catálogo en DockService,
// usuario/lugares/ventanas/preferencias en LauncherService,
// portapapeles en ClipboardService, banderas en SettingsService,
// sesión en SessionService y OSD en OsdService. Lo instancia Bar
// (siempre vivo); se abre con el botón ⌕ de la barra, el botón
// Inicio del dock o IPC `qs ipc call launcher toggle`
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
    width: 0
    height: 0

    signal openTabRequested(int tab)

    property bool launcherOpen: false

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

    // Mismo catálogo, fijadas y lanzamiento que el dock.
    DockService {
        id: dockSvc
        active: root.launcherOpen
    }

    LauncherService {
        id: launcherSvc
        active: root.launcherOpen
    }

    // Historial del portapapeles (opt-in). Siempre vivo para
    // capturar copias con el lanzador cerrado.
    ClipboardService {
        id: clipSvc
        active: true
    }

    SettingsService {
        id: cfgSvc
        active: root.launcherOpen
    }

    SessionService {
        id: sessionSvc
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
        launcherWindow.query = ""
        launcherWindow.selected = 0
        launcherWindow.helpText = ""
        launcherWindow.confirmAction = ""
        launcherWindow.section = "apps"
        launcherWindow.category = "favorites"
        clipSvc.refresh()
        launcherSvc.refresh()
        root.launcherOpen = true
        focusTimer.restart()
    }

    function iconSource(icon) {
        let str = String(icon || "").trim()
        if (!str) return Quickshell.iconPath("application-x-executable")
        return str.startsWith("/") ? "file://" + str : Quickshell.iconPath(str)
    }

    Timer {
        id: focusTimer
        interval: 60
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    // ---------- Lanzador estilo Kickoff ----------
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
        property string helpText: ""
        // Acción de sesión/detener pendiente de confirmación.
        property string confirmAction: ""
        // "apps" | "places"
        property string section: "apps"
        // "favorites" | "all" | id de categoría freedesktop
        property string category: "favorites"

        readonly property bool searching: query.trim().length > 0

        function normalizeText(s) {
            return String(s || "").toLowerCase()
                .normalize("NFD").replace(/[\u0300-\u036f]/g, "")
        }

        function matches(q, text) {
            return q.length === 0 || normalizeText(text).indexOf(q) >= 0
        }

        // Categorías freedesktop -> nombre e icono como en Kickoff.
        // Solo se muestran las que existan en el catálogo real.
        readonly property var categoryDefs: [
            { id: "AudioVideo", label: "Multimedia", icon: "applications-multimedia" },
            { id: "Development", label: "Desarrollo", icon: "applications-development" },
            { id: "Education", label: "Ciencia y matemáticas", icon: "applications-education" },
            { id: "Game", label: "Juegos", icon: "applications-games" },
            { id: "Graphics", label: "Gráficos", icon: "applications-graphics" },
            { id: "Network", label: "Internet", icon: "applications-internet" },
            { id: "Office", label: "Oficina", icon: "applications-office" },
            { id: "Science", label: "Ciencia y matemáticas", icon: "applications-science" },
            { id: "Settings", label: "Preferencias", icon: "preferences-system" },
            { id: "System", label: "Sistema", icon: "applications-system" },
            { id: "Utility", label: "Utilidades", icon: "applications-utilities" }
        ]

        readonly property var visibleCategories: {
            let present = {}
            let all = dockSvc.catalog || []
            for (let i = 0; i < all.length; i++) {
                let cats = all[i].categories || []
                for (let j = 0; j < cats.length; j++)
                    present[cats[j]] = true
            }
            return categoryDefs.filter(c => present[c.id])
        }

        // Apps de la rejilla según sección/categoría elegida.
        readonly property var gridApps: {
            if (section !== "apps") return []
            if (category === "favorites")
                return dockSvc.apps || []
            let all = dockSvc.catalog || []
            if (category === "all")
                return all
            return all.filter(app => (app.categories || []).indexOf(category) >= 0)
        }

        function isPinned(app) {
            let key = dockSvc.appKey(app)
            return (dockSvc.apps || []).some(item =>
                dockSvc.appKey(item) === key || item.name === app.name)
        }

        function pinnedIndex(app) {
            let key = dockSvc.appKey(app)
            return (dockSvc.apps || []).findIndex(item =>
                dockSvc.appKey(item) === key || item.name === app.name)
        }

        function togglePin(app) {
            let idx = pinnedIndex(app)
            if (idx >= 0)
                dockSvc.removeApp(idx)
            else
                dockSvc.addApp(app)
        }

        // Calculadora segura: parser propio, sin eval.
        function calcResult(expr) {
            let s = String(expr || "").replace(/\s+/g, "").replace(/,/g, ".")
            if (!/^[0-9+\-*\/%().]+$/.test(s)) return null
            if (!/[0-9]/.test(s) || !/[+\-*\/%]/.test(s.slice(1))) return null
            let pos = 0
            function parseExpr() {
                let v = parseTerm()
                while (s[pos] === "+" || s[pos] === "-") {
                    let op = s[pos++]
                    let r = parseTerm()
                    v = op === "+" ? v + r : v - r
                }
                return v
            }
            function parseTerm() {
                let v = parseFactor()
                while (s[pos] === "*" || s[pos] === "/" || s[pos] === "%") {
                    let op = s[pos++]
                    let r = parseFactor()
                    v = op === "*" ? v * r : (op === "/" ? v / r : v % r)
                }
                return v
            }
            function parseFactor() {
                if (s[pos] === "-") { pos++; return -parseFactor() }
                if (s[pos] === "+") { pos++; return parseFactor() }
                if (s[pos] === "(") {
                    pos++
                    let v = parseExpr()
                    if (s[pos] !== ")") throw "paren"
                    pos++
                    return v
                }
                let start = pos
                while (pos < s.length && /[0-9.]/.test(s[pos])) pos++
                if (start === pos) throw "num"
                return parseFloat(s.slice(start, pos))
            }
            try {
                let v = parseExpr()
                if (pos !== s.length || !isFinite(v)) return null
                return Math.round(v * 1e10) / 1e10
            } catch (e) {
                return null
            }
        }

        // Módulos de Preferencias del sistema (kcmshell6 <id>).
        function settingsItems() {
            return [
                { module: "kcm_workspace", title: "Comportamiento general",
                  subtitle: "Configurar el comportamiento general del espacio de trabajo",
                  keywords: "comportamiento general espacio trabajo escritorio" },
                { module: "kcm_kwinoptions", title: "Comportamiento de las ventanas",
                  subtitle: "Configurar las acciones y el comportamiento de las ventanas",
                  keywords: "ventanas comportamiento kwin foco" },
                { module: "kcm_kwinrules", title: "Reglas de las ventanas",
                  subtitle: "Comportamiento de ventanas individuales",
                  keywords: "reglas ventanas kwin" },
                { module: "kcm_style", title: "Estilo de las aplicaciones",
                  subtitle: "Configurar el estilo y el comportamiento de las aplicaciones",
                  keywords: "estilo apariencia tema aplicaciones" },
                { module: "kcm_wallpaper", title: "Fondo de escritorio",
                  subtitle: "Elegir la imagen de fondo",
                  keywords: "fondo escritorio wallpaper imagen" },
                { module: "kcm_display", title: "Pantalla",
                  subtitle: "Resolución, escala y orientación",
                  keywords: "pantalla monitor resolucion escala brillo" },
                { module: "kcm_sound", title: "Sonido",
                  subtitle: "Dispositivos y volumen del sistema",
                  keywords: "sonido audio volumen altavoces" },
                { module: "kcm_networkmanagement", title: "Redes",
                  subtitle: "Wi-Fi y conexiones de red",
                  keywords: "red wifi internet conexiones" },
                { module: "kcm_bluetooth", title: "Bluetooth",
                  subtitle: "Dispositivos Bluetooth",
                  keywords: "bluetooth dispositivos" },
                { module: "kcm_keyboard", title: "Teclado",
                  subtitle: "Distribución y repetición de teclas",
                  keywords: "teclado distribucion idioma" },
                { module: "kcm_mouse", title: "Ratón",
                  subtitle: "Velocidad y botones del ratón",
                  keywords: "raton mouse puntero" },
                { module: "kcm_touchpad", title: "Panel táctil",
                  subtitle: "Gestos y toques del touchpad",
                  keywords: "touchpad panel tactil gestos" },
                { module: "kcm_powerdevilprofilesconfig", title: "Energía",
                  subtitle: "Perfiles y ahorro de energía",
                  keywords: "energia bateria ahorro suspension" },
                { module: "kcm_users", title: "Usuarios",
                  subtitle: "Cuentas de usuario",
                  keywords: "usuarios cuentas avatar" },
                { module: "kcm_autostart", title: "Inicio automático",
                  subtitle: "Aplicaciones que arrancan con la sesión",
                  keywords: "inicio automatico arranque autostart" },
                { module: "kcm_keys", title: "Atajos",
                  subtitle: "Atajos de teclado del sistema",
                  keywords: "atajos teclado shortcuts" },
                { module: "kcm_notifications", title: "Notificaciones de Plasma",
                  subtitle: "Avisos y OSD de Plasma",
                  keywords: "notificaciones plasma avisos osd" }
            ]
        }

        function actionItems() {
            let tabs = ["Inicio", "Música", "Brillo", "Wi-Fi", "Bluetooth", "Ajustes"]
            let items = []
            for (let i = 0; i < tabs.length; i++) {
                items.push({
                    kind: "tab", tab: i, glyph: "▦",
                    title: "Abrir " + tabs[i],
                    subtitle: "Pestaña del Centro de Control",
                    keywords: "abrir modulo pestaña centro control " + tabs[i]
                })
            }
            items.push(
                { kind: "toggle-bar", glyph: "⇕",
                  title: (cfgSvc.barAutoHide ? "Desactivar" : "Activar") + " auto-ocultar barra superior",
                  subtitle: "Ahora: " + (cfgSvc.barAutoHide ? "activado" : "desactivado"),
                  keywords: "barra superior auto ocultar esconder" },
                { kind: "toggle-dock", glyph: "⇕",
                  title: (cfgSvc.dockAutoHide ? "Desactivar" : "Activar") + " auto-ocultar Dock",
                  subtitle: "Ahora: " + (cfgSvc.dockAutoHide ? "activado" : "desactivado"),
                  keywords: "dock auto ocultar esconder barra inferior" },
                { kind: "toggle-osd", glyph: "🔊",
                  title: (cfgSvc.osdEnabled ? "Desactivar" : "Activar") + " OSD de MINATO",
                  subtitle: "Aviso al cambiar volumen/brillo · ahora: "
                      + (cfgSvc.osdEnabled ? "activado" : "desactivado"),
                  keywords: "osd volumen brillo aviso flotante" },
                { kind: "stop", glyph: "⏻", title: "Detener MINATO",
                  subtitle: "Cierra barra, dock y Centro de Control",
                  keywords: "detener cerrar salir apagar minato shell" },
                { kind: "help", glyph: "?", title: "Ayuda: atajo del lanzador",
                  subtitle: "Cómo abrir este lanzador con el teclado",
                  keywords: "ayuda atajo lanzador buscador meta espacio teclado",
                  help: "Atajo recomendado: Meta+Espacio. Créalo en Preferencias de Plasma → Atajos personalizados con el comando: qs ipc call launcher toggle" },
                { kind: "help", glyph: "?", title: "Ayuda: portapapeles e historial",
                  subtitle: "Privacidad y cómo se guarda",
                  keywords: "ayuda portapapeles historial privacidad copiar pegar",
                  help: "El historial es opt-in (Ajustes → «Historial del portapapeles»), guarda máx. 30 textos solo en ~/.cache/minato-nexus y nada sale del equipo. Si copias una contraseña con el historial activo quedará guardada: límpialo desde aquí buscando «limpiar portapapeles»." },
                { kind: "readme", glyph: "📖", title: "Abrir documentación (README)",
                  subtitle: "Guía completa de MINATO-NEXUS",
                  keywords: "ayuda documentacion readme manual guia" }
            )
            return items
        }

        // Resultados de búsqueda por categorías (como Kickoff).
        readonly property var displayItems: {
            let q = normalizeText(query).trim()
            let out = []
            let sel = 0
            function header(text) { out.push({ kind: "header", title: text, sel: -1 }) }
            function push(item) { item.sel = sel++; out.push(item) }
            if (q.length === 0) return out

            let calc = calcResult(query)
            if (calc !== null) {
                header("Calculadora")
                push({ kind: "calc", glyph: "=", title: query.trim() + " = " + calc,
                       subtitle: "Enter copia el resultado", value: String(calc) })
            }

            let all = dockSvc.catalog || []
            let apps = all.filter(app =>
                normalizeText(app.name).indexOf(q) >= 0
                || normalizeText(app.genericName).indexOf(q) >= 0)
            apps.sort((a, b) => {
                let as = normalizeText(a.name).indexOf(q) === 0 ? 0 : 1
                let bs = normalizeText(b.name).indexOf(q) === 0 ? 0 : 1
                return as - bs
            })
            apps = apps.slice(0, 6)
            if (apps.length > 0) {
                header("Aplicaciones")
                for (let i = 0; i < apps.length; i++)
                    push({ kind: "app", app: apps[i], title: apps[i].name,
                           subtitle: String(apps[i].genericName || ""),
                           icon: apps[i].icon })
            }

            let prefs = settingsItems().filter(s =>
                matches(q, s.title + " " + s.subtitle + " " + s.keywords))
            prefs = prefs.slice(0, 5)
            if (prefs.length > 0) {
                header("Preferencias del sistema")
                for (let i = 0; i < prefs.length; i++)
                    push({ kind: "settings", module: prefs[i].module,
                           glyph: "⚙", title: prefs[i].title,
                           subtitle: prefs[i].subtitle })
            }

            let wins = (launcherSvc.windows || []).filter(w =>
                matches(q, w.title + " " + w.resourceClass))
            wins = wins.slice(0, 4)
            if (wins.length > 0) {
                header("Ventanas")
                for (let i = 0; i < wins.length; i++)
                    push({ kind: "window", win: wins[i], icon: wins[i].icon,
                           title: wins[i].title,
                           subtitle: "Enter enfoca la ventana" })
            }

            let places = (launcherSvc.places || []).filter(pl =>
                matches(q, pl.name + " " + pl.path + " lugares carpetas"))
            if (places.length > 0) {
                header("Lugares")
                for (let i = 0; i < places.length; i++)
                    push({ kind: "place", place: places[i], icon: places[i].icon,
                           title: places[i].name, subtitle: places[i].path })
            }

            let clipQuery = "portapapeles pegar copiar clipboard historial".indexOf(q) >= 0
                || q.indexOf("porta") >= 0 || q.indexOf("pegar") >= 0
            if (!clipSvc.enabled) {
                if (clipQuery) {
                    header("Portapapeles")
                    push({ kind: "enable-clip", glyph: "📋",
                           title: "Activar historial del portapapeles",
                           subtitle: "Opt-in: guarda textos copiados solo en este equipo" })
                }
            } else {
                let entries = (clipSvc.history || []).filter(e =>
                    normalizeText(e).indexOf(q) >= 0 || clipQuery)
                entries = entries.slice(0, 5)
                if (entries.length > 0 || clipQuery) {
                    header("Portapapeles")
                    for (let i = 0; i < entries.length; i++) {
                        let oneLine = String(entries[i]).replace(/\s+/g, " ").trim()
                        push({ kind: "clip", glyph: "📋", text: entries[i],
                               title: oneLine.length > 70 ? oneLine.slice(0, 70) + "…" : oneLine,
                               subtitle: "Enter copia de nuevo" })
                    }
                    if ((clipQuery || q.indexOf("limpiar") >= 0)
                            && (clipSvc.history || []).length > 0) {
                        push({ kind: "clear-clip", glyph: "🗑",
                               title: "Limpiar historial del portapapeles",
                               subtitle: "Borra los textos guardados en este equipo" })
                    }
                }
            }

            let actions = actionItems().filter(a =>
                matches(q, a.title + " " + a.keywords))
            actions = actions.slice(0, 8)
            if (actions.length > 0) {
                header("Acciones y ayuda de MINATO")
                for (let i = 0; i < actions.length; i++)
                    push(actions[i])
            }
            return out
        }

        readonly property int resultCount: {
            if (!searching)
                return section === "places"
                    ? (launcherSvc.places || []).length
                    : gridApps.length
            let n = 0
            for (let i = 0; i < displayItems.length; i++)
                if (displayItems[i].sel >= 0) n++
            return n
        }

        function selectedItem() {
            for (let i = 0; i < displayItems.length; i++)
                if (displayItems[i].sel === selected) return displayItems[i]
            return null
        }

        function activateApp(app) {
            root.launcherOpen = false
            dockSvc.launchAppEntry(app)
        }

        function activateSelected() {
            if (!searching) {
                if (section === "places") {
                    let pl = (launcherSvc.places || [])[selected]
                    if (pl) {
                        root.launcherOpen = false
                        launcherSvc.openPlace(pl.path)
                    }
                } else {
                    let app = gridApps[selected]
                    if (app) activateApp(app)
                }
                return
            }
            let item = selectedItem()
            if (!item) return
            if (item.kind === "help") {
                helpText = item.help || ""
                return
            }
            if (item.kind === "stop" && confirmAction !== "stop") {
                confirmAction = "stop"
                helpText = "¿Seguro? Pulsa Enter otra vez para detener MINATO, o Esc para cancelar."
                return
            }
            root.launcherOpen = false
            switch (item.kind) {
            case "app": dockSvc.launchAppEntry(item.app); break
            case "settings": launcherSvc.openSettingsModule(item.module); break
            case "window": launcherSvc.focusWindow(item.win); break
            case "place": launcherSvc.openPlace(item.place.path); break
            case "clip": clipSvc.copyEntry(item.text); break
            case "calc": clipSvc.copyEntry(item.value); break
            case "clear-clip": clipSvc.clearHistory(); break
            case "enable-clip":
                cfgSvc.setClipboardHistoryEnabled(true)
                clipSvc.refresh()
                break
            case "tab": root.openTabRequested(item.tab); break
            case "toggle-bar": cfgSvc.setBarAutoHide(!cfgSvc.barAutoHide); break
            case "toggle-dock": cfgSvc.setDockAutoHide(!cfgSvc.dockAutoHide); break
            case "toggle-osd": cfgSvc.setOsdEnabled(!cfgSvc.osdEnabled); break
            case "readme": cfgSvc.openReadme(); break
            case "stop": cfgSvc.stopShell(); break
            }
        }

        // Sesión (pie del lanzador): primer clic pide confirmación
        // en las destructivas, segundo ejecuta.
        function sessionAction(action) {
            if (action === "lock") {
                root.launcherOpen = false
                sessionSvc.lock()
                return
            }
            if (confirmAction !== action) {
                confirmAction = action
                let labels = { suspend: "suspender (Reposo)",
                               reboot: "reiniciar", poweroff: "apagar",
                               logout: "cerrar sesión" }
                helpText = "¿Seguro que quieres " + (labels[action] || action)
                    + "? Pulsa otra vez para confirmar, o Esc para cancelar."
                return
            }
            root.launcherOpen = false
            if (action === "suspend") sessionSvc.suspend()
            else if (action === "reboot") sessionSvc.reboot()
            else if (action === "poweroff") sessionSvc.poweroff()
            else if (action === "logout") sessionSvc.logout()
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
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 96
            width: Math.min(880, parent.width - 32)
            height: Math.min(580, parent.height - 130)
            radius: 18
            color: "#FA0D1120"
            border.width: 1
            border.color: "#66BF6BFF"
            clip: true

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // Cabecera: avatar + nombre + Buscar (como Kickoff)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 16
                    spacing: 12

                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        radius: 19
                        color: "#1B2E4D"
                        border.width: 1
                        border.color: "#66BF6BFF"
                        clip: true
                        Image {
                            anchors.fill: parent
                            visible: launcherSvc.avatarPath.length > 0
                            source: launcherSvc.avatarPath.length > 0
                                ? "file://" + launcherSvc.avatarPath : ""
                            fillMode: Image.PreserveAspectCrop
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: launcherSvc.avatarPath.length === 0
                            text: (launcherSvc.userName || "M").charAt(0).toUpperCase()
                            color: Theme.accentElectric
                            font.pixelSize: 16
                            font.bold: true
                        }
                    }
                    Text {
                        text: launcherSvc.userName || "Usuario"
                        color: Theme.textPrimary
                        font.pixelSize: 15
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        Layout.preferredWidth: Math.min(420, launcherCard.width * 0.48)
                        Layout.preferredHeight: 38
                        radius: 10
                        color: "#161C30"
                        border.width: 1
                        border.color: searchInput.activeFocus ? "#88BF6BFF" : "#332E9BFF"
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8
                            Text { text: "⌕"; color: Theme.accentElectric; font.pixelSize: 17 }
                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                text: launcherWindow.query
                                color: Theme.textPrimary
                                font.pixelSize: 15
                                clip: true
                                onTextChanged: {
                                    launcherWindow.query = text
                                    launcherWindow.selected = 0
                                    launcherWindow.helpText = ""
                                    launcherWindow.confirmAction = ""
                                }
                                Keys.onEscapePressed: root.launcherOpen = false
                                Keys.onDownPressed: launcherWindow.selected =
                                    Math.min(launcherWindow.resultCount - 1,
                                             launcherWindow.selected + (launcherWindow.searching ? 1 : 4))
                                Keys.onUpPressed: launcherWindow.selected =
                                    Math.max(0, launcherWindow.selected - (launcherWindow.searching ? 1 : 4))
                                Keys.onRightPressed: {
                                    if (!launcherWindow.searching)
                                        launcherWindow.selected = Math.min(
                                            launcherWindow.resultCount - 1,
                                            launcherWindow.selected + 1)
                                }
                                Keys.onLeftPressed: {
                                    if (!launcherWindow.searching)
                                        launcherWindow.selected = Math.max(
                                            0, launcherWindow.selected - 1)
                                }
                                Keys.onReturnPressed: launcherWindow.activateSelected()
                                Keys.onEnterPressed: launcherWindow.activateSelected()
                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: searchInput.text.length === 0
                                    text: "Buscar..."
                                    color: Theme.textMuted
                                    font.pixelSize: 14
                                }
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#262E9BFF" }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: visible ? 8 : 0
                    visible: launcherWindow.helpText.length > 0
                    wrapMode: Text.Wrap
                    text: launcherWindow.helpText
                    color: Theme.accentElectric
                    font.pixelSize: 12
                }

                // Cuerpo: categorías | contenido
                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 0

                    // Columna de categorías
                    ColumnLayout {
                        Layout.preferredWidth: 232
                        Layout.fillHeight: true
                        Layout.margins: 10
                        spacing: 2

                        Repeater {
                            model: {
                                let rows = [
                                    { id: "favorites", label: "Favoritos", icon: "starred" },
                                    { id: "all", label: "Todas las aplicaciones", icon: "applications-all" }
                                ]
                                return rows.concat(launcherWindow.visibleCategories)
                            }
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                radius: 9
                                readonly property bool current:
                                    !launcherWindow.searching
                                    && launcherWindow.section === "apps"
                                    && launcherWindow.category === modelData.id
                                color: current ? "#2E1B2E4D"
                                    : (catMouse.containsMouse ? "#1AFFFFFF" : "transparent")
                                border.width: 1
                                border.color: current ? "#66BF6BFF" : "transparent"
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    spacing: 10
                                    IconImage {
                                        source: root.iconSource(modelData.icon)
                                        implicitSize: 20
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.label
                                        color: Theme.textPrimary
                                        font.pixelSize: 13
                                        font.bold: current
                                    }
                                }
                                MouseArea {
                                    id: catMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        launcherWindow.section = "apps"
                                        launcherWindow.category = modelData.id
                                        launcherWindow.selected = 0
                                        searchInput.text = ""
                                    }
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: "Clic derecho en una app: fijar/quitar del Dock"
                            color: Theme.textMuted
                            font.pixelSize: 10
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        color: "#262E9BFF"
                    }

                    // Contenido derecho
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        // Rejilla de aplicaciones / lugares
                        GridView {
                            id: appsGrid
                            anchors.fill: parent
                            anchors.margins: 14
                            visible: !launcherWindow.searching
                            clip: true
                            cellWidth: Math.max(118, Math.floor(width / 4))
                            cellHeight: 104
                            model: launcherWindow.section === "places"
                                ? (launcherSvc.places || [])
                                : launcherWindow.gridApps
                            delegate: Item {
                                required property var modelData
                                required property int index
                                width: appsGrid.cellWidth
                                height: appsGrid.cellHeight
                                readonly property bool isPlace:
                                    launcherWindow.section === "places"

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    radius: 14
                                    color: index === launcherWindow.selected
                                        ? "#2E1B2E4D"
                                        : (cellMouse.containsMouse ? "#1AFFFFFF" : "transparent")
                                    border.width: 1
                                    border.color: index === launcherWindow.selected
                                        ? "#66BF6BFF" : "transparent"

                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        width: parent.width - 12
                                        spacing: 6
                                        IconImage {
                                            Layout.alignment: Qt.AlignHCenter
                                            source: root.iconSource(modelData.icon)
                                            implicitSize: 44
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            maximumLineCount: 2
                                            wrapMode: Text.Wrap
                                            text: modelData.name || ""
                                            color: Theme.textPrimary
                                            font.pixelSize: 12
                                        }
                                    }
                                    // Marca de fijada en el Dock
                                    Text {
                                        visible: !isPlace && launcherWindow.isPinned(modelData)
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 6
                                        text: "★"
                                        color: Theme.accentElectric
                                        font.pixelSize: 12
                                    }
                                    MouseArea {
                                        id: cellMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: launcherWindow.selected = index
                                        onClicked: function(mouse) {
                                            launcherWindow.selected = index
                                            if (mouse.button === Qt.RightButton) {
                                                if (!isPlace)
                                                    launcherWindow.togglePin(modelData)
                                            } else {
                                                launcherWindow.activateSelected()
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !launcherWindow.searching
                                && launcherWindow.resultCount === 0
                            text: launcherWindow.section === "places"
                                ? "Sin lugares disponibles"
                                : "Sin aplicaciones en esta categoría"
                            color: Theme.textMuted
                            font.pixelSize: 13
                        }

                        // Resultados de búsqueda
                        ListView {
                            id: resultsList
                            anchors.fill: parent
                            anchors.margins: 10
                            visible: launcherWindow.searching
                            clip: true
                            spacing: 2
                            model: launcherWindow.displayItems
                            delegate: Item {
                                required property var modelData
                                width: resultsList.width
                                implicitHeight: modelData.kind === "header" ? 26 : 48

                                Text {
                                    visible: modelData.kind === "header"
                                    anchors.left: parent.left
                                    anchors.leftMargin: 10
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 3
                                    text: modelData.kind === "header" ? modelData.title : ""
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Rectangle {
                                    visible: modelData.kind !== "header"
                                    anchors.fill: parent
                                    radius: 11
                                    color: modelData.sel === launcherWindow.selected
                                        ? "#2E1B2E4D" : "transparent"
                                    border.width: 1
                                    border.color: modelData.sel === launcherWindow.selected
                                        ? "#66BF6BFF" : "transparent"
                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 10
                                        anchors.rightMargin: 10
                                        spacing: 10
                                        IconImage {
                                            visible: ["app", "window", "place"].indexOf(modelData.kind) >= 0
                                            source: root.iconSource(modelData.icon)
                                            implicitSize: 30
                                        }
                                        Rectangle {
                                            visible: ["app", "window", "place"].indexOf(modelData.kind) < 0
                                            Layout.preferredWidth: 30
                                            Layout.preferredHeight: 30
                                            radius: 8
                                            color: "#161C30"
                                            border.width: 1
                                            border.color: "#552E9BFF"
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.glyph || "•"
                                                color: Theme.accentElectric
                                                font.pixelSize: 13
                                            }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 0
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: modelData.title || ""
                                                color: Theme.textPrimary
                                                font.pixelSize: 13
                                                font.bold: modelData.sel === launcherWindow.selected
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                visible: String(modelData.subtitle || "").length > 0
                                                elide: Text.ElideRight
                                                text: modelData.subtitle || ""
                                                color: Theme.textMuted
                                                font.pixelSize: 10
                                            }
                                        }
                                        Text {
                                            visible: modelData.sel === launcherWindow.selected
                                            text: "↵"
                                            color: Theme.accentElectric
                                            font.pixelSize: 13
                                        }
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        onEntered: launcherWindow.selected = modelData.sel
                                        onClicked: function(mouse) {
                                            launcherWindow.selected = modelData.sel
                                            if (mouse.button === Qt.RightButton
                                                    && modelData.kind === "app")
                                                launcherWindow.togglePin(modelData.app)
                                            else
                                                launcherWindow.activateSelected()
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 48
                            horizontalAlignment: Text.AlignHCenter
                            visible: launcherWindow.searching
                                && launcherWindow.resultCount === 0
                            wrapMode: Text.Wrap
                            text: "Sin resultados para «" + launcherWindow.query
                                + "». Prueba con una app (firefox), preferencias (ventanas), "
                                + "el portapapeles, ayuda, o una cuenta (15*3)."
                            color: Theme.textMuted
                            font.pixelSize: 12
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#262E9BFF" }

                // Pie: Aplicaciones/Lugares + sesión (como Kickoff)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 12
                    spacing: 8

                    Repeater {
                        model: [
                            { id: "apps", label: "Aplicaciones", icon: "applications-all" },
                            { id: "places", label: "Lugares", icon: "folder" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredWidth: 150
                            Layout.preferredHeight: 38
                            radius: 10
                            readonly property bool current:
                                launcherWindow.section === modelData.id
                                && !launcherWindow.searching
                            color: current ? "#2E1B2E4D" : "transparent"
                            border.width: 1
                            border.color: current ? "#66BF6BFF" : "transparent"
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 8
                                IconImage {
                                    source: root.iconSource(modelData.icon)
                                    implicitSize: 18
                                }
                                Text {
                                    text: modelData.label
                                    color: Theme.textPrimary
                                    font.pixelSize: 13
                                    font.bold: current
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    launcherWindow.section = modelData.id
                                    launcherWindow.selected = 0
                                    searchInput.text = ""
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Repeater {
                        model: [
                            { id: "suspend", label: "Reposo", icon: "system-suspend" },
                            { id: "reboot", label: "Reiniciar", icon: "system-reboot" },
                            { id: "poweroff", label: "Apagar", icon: "system-shutdown" },
                            { id: "logout", label: "Sesión", icon: "system-log-out" },
                            { id: "lock", label: "Bloquear", icon: "system-lock-screen" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            Layout.preferredWidth: 104
                            Layout.preferredHeight: 38
                            radius: 10
                            color: launcherWindow.confirmAction === modelData.id
                                ? "#33FF4D7E" : "transparent"
                            border.width: 1
                            border.color: launcherWindow.confirmAction === modelData.id
                                ? "#88FF4D7E" : "transparent"
                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6
                                IconImage {
                                    source: root.iconSource(modelData.icon)
                                    implicitSize: 18
                                }
                                Text {
                                    text: modelData.label
                                    color: Theme.textPrimary
                                    font.pixelSize: 12
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: launcherWindow.sessionAction(modelData.id)
                            }
                        }
                    }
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
