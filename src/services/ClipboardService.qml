// ClipboardService — historial del portapapeles (opt-in, privado).
//
// APAGADO POR DEFECTO por privacidad: solo captura si existe la
// bandera ~/.config/minato-nexus/clipboard-history-enabled (toggle
// "Historial del portapapeles" en Ajustes, mismo patrón que
// osd-enabled). Encendido: `wl-paste --watch`
// pasa cada texto copiado por stdin a
// scripts/system/clipboard-history.py, que guarda máximo 30
// entradas SOLO en ~/.cache/minato-nexus/clipboard-history.json
// (0600). Nada se sincroniza ni sale del equipo. Si copias una
// contraseña con el historial activado quedará guardada hasta
// limpiar/apagar (documentado en docs/PRIVACY.md).
//
// Instancia por consumidor, NO singleton: lo crea Essentials
// (siempre vivo) para que la captura siga con el Centro de Control
// cerrado. Sin UI: estado y acciones; el buscador pinta en
// Essentials.qml. Copiar una entrada va por stdin a wl-copy, nunca
// por argv (mismo cuidado que la Bóveda Wi-Fi).
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    property bool active: false
    // Opt-in leído de la bandera; apagado por defecto.
    property bool enabled: false
    // Textos copiados, más reciente primero (máx. 30).
    property var history: []

    readonly property string helperPath:
        Qt.resolvedUrl("../../scripts/system/clipboard-history.py")
            .toString().replace(/^file:\/\//, "")

    function refresh() {
        if (!listReader.running)
            listReader.running = true
    }

    function copyEntry(text) {
        copyWriter.pendingText = String(text || "")
        copyWriter.running = true
    }

    function clearHistory() {
        root.history = []
        Quickshell.execDetached(["python3", root.helperPath, "--clear"])
    }

    // Captura: solo con el opt-in encendido. wl-paste --watch ejecuta
    // el helper en cada cambio y le pasa el texto por stdin.
    Process {
        id: watcher
        command: ["wl-paste", "--type", "text", "--watch",
                  "python3", root.helperPath]
        running: root.active && root.enabled
        onExited: {
            // Si wl-paste no existe o la sesión no es Wayland, no
            // reintentar en bucle: el sondeo de bandera lo relanza
            // solo si el toggle cambia (enabled pasa por false).
            if (root.enabled)
                console.log("[MINATO Portapapeles] wl-paste --watch terminó; revisa wl-clipboard")
        }
    }

    Process {
        id: listReader
        command: ["python3", root.helperPath, "--list"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    let data = JSON.parse(this.text.trim() || "[]")
                    if (Array.isArray(data))
                        root.history = data.map(x => String(x))
                } catch (e) {}
            }
        }
    }

    // Copia por stdin, sin pasar el texto como argumento.
    Process {
        id: copyWriter
        property string pendingText: ""
        running: false
        stdinEnabled: true
        command: ["python3", root.helperPath, "--copy"]
        onStarted: {
            // Centinela: el Process no cierra stdin, el helper lee
            // hasta esta línea y entrega el texto a wl-copy.
            copyWriter.write(copyWriter.pendingText + "\n__MINATO_END__\n")
            copyWriter.pendingText = ""
        }
    }

    Process {
        id: flagPoller
        command: ["sh", "-c",
            "[ -f \"$HOME/.config/minato-nexus/clipboard-history-enabled\" ] && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let next = this.text.trim() === "1"
                if (next !== root.enabled) {
                    root.enabled = next
                    if (next)
                        root.refresh()
                }
            }
        }
    }

    Timer {
        interval: 2500
        running: root.active
        repeat: true
        onTriggered: {
            if (!flagPoller.running)
                flagPoller.running = true
            // El historial puede crecer mientras el buscador está
            // cerrado; se refresca al abrirlo y con este sondeo.
            if (root.enabled)
                root.refresh()
        }
    }
}
