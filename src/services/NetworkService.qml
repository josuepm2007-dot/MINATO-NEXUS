// NetworkService — capa de servicios QML (Fase 5), extraído de WifiTab.
//
// Instancia por consumidor, NO singleton: cada pestaña crea la suya y liga
// `active` a su `visible`, así el sondeo (2500 ms, triggeredOnStart) corre
// solo con esa pestaña visible, igual que antes de la extracción.
//
// Sin UI: solo estado de red, procesos, temporizador de sondeo, parseo y
// acciones de sistema (mismos comandos, intervalos y textos que tenía la
// pestaña). El banner de estado (statusText/statusKind + su temporizador de
// 3500 ms) vive aquí porque lo producen todas las acciones y la ruta de
// error de nmRunner; la pestaña solo lo pinta.
//
// Bóveda: la barrera visual (locked/confirming/revealed, confirmación y
// auto-ocultado) queda en la pestaña; aquí solo vive la parte de sistema
// (leer la contraseña guardada con nmcli y copiarla al portapapeles por
// stdin), invocada desde la pestaña tras la confirmación existente.
// savedPassword es una propiedad de este objeto igual que antes lo era de la
// raíz de la pestaña: misma exposición, ni más ni menos (solo la lee la
// pestaña consumidora para mostrarla/QR tras revelar). El secreto de
// conexión viaja SIEMPRE por stdin (Process.write a wifi-connect.sh en
// onStarted de nmRunner), nunca en argv ni en logs; el de portapapeles
// igual, por stdin a wl-copy/xclip.
//
// Estado visual que queda en la pestaña: viewMode, filterMode/
// filteredNetworks (se reaplica vía Connections cuando cambia networks),
// inputs de clave/red oculta, copiedBadge, makeQrMatrix y la barrera.
// lastInputMs entra por binding y aquí es de solo lectura; las acciones
// emiten inputMarked() para que la pestaña lo actualice. El repintado del
// QR (Canvas de la pestaña) se dispara desde la pestaña vía Connections
// sobre vaultSsid/savedPassword, como hacían los on*Changed originales y
// los requestPaint() que acompañaban a la lectura de la contraseña.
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

    property bool wifiOn: true
    property bool airplaneOn: false
    property bool autoConnectOn: true
    property bool hotspotOn: false
    property bool scanning: false
    property string activeSsid: ""
    property string activeBand: "5 GHz"
    property int signalPct: 0
    property int signalDbm: 0
    property string downSpeedStr: "0 KB/s"
    property string upSpeedStr: "0 KB/s"
    property real prevRxBytes: -1
    property real prevTxBytes: -1
    property double prevNetSampleMs: 0

    property string localIp: "—"
    property string gatewayIp: "—"
    property string vaultSsid: ""
    property string savedPassword: ""
    property string dnsPreset: "auto"
    property string pingMs: "—"
    property string statusText: ""
    property string statusKind: "info"

    property var networks: []
    property var savedSsids: []

    // Puente de conexión: la contraseña viaja por stdin, nunca en argv.
    readonly property string wifiConnectScript: Qt.resolvedUrl("../../scripts/network/wifi-connect.sh").toString().replace(/^file:\/\//, "")

    function setBanner(msg, kind) {
        root.statusText = msg
        root.statusKind = kind || "info"
        statusClearTimer.restart()
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        repeat: false
        onTriggered: root.statusText = ""
    }

    function fmtSpeed(bytesPerSec) {
        var kb = Math.max(0, bytesPerSec) / 1024.0
        if (kb >= 1024) return (kb / 1024.0).toFixed(1) + " MB/s"
        return Math.round(kb) + " KB/s"
    }

    function splitNmcliLine(line) {
        var fields = []
        var cur = ""
        for (var i = 0; i < line.length; i++) {
            var ch = line[i]
            if (ch === "\\" && i + 1 < line.length) {
                cur += line[i + 1]
                i++
            } else if (ch === ":") {
                fields.push(cur)
                cur = ""
            } else {
                cur += ch
            }
        }
        fields.push(cur)
        return fields
    }

    function readPasswordFor(ssid) {
        if (!ssid || ssid.length === 0) {
            root.savedPassword = ""
            return
        }
        passwordReader.command = [
            "nmcli", "-s", "-g", "802-11-wireless-security.psk",
            "connection", "show", ssid
        ]
        passwordReader.running = true
    }

    Process {
        id: nmRunner
        property string lastError: ""
        property string lastOutput: ""
        // Secreto pendiente de enviar por stdin al arrancar (solo wifi-connect).
        property string pendingSecret: ""
        property bool hasPendingSecret: false
        running: false
        stdinEnabled: true
        onStarted: {
            if (nmRunner.hasPendingSecret) {
                nmRunner.write(nmRunner.pendingSecret + "\n")
                nmRunner.pendingSecret = ""
                nmRunner.hasPendingSecret = false
            }
        }
        stdout: StdioCollector {
            onStreamFinished: {
                nmRunner.lastOutput = text.trim()
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                nmRunner.lastError = text.trim()
            }
        }
        onExited: (exitCode) => {
            root.scanning = false
            if (exitCode !== 0) {
                var out = nmRunner.lastOutput
                var low = nmRunner.lastError.toLowerCase()
                if (out.indexOf("ERR:password") >= 0 || low.indexOf("secrets") >= 0 || low.indexOf("password") >= 0 || low.indexOf("802-1x") >= 0 || low.indexOf("psk") >= 0) {
                    root.setBanner("Contraseña incorrecta o autenticación rechazada", "err")
                } else if (out.indexOf("ERR:timeout") >= 0 || low.indexOf("timeout") >= 0 || low.indexOf("timed out") >= 0) {
                    root.setBanner("Tiempo de espera agotado al conectar", "err")
                } else {
                    root.setBanner("No se pudo completar la operación Wi-Fi (código " + exitCode + ")", "err")
                }
            }
            nmRunner.lastError = ""
            nmRunner.lastOutput = ""
            refreshAll()
        }
    }

    // Copia un secreto al portapapeles por stdin, sin pasarlo como argumento.
    Process {
        id: clipboardWriter
        property string pendingSecret: ""
        running: false
        stdinEnabled: true
        command: [
            "sh", "-c",
            "IFS= read -r secret; " +
            "printf '%s' \"$secret\" | wl-copy 2>/dev/null || " +
            "printf '%s' \"$secret\" | xclip -selection clipboard 2>/dev/null || true"
        ]
        onStarted: {
            clipboardWriter.write(clipboardWriter.pendingSecret + "\n")
            clipboardWriter.pendingSecret = ""
        }
    }

    Process {
        id: radioReader
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "W=$(nmcli radio wifi 2>/dev/null | tr -d '\\n'); " +
            "H=$(nmcli -t -f NAME connection show --active 2>/dev/null | grep -E '^(MINATO-Hotspot|Hotspot)$' | head -n1); " +
            "AIR=0; if [ \"$W\" = \"disabled\" ] && rfkill list wifi 2>/dev/null | grep -qi 'Soft blocked: yes'; then AIR=1; fi; " +
            "DEV=$(nmcli -t -f DEVICE,TYPE,STATE device 2>/dev/null | awk -F: '$2==\"wifi\"{print $1; exit}'); " +
            "DBM=''; RX='0'; TX='0'; " +
            "if [ -n \"$DEV\" ]; then " +
            "  DBM=$(iw dev \"$DEV\" link 2>/dev/null | awk '/signal:/{print $2; exit}'); " +
            "  [ -r \"/sys/class/net/$DEV/statistics/rx_bytes\" ] && RX=$(cat \"/sys/class/net/$DEV/statistics/rx_bytes\" 2>/dev/null || echo 0); " +
            "  [ -r \"/sys/class/net/$DEV/statistics/tx_bytes\" ] && TX=$(cat \"/sys/class/net/$DEV/statistics/tx_bytes\" 2>/dev/null || echo 0); " +
            "fi; " +
            "CUR=$(nmcli -t -f NAME,TYPE connection show --active 2>/dev/null | awk -F: '$2 ~ /wireless/{print $1; exit}'); " +
            "AC='yes'; [ -n \"$CUR\" ] && AC=$(nmcli -g connection.autoconnect connection show \"$CUR\" 2>/dev/null || echo yes); " +
            "echo \"$W|$H|$AIR|${DBM:-0}|$RX|$TX|$AC\""
        ]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                var parts = line.trim().split("|")
                if (parts.length < 6) return
                var now = Date.now()
                var rx = parseFloat(parts[4]) || 0
                var tx = parseFloat(parts[5]) || 0
                if (root.prevNetSampleMs > 0 && now > root.prevNetSampleMs && rx >= root.prevRxBytes && tx >= root.prevTxBytes) {
                    var dt = (now - root.prevNetSampleMs) / 1000.0
                    root.downSpeedStr = root.fmtSpeed((rx - root.prevRxBytes) / dt)
                    root.upSpeedStr = root.fmtSpeed((tx - root.prevTxBytes) / dt)
                }
                root.prevRxBytes = rx
                root.prevTxBytes = tx
                root.prevNetSampleMs = now

                var dbm = parseInt(parts[3]) || 0
                if (dbm < 0) root.signalDbm = dbm

                if ((Date.now() - root.lastInputMs) <= 1800) return
                root.wifiOn = (parts[0] === "enabled" || parts[0] === "activado")
                root.hotspotOn = (parts[1].length > 0)
                root.airplaneOn = (parts[2] === "1")
                if (parts.length >= 7 && parts[6]) root.autoConnectOn = (parts[6] === "yes" || parts[6] === "true")
            }
        }
    }

    Process {
        id: wifiScanner
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "SAVED=$(nmcli -t -f NAME,TYPE connection show 2>/dev/null | awk -F: '$2 ~ /wireless/{print \"S|\" $1}'); " +
            "printf '%s\\n' \"$SAVED\"; " +
            "nmcli -t -f IN-USE,SSID,SIGNAL,FREQ,SECURITY device wifi list --rescan no 2>/dev/null | head -n 22 | sed 's/^/N|/'"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                var savedMap = {}
                var savedList = []
                var parsed = []
                var foundActive = ""
                var foundSig = 0
                var foundBand = "5 GHz"

                for (var i = 0; i < lines.length; i++) {
                    var rawLine = lines[i].trim()
                    if (!rawLine) continue
                    if (rawLine.indexOf("S|") === 0) {
                        var sParts = root.splitNmcliLine(rawLine.slice(2))
                        var sName = sParts.join(":")
                        if (sName.length > 0 && !savedMap[sName]) {
                            savedMap[sName] = true
                            savedList.push(sName)
                        }
                        continue
                    }
                    if (rawLine.indexOf("N|") !== 0) continue
                    var row = rawLine.slice(2)
                    var parts = root.splitNmcliLine(row)
                    if (parts.length < 5) continue
                    var inUse = (parts[0] === "*")
                    var ssid = parts[1]
                    if (!ssid) continue
                    var sig = parseInt(parts[2], 10)
                    if (isNaN(sig)) sig = 0
                    var freq = parseInt(parts[3], 10)
                    if (isNaN(freq)) freq = 2412
                    var sec = parts.slice(4).join(":")
                    var band = freq >= 4900 ? "5 GHz" : "2.4 GHz"
                    if (inUse) {
                        foundActive = ssid
                        foundSig = sig
                        foundBand = band
                    }
                    parsed.push({
                        ssid: ssid,
                        signal: sig,
                        freq: freq,
                        band: band,
                        secured: (sec && sec !== "--"),
                        saved: !!savedMap[ssid],
                        inuse: inUse
                    })
                }
                root.savedSsids = savedList
                root.networks = parsed
                root.activeSsid = foundActive
                root.signalPct = foundSig
                root.activeBand = foundBand
                if (root.signalDbm === 0 && foundSig > 0) {
                    root.signalDbm = Math.round(foundSig / 2 - 100)
                }
                if (foundActive.length > 0) {
                    if (root.vaultSsid.length === 0) root.vaultSsid = foundActive
                    if (!detailsReader.running) detailsReader.running = true
                } else {
                    root.localIp = "—"
                    root.gatewayIp = "—"
                }
                if (root.pingMs === "—" && foundActive.length > 0 && !pingRunner.running) {
                    pingRunner.running = true
                }
            }
        }
    }

    Process {
        id: detailsReader
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "DEV=$(nmcli -t -f DEVICE,TYPE,STATE device | grep ':wifi:connected' | cut -d: -f1 | head -n1); " +
            "if [ -n \"$DEV\" ]; then echo \"$(nmcli -g IP4.ADDRESS device show \"$DEV\" | head -n1)|$(nmcli -g IP4.GATEWAY device show \"$DEV\" | head -n1)\"; fi"
        ]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                var parts = line.trim().split("|")
                if (parts[0]) root.localIp = parts[0].split("/")[0]
                if (parts[1]) root.gatewayIp = parts[1]
            }
        }
    }

    Process {
        id: passwordReader
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                root.savedPassword = line.trim()
            }
        }
    }

    Process {
        id: pingRunner
        command: [
            "sh", "-c",
            "export LC_ALL=C; ping -c 1 -W 2 1.1.1.1 2>/dev/null | sed -n 's/.*time=\\([0-9.]*\\) ms.*/\\1 ms/p'"
        ]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                if (line.trim().length > 0) root.pingMs = line.trim()
            }
        }
    }

    Timer {
        interval: 2500
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: refreshAll()
    }

    function refreshAll() {
        if (!radioReader.running) radioReader.running = true
        if (!wifiScanner.running) wifiScanner.running = true
    }

    function rescanWifi() {
        root.scanning = true
        root.setBanner("Escaneando redes…", "info")
        nmRunner.command = ["sh", "-c", "export LC_ALL=C; nmcli device wifi rescan 2>/dev/null || true"]
        nmRunner.running = true
    }

    function toggleWifi() {
        root.inputMarked()
        root.wifiOn = !root.wifiOn
        if (root.wifiOn) root.airplaneOn = false
        var target = root.wifiOn ? "on" : "off"
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; " +
            "if [ \"$1\" = \"on\" ]; then rfkill unblock wifi 2>/dev/null || true; fi; " +
            "nmcli radio wifi \"$1\"",
            "_", target
        ])
    }

    function toggleAirplane() {
        root.inputMarked()
        root.airplaneOn = !root.airplaneOn
        if (root.airplaneOn) {
            root.wifiOn = false
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill block all 2>/dev/null || true; nmcli radio all off 2>/dev/null || true; bluetoothctl power off 2>/dev/null || true"])
            root.setBanner("Modo avión activado", "info")
        } else {
            root.wifiOn = true
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill unblock all 2>/dev/null || true; nmcli radio all on 2>/dev/null || true"])
            root.setBanner("Modo avión desactivado", "ok")
        }
    }

    function toggleAutoConnect() {
        if (root.activeSsid.length === 0) return
        root.inputMarked()
        root.autoConnectOn = !root.autoConnectOn
        Quickshell.execDetached([
            "nmcli", "connection", "modify", root.activeSsid,
            "connection.autoconnect", root.autoConnectOn ? "yes" : "no"
        ])
        root.setBanner(root.autoConnectOn ? "Autoconexión activada" : "Autoconexión desactivada", "info")
    }

    function connectTo(ssid, pwd, isHidden) {
        if (!ssid || ssid.trim().length === 0) {
            root.setBanner("Ingresa un nombre de red (SSID) válido", "err")
            return
        }
        // La contraseña se entrega por stdin al script puente; en argv solo
        // viajan el SSID y la bandera --hidden, nunca el secreto.
        var cmd = ["/bin/bash", root.wifiConnectScript]
        if (isHidden) cmd.push("--hidden")
        cmd.push(ssid)
        root.setBanner("Conectando a " + ssid + "…", "info")
        nmRunner.pendingSecret = pwd ? pwd : ""
        nmRunner.hasPendingSecret = true
        nmRunner.command = cmd
        nmRunner.running = true
    }

    function connectSaved(ssid) {
        if (!ssid) return
        root.setBanner("Conectando a " + ssid + "…", "info")
        nmRunner.command = ["nmcli", "--wait", "20", "connection", "up", ssid]
        nmRunner.running = true
    }

    function forgetNetwork(ssid) {
        if (!ssid) return
        root.setBanner("Red olvidada: " + ssid, "info")
        nmRunner.command = ["nmcli", "connection", "delete", ssid]
        nmRunner.running = true
    }

    function setDns(preset) {
        root.dnsPreset = preset
        var target = root.vaultSsid.length > 0 ? root.vaultSsid : root.activeSsid
        if (!target) return
        var ignoreAuto = preset === "auto" ? "no" : "yes"
        var dns = preset === "auto" ? "" : (preset === "cloudflare" ? "1.1.1.1 1.0.0.1" : "8.8.8.8 8.8.4.4")
        nmRunner.command = [
            "sh", "-c",
            "export LC_ALL=C; nmcli connection modify \"$1\" ipv4.ignore-auto-dns \"$2\" ipv4.dns \"$3\" && nmcli connection up \"$1\"",
            "_", target, ignoreAuto, dns
        ]
        root.setBanner("Actualizando DNS…", "info")
        nmRunner.running = true
    }

    function toggleHotspot() {
        root.inputMarked()
        root.hotspotOn = !root.hotspotOn
        if (root.hotspotOn) {
            nmRunner.command = [
                "sh", "-c",
                "export LC_ALL=C; " +
                "IFACE=$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2==\"wifi\"{print $1; exit}'); " +
                "[ -n \"$IFACE\" ] || exit 1; " +
                // Sin argumento password: NetworkManager genera la clave y la
                // guarda en el perfil; la Bóveda la lee desde ahí. Así el
                // secreto tampoco aparece en argv.
                "nmcli device wifi hotspot ifname \"$IFACE\" con-name MINATO-Hotspot ssid MINATO-Hotspot && " +
                "notify-send 'MINATO Zona Wi-Fi' 'Zona Wi-Fi activada: MINATO-Hotspot'"
            ]
            root.setBanner("Activando Zona Wi-Fi (clave efímera en Bóveda)…", "ok")
        } else {
            nmRunner.command = [
                "sh", "-c",
                "export LC_ALL=C; nmcli connection down MINATO-Hotspot 2>/dev/null || nmcli connection down Hotspot 2>/dev/null || true"
            ]
            root.setBanner("Zona Wi-Fi desactivada", "info")
        }
        nmRunner.running = true
    }

    // Devuelve true si la copia arrancó; el badge visual lo muestra la pestaña.
    function copySavedPassword() {
        if (!root.savedPassword || clipboardWriter.running) return false
        clipboardWriter.pendingSecret = root.savedPassword
        clipboardWriter.running = true
        return true
    }

    function disconnectActive() {
        if (root.activeSsid.length > 0) {
            Quickshell.execDetached(["nmcli", "connection", "down", root.activeSsid])
            root.setBanner("Desconectado de " + root.activeSsid, "info")
        }
    }
}
