// NotificationService — notificaciones propias de MINATO (opt-in).
//
// CONVIVENCIA CON PLASMA: solo puede existir UN servidor de
// notificaciones (org.freedesktop.Notifications) en la sesión. Por eso
// este servicio NO registra el servidor de Quickshell hasta que Josué
// activa el toggle "Notificaciones de MINATO" en Ajustes (bandera
// ~/.config/minato-nexus/notifications-enabled, apagado por defecto,
// mismo patrón que bar-autohide/dock-autohide). Apagado: Plasma sigue
// mostrando las notificaciones como siempre y MINATO no toca nada.
// Encendido: el NotificationServer de Quickshell se instancia y las
// notificaciones pasan a MINATO (popups + historial); al apagarlo se
// destruye el servidor y Plasma recupera el servicio (puede tardar
// unos segundos o requerir reiniciar la sesión si Plasma no lo
// retoma solo; ver docs/RECOVERY.md).
//
// Instancia por consumidor, NO singleton: lo crea Essentials (siempre
// vivo, como la barra) porque los popups deben llegar aunque el
// Centro de Control esté cerrado. Sin UI: estado, historial y
// acciones; los popups/panel los pinta Essentials.qml.
//
// API verificada contra la documentación/código de Quickshell:
// Quickshell.Services.Notifications.NotificationServer con
// bodySupported/actionsSupported/imageSupported, señal
// notification(n) donde n.tracked=true conserva la notificación, y
// Notification con id/appName/appIcon/summary/body/image/urgency/
// expireTimeout/transient/actions[] (identifier/text/invoke()),
// dismiss() y expire().
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Item {
    id: root
    visible: false

    // true mientras la vista consumidora vive (Essentials: siempre).
    property bool active: false

    // Opt-in leído de la bandera; apagado por defecto.
    property bool enabled: false
    // No molestar: suprime popups, el historial sigue guardando.
    // Persistido en bandera notifications-dnd.
    property bool doNotDisturb: false

    // Historial (más reciente primero). Cada entrada:
    // { key, id, appName, appIcon, summary, body, image, urgency,
    //   critical, time, popup, seen, actions: [{identifier,text}],
    //   notif } — notif es el objeto Notification vivo (para
    //   dismiss/expire/invoke); puede quedar inválido si la app la
    //   cerró, por eso todo acceso va con try/catch.
    property var history: []
    readonly property int unreadCount: {
        let n = 0
        for (let i = 0; i < history.length; i++)
            if (!history[i].seen) n++
        return n
    }
    readonly property var popups: history.filter(e => e.popup)

    property int keyCounter: 0

    function isCritical(n) {
        let u = String(n && n.urgency !== undefined ? n.urgency : "")
        return u === "2" || u.toLowerCase().indexOf("critical") >= 0
    }

    function addNotification(n) {
        // tracked=true: sin esto Quickshell descarta la notificación
        // al salir del handler.
        n.tracked = true
        let actions = []
        try {
            let raw = n.actions || []
            for (let i = 0; i < raw.length; i++) {
                actions.push({
                    identifier: String(raw[i].identifier || ""),
                    text: String(raw[i].text || "")
                })
            }
        } catch (e) {}
        let entry = {
            key: ++root.keyCounter,
            id: n.id,
            appName: String(n.appName || "Sistema"),
            appIcon: String(n.appIcon || ""),
            summary: String(n.summary || ""),
            body: String(n.body || ""),
            image: String(n.image || ""),
            critical: root.isCritical(n),
            // expireTimeout: segundos; -1 = por defecto, 0 = fija.
            expireTimeout: Number(n.expireTimeout),
            time: Date.now(),
            popup: !root.doNotDisturb || root.isCritical(n),
            seen: false,
            actions: actions,
            notif: n
        }
        // Reemplazo (misma id que una existente): fuera la vieja.
        let next = root.history.filter(e => e.id !== entry.id)
        next.unshift(entry)
        if (next.length > 50) next = next.slice(0, 50)
        root.history = next
        console.log("[MINATO Notificaciones] " + entry.appName + ": " + entry.summary)
    }

    function findEntry(key) {
        for (let i = 0; i < root.history.length; i++)
            if (root.history[i].key === key) return root.history[i]
        return null
    }

    // El popup cumplió su tiempo: se oculta, queda en el historial.
    function expirePopup(key) {
        let entry = root.findEntry(key)
        if (!entry || !entry.popup) return
        entry.popup = false
        root.history = root.history.slice()
        try { if (entry.notif) entry.notif.expire() } catch (e) {}
    }

    // Cierre manual (×): sale del historial y se descarta en la app.
    function dismiss(key) {
        let entry = root.findEntry(key)
        if (!entry) return
        root.history = root.history.filter(e => e.key !== key)
        try { if (entry.notif) entry.notif.dismiss() } catch (e) {}
    }

    function clearAll() {
        let old = root.history
        root.history = []
        for (let i = 0; i < old.length; i++) {
            try { if (old[i].notif) old[i].notif.dismiss() } catch (e) {}
        }
    }

    function markAllSeen() {
        let changed = false
        for (let i = 0; i < root.history.length; i++) {
            if (!root.history[i].seen) {
                root.history[i].seen = true
                changed = true
            }
        }
        if (changed) root.history = root.history.slice()
    }

    function invokeAction(key, identifier) {
        let entry = root.findEntry(key)
        if (!entry) return
        try {
            let raw = entry.notif ? (entry.notif.actions || []) : []
            for (let i = 0; i < raw.length; i++) {
                if (String(raw[i].identifier || "") === identifier) {
                    raw[i].invoke()
                    break
                }
            }
        } catch (e) {}
        entry.popup = false
        entry.seen = true
        root.history = root.history.slice()
    }

    function setDoNotDisturb(on) {
        root.doNotDisturb = on
        Quickshell.execDetached([
            "sh", "-c",
            on
                ? "mkdir -p \"$HOME/.config/minato-nexus\" && touch \"$HOME/.config/minato-nexus/notifications-dnd\""
                : "rm -f \"$HOME/.config/minato-nexus/notifications-dnd\""
        ])
        if (on) {
            // Al activar DND se retiran los popups no críticos.
            let changed = false
            for (let i = 0; i < root.history.length; i++) {
                if (root.history[i].popup && !root.history[i].critical) {
                    root.history[i].popup = false
                    changed = true
                }
            }
            if (changed) root.history = root.history.slice()
        }
    }

    // El servidor SOLO existe con el opt-in encendido. Al apagarlo,
    // el Loader lo destruye y libera org.freedesktop.Notifications.
    Loader {
        active: root.enabled
        sourceComponent: Component {
            NotificationServer {
                bodySupported: true
                bodyMarkupSupported: false
                actionsSupported: true
                imageSupported: true
                keepOnReload: true
                onNotification: (notification) => root.addNotification(notification)
            }
        }
    }

    Process {
        id: prefsPoller
        command: ["sh", "-c",
            "E=0; [ -f \"$HOME/.config/minato-nexus/notifications-enabled\" ] && E=1; " +
            "D=0; [ -f \"$HOME/.config/minato-nexus/notifications-dnd\" ] && D=1; " +
            "echo \"$E|$D\""]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let p = this.text.trim().split("|")
                if (p.length >= 2) {
                    root.enabled = (p[0] === "1")
                    root.doNotDisturb = (p[1] === "1")
                }
            }
        }
    }

    Timer {
        interval: 2500
        running: root.active
        repeat: true
        onTriggered: {
            if (!prefsPoller.running)
                prefsPoller.running = true
        }
    }
}
