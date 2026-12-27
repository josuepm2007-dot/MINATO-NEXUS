// BarService — capa de servicios QML (Fase 5), extraído de Bar.
//
// Instancia por consumidor, NO singleton: la barra crea la suya con
// active: true fijo (la barra está siempre visible y su sondeo original
// corría con running: true sin depender de visibilidad; ligar active a
// visible podría pausarlo si la ventana se oculta, así que no se hace).
// Sondeo preservado tal cual: escritorios virtuales KWin cada 1000 ms y
// telemetría cada 3000 ms, sin triggeredOnStart (no lo había: la primera
// lectura sale del running: true literal de cada proceso al crearse, que
// se conserva; `active` solo gobierna los temporizadores).
//
// Sin UI: solo estado, procesos, temporizadores, parseo y switchDesktop
// (mismos comandos e intervalos que tenía la barra). El reloj, su formato
// en español y las etiquetas derivadas (hasBattery, wifiConnected,
// volumeLabel, batteryLabel...) quedan en Bar, que lee este estado; el
// repintado de los Canvas se dispara desde Bar vía Connections sobre svc,
// como hacían los on*Changed originales sobre la raíz.
//
// No se reutiliza SystemService: su telemetría es monitor.sh --extended
// (formato clave=valor, 2000 ms, ligada a la visibilidad de Inicio) y la
// de la barra es monitor.sh sin argumentos (8 campos separados por |,
// 3000 ms, siempre activa); ningún comando/parseo/intervalo coincide, así
// que extenderlo habría mezclado dos sondeos distintos. En Bar.qml no
// había toggle de apps (minato-action.sh vive en Dock.qml): nada que mover
// de eso aquí.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // true fijo desde Bar (siempre visible); gobierna los temporizadores.
    property bool active: false

    // Auto-ocultar barra superior (bandera bar-autohide, espejo del
    // dock-autohide del Dock; se escribe desde Ajustes).
    property bool barAutoHide: false

    property string cpu: "--"
    property string ram: "--"
    property string temp: "--"
    property string battery: "--"
    property string wifi: "Conectando"
    property string signal: "0"
    property string charging: "Unknown"
    property string volume: "--"

    property var desktopIds: []
    property string currentDesktopId: ""
    property int currentDesktopNumber: 0

    function findDesktopIndex(id) {
        if (!id || desktopIds.length === 0)
            return -1
        let target = id.toLowerCase()
        for (let i = 0; i < desktopIds.length; i++) {
            if (desktopIds[i].toLowerCase() === target)
                return i
        }
        return -1
    }

    function switchDesktop(index) {
        if (index < 0 || index >= desktopIds.length)
            return

        let id = desktopIds[index]
        if (!id)
            return

        currentDesktopId = id
        currentDesktopNumber = index + 1
        Quickshell.execDetached([
            "gdbus", "call", "--session",
            "--dest", "org.kde.KWin",
            "--object-path", "/VirtualDesktopManager",
            "--method", "org.freedesktop.DBus.Properties.Set",
            "org.kde.KWin.VirtualDesktopManager",
            "current", "<'" + id + "'>"
        ])
    }

    Process {
        id: desktopReader
        command: [
            "gdbus", "call", "--session",
            "--dest", "org.kde.KWin",
            "--object-path", "/VirtualDesktopManager",
            "--method", "org.freedesktop.DBus.Properties.Get",
            "org.kde.KWin.VirtualDesktopManager", "current"
        ]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                let match = this.text.match(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/i)
                if (match) {
                    root.currentDesktopId = match[0]
                    let index = root.findDesktopIndex(match[0])
                    if (index >= 0)
                        root.currentDesktopNumber = index + 1
                }
            }
        }
    }

    Process {
        id: desktopListReader
        command: [
            "gdbus", "call", "--session",
            "--dest", "org.kde.KWin",
            "--object-path", "/VirtualDesktopManager",
            "--method", "org.freedesktop.DBus.Properties.Get",
            "org.kde.KWin.VirtualDesktopManager", "desktops"
        ]
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                let matches = this.text.match(/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}/ig) || []
                if (matches.length > 0) {
                    root.desktopIds = matches.slice(0, 5)
                    let idx = root.findDesktopIndex(root.currentDesktopId)
                    if (idx >= 0)
                        root.currentDesktopNumber = idx + 1
                    else if (root.currentDesktopNumber < 1 || root.currentDesktopNumber > root.desktopIds.length)
                        root.currentDesktopNumber = 1
                }
            }
        }
    }

    Timer {
        interval: 1000
        running: root.active
        repeat: true
        onTriggered: {
            if (!desktopReader.running)
                desktopReader.running = true
            if (!desktopListReader.running)
                desktopListReader.running = true
        }
    }

    Process {
        id: monitor

        command: [
            "bash",
            Qt.resolvedUrl("../../scripts/system/monitor.sh").toString().replace(/^file:\/\//, "")
        ]

        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                let v = this.text.trim().split("|")

                if (v.length === 8) {
                    root.cpu = v[0]
                    root.ram = v[1]
                    root.temp = v[2]
                    root.battery = v[3]
                    root.wifi = v[4]
                    root.signal = v[5]
                    root.charging = v[6]
                    root.volume = v[7]
                }
            }
        }
    }

    Timer {
        interval: 3000
        running: root.active
        repeat: true

        onTriggered: {
            if (!monitor.running)
                monitor.running = true
        }
    }

    Process {
        id: prefsPoller
        command: ["sh", "-c", "[ -f \"$HOME/.config/minato-nexus/bar-autohide\" ] && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.barAutoHide = (this.text.trim() === "1")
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
