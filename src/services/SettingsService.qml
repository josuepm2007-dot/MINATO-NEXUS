// SettingsService — capa de servicios QML (Fase 5), extraído de SettingsTab.
//
// Instancia por consumidor, NO singleton: la pestaña Ajustes crea la suya y
// liga `active` a su `visible`, así el sondeo de estado (4000 ms,
// triggeredOnStart) corre solo con Ajustes visible, igual que antes. El
// inhibidor de cafeína NO depende de `active`: sigue ligado a caffeineOn
// (la instancia vive aunque la pestaña se oculte), como el Process original.
//
// Sin UI: solo estado, procesos, temporizador, parseo y acciones de sistema
// (mismos comandos, intervalos y textos que tenía la pestaña): perfil de
// energía, Hz/modos del panel interno (kscreen-doctor), luz de teclado,
// touchpad/tap, cafeína (systemd-inhibit), tema claro/oscuro, wallpaper,
// banderas dock-autohide/panel-pinned, limpiar caché, suspender, recargar
// shell y launchApp. statusHint vive aquí porque lo escriben las propias
// acciones (incluidos sus retornos de error) y la pestaña solo lo muestra,
// como el texto de estado de los demás servicios de la Fase 5; excepción:
// el hint de setDockAutoHide/setDashboardPinned lo asigna la pestaña tras
// emitir su señal, para conservar el orden original
// (estado -> escritura -> señal -> hint).
//
// dockAutoHide/dashboardPinned son estado leído y viven aquí; la pestaña los
// expone con property alias (MainDashboard los sigue ligando igual) y las
// señales dockAutoHideToggled/dashboardPinnedToggled siguen saliendo de la
// pestaña: el lector emite dockAutoHideRead/dashboardPinnedRead solo cuando
// el valor cambia (tras asignarlo, como antes) y la pestaña las reemite.
// selectedWall es selección visual y queda en la pestaña: su
// applyWallpaperFile marca la selección y delega aquí el comando.
//
// Duplicaciones detectadas (deuda, NO unificadas porque ningún comando
// coincide exactamente): suspender aquí es Process ["systemctl","suspend"]
// vía detachedLauncher; en SessionService es ["bash","-lc","systemctl
// suspend"]. Las banderas dock/panel también las lee MainDashboard al
// arrancar (prefsReader en SessionService) y panel-pinned la escribe su
// togglePinned con el mismo literal que setDashboardPinned de aquí.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // true mientras la pestaña consumidora está visible; gobierna el sondeo.
    property bool active: false

    // El lector detectó un cambio de bandera (ya asignado); la pestaña
    // reemite su señal pública en el mismo orden que antes.
    signal dockAutoHideRead(bool enabled)
    signal barAutoHideRead(bool enabled)
    signal dashboardPinnedRead(bool pinned)

    // Panel interno detectado con kscreen-doctor; MINATO_DISPLAY_RESOLUTION
    // y MINATO_REFRESH_RATES (csv, def. 60,48) actúan como respaldo.
    property string energyProfile: "balanced"
    property int refreshRateHz: 0
    property string edpOutput: ""
    readonly property string displayResolutionEnv: String(Quickshell.env("MINATO_DISPLAY_RESOLUTION") || "").trim()
    readonly property string configuredResolution: /^[0-9]{3,5}x[0-9]{3,5}$/.test(displayResolutionEnv) ? displayResolutionEnv : ""
    readonly property string refreshRatesEnv: String(Quickshell.env("MINATO_REFRESH_RATES") || "").trim()
    property string displayResolution: configuredResolution
    property var refreshRates: parseRefreshRates(refreshRatesEnv)
    property string freeDiskLabel: "32 GB libres"
    property int kbdLevel: 1 // 0 = Off, 1 = 50%, 2 = 100%
    property bool hasKbdBacklight: false
    property bool touchpadEnabled: true
    property bool touchpadTap: true
    property string touchpadPath: ""
    property bool caffeineOn: false
    property bool darkMode: true
    property bool dockAutoHide: false
    property bool barAutoHide: false
    property bool osdEnabled: false
    property bool clipboardHistoryEnabled: false
    property bool dashboardPinned: false
    property string statusHint: ""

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
            "EDP=$(printf '%s\\n' \"$KS\" | awk '/^Output:/{if($3 ~ /^(eDP|LVDS|DSI)/){print $3; exit}}'); " +
            "MODES=$(printf '%s\\n' \"$KS\" | awk '/^Output:/{cur=($3 ~ /^(eDP|LVDS|DSI)/)} cur && /Modes:/{sub(/^[^:]*:/,\"\"); print; exit}'); " +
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
            "DOCKHIDE=0; { [ -f \"$HOME/.config/minato-nexus/dock-autohide\" ] || [ -f \"$HOME/.config/minato-dock-autohide\" ]; } && DOCKHIDE=1; " +
            "PINNED=0; { [ -f \"$HOME/.config/minato-nexus/panel-pinned\" ] || [ -f \"$HOME/.config/minato-panel-pinned\" ]; } && PINNED=1; " +
            "BARHIDE=0; [ -f \"$HOME/.config/minato-nexus/bar-autohide\" ] && BARHIDE=1; " +
            "OSD=0; [ -f \"$HOME/.config/minato-nexus/osd-enabled\" ] && OSD=1; " +
            "CLIP=0; [ -f \"$HOME/.config/minato-nexus/clipboard-history-enabled\" ] && CLIP=1; " +
            "echo \"$PWR|$EDP|$FREE|$KBDSUP|$KBD|$TPATH|$TPEN|$TPTAP|$DARK|$DOCKHIDE|$PINNED|$MODES|$BARHIDE|$NOTIF|$OSD|$CLIP\""
        ]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                var p = line.trim().split("|")
                if (p.length < 9) return
                if (p[0]) root.energyProfile = p[0]
                root.edpOutput = p[1] || ""
                root.applyDisplayModes(p.length >= 12 ? p[11] : "")
                root.freeDiskLabel = (p[2] || "32") + " GB libres"
                root.hasKbdBacklight = (p[3] === "1")
                var kbdPct = parseInt(p[4]) || 0
                root.kbdLevel = kbdPct === 0 ? 0 : (kbdPct <= 60 ? 1 : 2)
                root.touchpadPath = p[5] || ""
                root.touchpadEnabled = (p[6] !== "false")
                root.touchpadTap = (p[7] !== "false")
                root.darkMode = (p[8] !== "0")
                if (p.length >= 11) {
                    var nextHide = (p[9] === "1")
                    var nextPin = (p[10] === "1")
                    if (root.dockAutoHide !== nextHide) {
                        root.dockAutoHide = nextHide
                        root.dockAutoHideRead(nextHide)
                    }
                    if (root.dashboardPinned !== nextPin) {
                        root.dashboardPinned = nextPin
                        root.dashboardPinnedRead(nextPin)
                    }
                    if (p.length >= 13) {
                        var nextBarHide = (p[12] === "1")
                        if (root.barAutoHide !== nextBarHide) {
                            root.barAutoHide = nextBarHide
                            root.barAutoHideRead(nextBarHide)
                        }
                    }
                    if (p.length >= 14)
                        root.osdEnabled = (p[13] === "1")
                    if (p.length >= 15)
                        root.clipboardHistoryEnabled = (p[14] === "1")
                }
            }
        }
    }

    Timer {
        interval: 4000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: stateReader.running = true
    }

    function setEnergyProfile(profile) {
        root.energyProfile = profile
        actionRunner.command = ["powerprofilesctl", "set", profile]
        actionRunner.running = true
    }

    function parseRefreshRates(csv) {
        var out = []
        var parts = String(csv || "").split(",")
        for (var i = 0; i < parts.length && out.length < 3; i++) {
            var n = parseInt(String(parts[i]).trim(), 10)
            if (!isNaN(n) && n > 0 && n <= 1000 && out.indexOf(n) < 0)
                out.push(n)
        }
        return out.length > 0 ? out : [60, 48]
    }

    // Modos de la salida interna según kscreen-doctor, p. ej.
    // "1:2560x1600@165.00*! 2:2560x1600@60.00" (* = modo actual).
    function applyDisplayModes(modesLine) {
        var tokens = String(modesLine || "").trim().split(/\s+/)
        var ratesByRes = {}
        var currentRes = ""
        var currentHz = 0
        for (var i = 0; i < tokens.length; i++) {
            var m = tokens[i].match(/([0-9]+x[0-9]+)@([0-9]+(?:\.[0-9]+)?)(.*)$/)
            if (!m) continue
            var hz = Math.round(parseFloat(m[2]))
            if (hz <= 0) continue
            if (!ratesByRes[m[1]]) ratesByRes[m[1]] = []
            if (ratesByRes[m[1]].indexOf(hz) < 0) ratesByRes[m[1]].push(hz)
            if (m[3].indexOf("*") >= 0) {
                currentRes = m[1]
                currentHz = hz
            }
        }
        if (currentRes.length > 0) {
            root.displayResolution = currentRes
            root.refreshRateHz = currentHz
        } else if (root.configuredResolution.length > 0) {
            root.displayResolution = root.configuredResolution
        }
        var rates = root.displayResolution.length > 0 ? (ratesByRes[root.displayResolution] || []) : []
        if (rates.length > 0) {
            rates = rates.slice().sort(function(a, b) { return b - a })
            if (currentHz > 0 && rates.slice(0, 3).indexOf(currentHz) < 0)
                rates = rates.slice(0, 2).concat([currentHz]).sort(function(a, b) { return b - a })
            root.refreshRates = rates.slice(0, 3)
        } else {
            root.refreshRates = root.parseRefreshRates(root.refreshRatesEnv)
        }
    }

    function setRefreshRate(hz) {
        var outName = root.edpOutput
        var res = root.displayResolution || root.configuredResolution
        if (!outName || !/^[0-9]+x[0-9]+$/.test(res)) {
            root.statusHint = "Panel interno no detectado; revisa MINATO_DISPLAY_RESOLUTION"
            return
        }
        root.refreshRateHz = hz
        actionRunner.command = [
            "sh", "-c",
            "kscreen-doctor \"output.$1.mode.$2@$3\" 2>/dev/null || true",
            "_", String(outName), String(res), String(hz)
        ]
        actionRunner.running = true
        root.statusHint = "Panel ajustado a " + hz + " Hz"
    }

    function setKbdBacklight(level) {
        if (!root.hasKbdBacklight) {
            root.statusHint = "Sin retroiluminación detectada; prueba la tecla Fn"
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
        var wallDir = Qt.resolvedUrl("../../resources/wallpapers").toString().replace(/^file:\/\//, "").replace(/\/$/, "")
        actionRunner.command = [
            "sh", "-c",
            "if [ -f \"$1/$2\" ]; then plasma-apply-wallpaperimage \"$1/$2\" 2>/dev/null || true; fi",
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
                ? "mkdir -p \"$HOME/.config/minato-nexus\" && touch \"$HOME/.config/minato-nexus/dock-autohide\""
                : "rm -f \"$HOME/.config/minato-nexus/dock-autohide\" \"$HOME/.config/minato-dock-autohide\""
        ])
    }

    function setBarAutoHide(enabled) {
        root.barAutoHide = enabled
        Quickshell.execDetached([
            "sh", "-c",
            enabled
                ? "mkdir -p \"$HOME/.config/minato-nexus\" && touch \"$HOME/.config/minato-nexus/bar-autohide\""
                : "rm -f \"$HOME/.config/minato-nexus/bar-autohide\""
        ])
    }

    // Opt-in: apagado por defecto. OSD: al encenderlo conviene
    // apagar el de Plasma para no ver doble aviso. Ver README.
    function setOsdEnabled(enabled) {
        root.osdEnabled = enabled
        Quickshell.execDetached([
            "sh", "-c",
            enabled
                ? "mkdir -p \"$HOME/.config/minato-nexus\" && touch \"$HOME/.config/minato-nexus/osd-enabled\""
                : "rm -f \"$HOME/.config/minato-nexus/osd-enabled\""
        ])
    }

    // Opt-in por privacidad: apagado por defecto. Encendido,
    // ClipboardService captura textos copiados solo en caché local.
    function setClipboardHistoryEnabled(enabled) {
        root.clipboardHistoryEnabled = enabled
        Quickshell.execDetached([
            "sh", "-c",
            enabled
                ? "mkdir -p \"$HOME/.config/minato-nexus\" && touch \"$HOME/.config/minato-nexus/clipboard-history-enabled\""
                : "rm -f \"$HOME/.config/minato-nexus/clipboard-history-enabled\""
        ])
    }

    function setDashboardPinned(pinned) {
        root.dashboardPinned = pinned
        Quickshell.execDetached([
            "sh", "-c",
            pinned
                ? "mkdir -p \"$HOME/.config/minato-nexus\" && touch \"$HOME/.config/minato-nexus/panel-pinned\""
                : "rm -f \"$HOME/.config/minato-nexus/panel-pinned\" \"$HOME/.config/minato-panel-pinned\""
        ])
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

    function openLauncher() {
        // El lanzador vive en Essentials (instancia de Bar): se abre
        // por IPC de Quickshell, igual que el atajo global.
        Quickshell.execDetached(["qs", "ipc", "call", "launcher", "open"])
    }

    function stopShell() {
        var script = Qt.resolvedUrl("../../scripts/system/stop-minato.sh")
            .toString().replace(/^file:\/\//, "")
        Quickshell.execDetached(["bash", script])
    }

    function openReadme() {
        var readme = Qt.resolvedUrl("../../README.md")
            .toString().replace(/^file:\/\//, "")
        Quickshell.execDetached(["xdg-open", readme])
    }

    function launchApp(cmd) {
        detachedLauncher.command = [
            "sh", "-c",
            "command -v \"$1\" >/dev/null 2>&1 && nohup \"$1\" >/dev/null 2>&1 &",
            "_", String(cmd || "")
        ]
        detachedLauncher.running = true
    }
}
