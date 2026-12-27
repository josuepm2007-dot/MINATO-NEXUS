// BluetoothService — capa de servicios QML (Fase 5), extraído de BluetoothTab.
//
// Instancia por consumidor, NO singleton: cada pestaña crea la suya y liga
// `active` a su `visible`, así el sondeo (3000 ms y 1400 ms mientras se
// escanea) corre solo con esa pestaña visible, igual que antes de la extracción.
//
// Sin UI: solo estado, procesos, temporizadores, parseo y acciones de sistema
// (mismos comandos, intervalos y textos que tenía la pestaña).
// El estado visual queda en la pestaña (expandedMac, searchTerm y el filtro):
// `lastInputMs` entra por binding y aquí es de solo lectura; las acciones
// emiten inputMarked() para que la pestaña lo actualice. El filtro de
// búsqueda se reaplica en la pestaña cuando cambia availableDevices.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // true mientras la pestaña consumidora está visible; gobierna el sondeo.
    property bool active: false

    // Entrada desde la pestaña (binding); no escribir desde el servicio.
    property double lastInputMs: 0
    signal inputMarked()

    property bool powered: true
    property bool discoverable: false
    property bool scanning: false
    property var pairedDevices: []
    property var availableDevices: []
    property int connectedCount: 0
    property string primaryName: "Ninguno"
    property string primaryMac: ""
    property string primaryKind: "headphones"
    property int primaryBattery: -1
    property string statusMsg: ""

    function setStatus(msg) {
        root.statusMsg = msg
        statusTimer.restart()
    }

    function resolveKind(iconStr, nameStr) {
        var ic = (iconStr || "").toLowerCase()
        var nm = (nameStr || "").toLowerCase()
        if (ic.indexOf("headset") >= 0 || ic.indexOf("headphone") >= 0) return "headphones"
        if (ic.indexOf("speaker") >= 0 || ic.indexOf("audio-card") >= 0) return "speaker"
        if (ic.indexOf("keyboard") >= 0) return "keyboard"
        if (ic.indexOf("mouse") >= 0) return "mouse"
        if (ic.indexOf("gaming") >= 0 || ic.indexOf("joystick") >= 0) return "gamepad"
        if (ic.indexOf("phone") >= 0) return "phone"
        if (ic.indexOf("computer") >= 0 || ic.indexOf("laptop") >= 0) return "computer"

        if (/(wh-|wf-|buds|airpods|headset|headphone|earbud|auricular|freebuds|jabra|sony|bose|beats|kz|qcy)/.test(nm)) return "headphones"
        if (/(jbl|flip|charge|boom|speaker|altavoz|soundbar|echo|alexa|marshall)/.test(nm)) return "speaker"
        if (/(keychron|keyboard|teclado|mx keys|k2|k3|anne pro)/.test(nm)) return "keyboard"
        if (/(mouse|raton|ratón|mx master|anywhere|viper|deathadder|g502|g305)/.test(nm)) return "mouse"
        if (/(dualsense|dualshock|xbox|gamepad|controller|joy-con|8bitdo|mando|pro controller)/.test(nm)) return "gamepad"
        if (/(pixel|iphone|galaxy|redmi|xiaomi|poco|oneplus|motorola|huawei|oppo|realme|joss|phone|celular)/.test(nm)) return "phone"
        if (/(laptop|desktop|thinkpad|macbook|xtratech|pc-|notebook)/.test(nm)) return "computer"
        return "bluetooth"
    }

    Timer {
        id: statusTimer
        interval: 3200
        repeat: false
        onTriggered: root.statusMsg = ""
    }

    Process {
        id: btRunner
        running: false
        onExited: {
            if (!btReader.running) btReader.running = true
        }
    }

    Process {
        id: btScanner
        command: ["sh", "-c", "export LC_ALL=C; bluetoothctl --timeout 8 scan on >/dev/null 2>&1 || true"]
        running: false
        onExited: {
            root.scanning = false
            if (!btReader.running) btReader.running = true
        }
    }

    Process {
        id: btReader
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "SHOW=$(bluetoothctl show 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g'); " +
            "PWR=$(printf '%s\\n' \"$SHOW\" | awk '/Powered:/{print $2; exit}'); " +
            "DISC=$(printf '%s\\n' \"$SHOW\" | awk '/Discoverable:/{print $2; exit}'); " +
            "[ -z \"$PWR\" ] && PWR='no'; [ -z \"$DISC\" ] && DISC='no'; " +
            "echo \"META|$PWR|$DISC\"; " +
            "bluetoothctl devices 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g' | while IFS= read -r LINE || [ -n \"$LINE\" ]; do " +
            "  set -- $LINE; " +
            "  [ \"$1\" = \"Device\" ] || continue; " +
            "  MAC=\"$2\"; shift 2; NAME=\"$*\"; " +
            "  [ -n \"$MAC\" ] || continue; " +
            "  INFO=$(bluetoothctl info \"$MAC\" 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g'); " +
            "  PAIRED=$(printf '%s\\n' \"$INFO\" | awk '/Paired:/{print $2; exit}'); " +
            "  CONN=$(printf '%s\\n' \"$INFO\" | awk '/Connected:/{print $2; exit}'); " +
            "  TRUST=$(printf '%s\\n' \"$INFO\" | awk '/Trusted:/{print $2; exit}'); " +
            "  BAT=$(printf '%s\\n' \"$INFO\" | sed -n 's/.*Battery Percentage:.*(\\([0-9]*\\)).*/\\1/p' | head -n1); " +
            "  [ -z \"$BAT\" ] && BAT=-1; " +
            "  ICON=$(printf '%s\\n' \"$INFO\" | awk '/Icon:/{print $2; exit}'); " +
            "  RSSI=$(printf '%s\\n' \"$INFO\" | awk '/RSSI:/{print $2; exit}'); " +
            "  echo \"DEV|$MAC|$NAME|$PAIRED|$CONN|$TRUST|$BAT|$ICON|$RSSI\"; " +
            "done"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                var paired = []
                var avail = []
                var connCount = 0
                var pName = "Ninguno"
                var pMac = ""
                var pKind = "headphones"
                var pBat = -1
                var fresh = (Date.now() - root.lastInputMs) > 1800

                for (var i = 0; i < lines.length; i++) {
                    var row = lines[i].trim()
                    if (!row) continue
                    var p = row.split("|")
                    if (p[0] === "META") {
                        if (fresh) {
                            root.powered = (p[1] === "yes")
                            root.discoverable = (p[2] === "yes")
                        }
                    } else if (p[0] === "DEV" && p.length >= 8) {
                        var isPaired = (p[3] === "yes")
                        var isConn = (p[4] === "yes")
                        var dName = (p[2] && p[2].length > 0) ? p[2] : p[1]
                        var dIcon = p[7] || ""
                        var dKind = root.resolveKind(dIcon, dName)
                        var dRssi = p.length >= 9 ? (p[8] || "") : ""
                        var item = {
                            mac: p[1],
                            name: dName,
                            paired: isPaired,
                            connected: isConn,
                            trusted: (p[5] === "yes"),
                            battery: parseInt(p[6]),
                            icon: dIcon,
                            kind: dKind,
                            rssi: dRssi
                        }
                        if (isPaired) {
                            paired.push(item)
                            if (isConn) {
                                connCount += 1
                                if (pMac === "") {
                                    pName = item.name
                                    pMac = item.mac
                                    pKind = item.kind
                                    pBat = item.battery
                                }
                            }
                        } else {
                            avail.push(item)
                        }
                    }
                }
                paired.sort(function(a, b) { return (b.connected ? 1 : 0) - (a.connected ? 1 : 0) })
                root.pairedDevices = paired
                root.availableDevices = avail
                root.connectedCount = connCount
                root.primaryName = pName
                root.primaryMac = pMac
                root.primaryKind = pKind
                root.primaryBattery = pBat
            }
        }
    }

    Timer {
        interval: 3000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!btReader.running)
                btReader.running = true
        }
    }

    Timer {
        interval: 1400
        running: root.active && root.scanning
        repeat: true
        onTriggered: {
            if (!btReader.running)
                btReader.running = true
        }
    }

    function togglePower() {
        root.inputMarked()
        root.powered = !root.powered
        var target = root.powered ? "on" : "off"
        if (!root.powered) root.scanning = false
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; " +
            "if [ \"$1\" = \"on\" ]; then rfkill unblock bluetooth 2>/dev/null || true; fi; " +
            "bluetoothctl power \"$1\"",
            "_", target
        ])
        root.setStatus(root.powered ? "Bluetooth encendido" : "Bluetooth apagado")
    }

    function toggleDiscoverable() {
        if (!root.powered) return
        root.inputMarked()
        root.discoverable = !root.discoverable
        var target = root.discoverable ? "on" : "off"
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; bluetoothctl discoverable-timeout 120 && bluetoothctl discoverable \"$1\"",
            "_", target
        ])
        root.setStatus(root.discoverable ? "Equipo visible por 2 minutos" : "Visibilidad oculta")
    }

    function startScan() {
        if (!root.powered || root.scanning) return
        root.scanning = true
        root.setStatus("Buscando dispositivos cercanos…")
        btScanner.running = true
    }

    function connectDevice(mac) {
        root.setStatus("Conectando…")
        btRunner.command = [
            "sh", "-c",
            "export LC_ALL=C; " +
            "bluetoothctl pair \"$1\" >/dev/null 2>&1 || true; " +
            "bluetoothctl trust \"$1\" >/dev/null 2>&1 || true; " +
            "bluetoothctl connect \"$1\"",
            "_", String(mac || "")
        ]
        btRunner.running = true
    }

    function disconnectDevice(mac) {
        root.setStatus("Desconectando…")
        btRunner.command = ["bluetoothctl", "disconnect", mac]
        btRunner.running = true
    }

    function forgetDevice(mac) {
        root.setStatus("Dispositivo eliminado")
        btRunner.command = ["bluetoothctl", "remove", mac]
        btRunner.running = true
    }

    function toggleTrust(mac, currentlyTrusted) {
        btRunner.command = ["bluetoothctl", currentlyTrusted ? "untrust" : "trust", mac]
        btRunner.running = true
    }

    function setAudioProfile(mac, mode) {
        var card = "bluez_card." + String(mac || "").replace(/:/g, "_")
        var profile = (mode === "a2dp") ? "a2dp-sink" : "headset-head-unit"
        var fallbackProfile = (mode === "a2dp") ? "a2dp-sink-sbc" : "headset-head-unit-msbc"
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; " +
            "pactl set-card-profile \"$1\" \"$2\" 2>/dev/null || " +
            "pactl set-card-profile \"$1\" \"$3\" 2>/dev/null || true",
            "_", card, profile, fallbackProfile
        ])
        root.setStatus(mode === "a2dp" ? "Perfil A2DP HD aplicado" : "Perfil HFP Mic aplicado")
    }

    function openBtSettings() {
        Quickshell.execDetached(["sh", "-c", "kcmshell6 kcm_bluetooth >/dev/null 2>&1 || systemsettings kcm_bluetooth >/dev/null 2>&1 &"])
    }
}
