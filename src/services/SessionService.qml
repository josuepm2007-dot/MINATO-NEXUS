// SessionService — capa de servicios QML (Fase 5), extraído de
// MainDashboard y SessionBar.
//
// Instancia por consumidor, NO singleton. Sin sondeo: no hay `active` ni
// temporizadores; solo acciones de sesión y la lectura inicial de
// preferencias del dashboard. Esa lectura (prefsReader, de MainDashboard)
// corre una sola vez al crear la instancia y solo si el consumidor pone
// readPrefsOnStart: true (MainDashboard sí, SessionBar no, para no añadirle
// un proceso que no tenía); el resultado sale por prefsRead y el consumidor
// asigna sus banderas en el mismo orden que antes (dock, luego panel).
// prefsReader vive aquí y no en SettingsService porque es la lectura de
// arranque del dashboard (decide pin/auto-ocultar al crearse), no una
// acción de la pestaña Ajustes; las mismas rutas las lee/escribe
// SettingsService desde Ajustes (duplicación ya existente, no unificada).
//
// Sin UI. OJO: logout/reboot/lock existen en DOS formas literales y se
// conservan ambas sin unificar, porque ningún comando coincide exactamente
// entre consumidores:
// - MainDashboard usaba Quickshell.execDetached con arrays directos
//   (["systemctl","reboot"], ["loginctl","lock-session"],
//   ["qdbus6","org.kde.Shutdown","/Shutdown","logout"]): funciones
//   *Detached de abajo, literales idénticos.
// - SessionBar usaba Process inactivos con ["bash","-lc", ...] (y el mismo
//   array qdbus6 para logout, pero vía Process): los 6 Process se mueven
//   tal cual y las funciones sin sufijo solo ponen running = true, como
//   hacían los onClicked originales.
// Suspender también difiere en SettingsService (Process
// ["systemctl","suspend"] vía detachedLauncher); deuda para Fase 1.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // Solo MainDashboard lo activa: lectura única de banderas al arrancar.
    property bool readPrefsOnStart: false
    signal prefsRead(bool dockAutoHide, bool panelPinned)

    Process {
        id: prefsReader
        command: [
            "sh", "-c",
            "D=0; { [ -f \"$HOME/.config/minato-nexus/dock-autohide\" ] || [ -f \"$HOME/.config/minato-dock-autohide\" ]; } && D=1; " +
            "P=0; { [ -f \"$HOME/.config/minato-nexus/panel-pinned\" ] || [ -f \"$HOME/.config/minato-panel-pinned\" ]; } && P=1; " +
            "echo \"$D|$P\""
        ]
        running: root.readPrefsOnStart
        stdout: SplitParser {
            onRead: (line) => {
                var parts = line.trim().split("|")
                if (parts.length >= 2)
                    root.prefsRead(parts[0] === "1", parts[1] === "1")
            }
        }
    }

    // Escritura de la bandera panel-pinned (togglePinned de MainDashboard;
    // el estado, la señal y el cierre automático quedan en el dashboard).
    function writePanelPinned(pinned) {
        Quickshell.execDetached([
            "sh", "-c",
            pinned
                ? "mkdir -p \"$HOME/.config/minato-nexus\" && touch \"$HOME/.config/minato-nexus/panel-pinned\""
                : "rm -f \"$HOME/.config/minato-nexus/panel-pinned\" \"$HOME/.config/minato-panel-pinned\""
        ])
    }

    // ---------- Sesión vía execDetached (literales de MainDashboard) ----------
    function logoutDetached() {
        Quickshell.execDetached(["qdbus6", "org.kde.Shutdown", "/Shutdown", "logout"])
    }

    function rebootDetached() {
        Quickshell.execDetached(["systemctl", "reboot"])
    }

    function lockDetached() {
        Quickshell.execDetached(["loginctl", "lock-session"])
    }

    // ---------- Sesión vía Process (literales de SessionBar) ----------
    function suspend() { suspendProcess.running = true }
    function reboot() { rebootProcess.running = true }
    function poweroff() { poweroffProcess.running = true }
    function lock() { lockProcess.running = true }
    function logout() { logoutProcess.running = true }
    function switchUser() { switchUserProcess.running = true }

    Process { id: suspendProcess; command: ["bash", "-lc", "systemctl suspend"]; running: false }
    Process { id: rebootProcess; command: ["bash", "-lc", "systemctl reboot"]; running: false }
    Process { id: poweroffProcess; command: ["bash", "-lc", "systemctl poweroff"]; running: false }
    Process { id: lockProcess; command: ["bash", "-lc", "loginctl lock-session"]; running: false }
    Process { id: logoutProcess; command: ["qdbus6", "org.kde.Shutdown", "/Shutdown", "logout"]; running: false }
    Process { id: switchUserProcess; command: ["bash", "-lc", "dm-tool switch-to-greeter"]; running: false }
}
