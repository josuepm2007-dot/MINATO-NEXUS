import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../resources/themes"
import "../components"

Item {
    id: root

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
    // Barrera extra de la Bóveda: "locked" | "confirming" | "revealed".
    // Contraseña y QR solo se muestran tras confirmación explícita y se
    // auto-ocultan a los MINATO_VAULT_AUTOHIDE_SECONDS (def. 15).
    property string vaultState: "locked"
    property string vaultPendingAction: "" // "reveal" | "copy"
    readonly property bool revealPassword: vaultState === "revealed"
    readonly property string vaultAutohideEnv: String(Quickshell.env("MINATO_VAULT_AUTOHIDE_SECONDS") || "").trim()
    readonly property int vaultAutohideSeconds: {
        var n = parseInt(vaultAutohideEnv, 10)
        return (!isNaN(n) && n > 0) ? n : 15
    }
    property bool copiedBadge: false
    property string dnsPreset: "auto"
    property string pingMs: "—"
    property string viewMode: "networks" // "networks" | "vault"
    property string filterMode: "all"    // "all" | "5g" | "24g" | "saved"
    property string statusText: ""
    property string statusKind: "info"

    property var networks: []
    property var savedSsids: []
    property var filteredNetworks: []

    property bool pwdPromptOpen: false
    property string pwdTargetSsid: ""
    property string pwdInput: ""
    property bool showPwdInput: false

    property bool hiddenOpen: false
    property string hiddenSsid: ""
    property string hiddenPwd: ""
    property double lastInputMs: 0

    // Puente de conexión: la contraseña viaja por stdin, nunca en argv.
    readonly property string wifiConnectScript: Qt.resolvedUrl("../../scripts/network/wifi-connect.sh").toString().replace(/^file:\/\//, "")

    function markInput() {
        root.lastInputMs = Date.now()
    }

    function setBanner(msg, kind) {
        root.statusText = msg
        root.statusKind = kind || "info"
        statusClearTimer.restart()
    }

    function fmtSpeed(bytesPerSec) {
        var kb = Math.max(0, bytesPerSec) / 1024.0
        if (kb >= 1024) return (kb / 1024.0).toFixed(1) + " MB/s"
        return Math.round(kb) + " KB/s"
    }

    function makeQrMatrix(text) {
        var bytes = []
        for (var i = 0; i < text.length; i++) {
            var c = text.charCodeAt(i)
            if (c < 128) bytes.push(c)
            else if (c < 2048) { bytes.push(192 | (c >> 6)); bytes.push(128 | (c & 63)) }
            else { bytes.push(224 | (c >> 12)); bytes.push(128 | ((c >> 6) & 63)); bytes.push(128 | (c & 63)) }
        }
        var cfgs = [
            { v: 1, sz: 21, cap: 17, dataCw: 19, ecCw: 7, align: [] },
            { v: 2, sz: 25, cap: 32, dataCw: 34, ecCw: 10, align: [6, 18] },
            { v: 3, sz: 29, cap: 53, dataCw: 55, ecCw: 15, align: [6, 22] },
            { v: 4, sz: 33, cap: 78, dataCw: 80, ecCw: 20, align: [6, 26] }
        ]
        var cfg = cfgs[3]
        for (var k = 0; k < cfgs.length; k++) {
            if (bytes.length <= cfgs[k].cap) { cfg = cfgs[k]; break }
        }
        if (bytes.length > cfg.cap) bytes = bytes.slice(0, cfg.cap)

        var bits = []
        function pushBits(val, len) {
            for (var b = len - 1; b >= 0; b--) bits.push((val >> b) & 1)
        }
        pushBits(4, 4)
        pushBits(bytes.length, 8)
        for (var j = 0; j < bytes.length; j++) pushBits(bytes[j], 8)
        var maxBits = cfg.dataCw * 8
        for (var t = 0; t < 4 && bits.length < maxBits; t++) bits.push(0)
        while (bits.length % 8 !== 0) bits.push(0)

        var data = []
        for (var p = 0; p < bits.length; p += 8) {
            var bval = 0
            for (var q = 0; q < 8; q++) bval = (bval << 1) | bits[p + q]
            data.push(bval)
        }
        var padToggle = 0
        while (data.length < cfg.dataCw) {
            data.push(padToggle ? 0x11 : 0xec)
            padToggle ^= 1
        }

        var gfExp = new Array(512)
        var gfLog = new Array(256)
        var x = 1
        for (var e = 0; e < 255; e++) {
            gfExp[e] = x
            gfLog[x] = e
            x = x << 1
            if (x & 256) x = x ^ 0x11d
        }
        for (var e2 = 255; e2 < 512; e2++) gfExp[e2] = gfExp[e2 - 255]
        function gfMul(a, b) {
            return (a === 0 || b === 0) ? 0 : gfExp[gfLog[a] + gfLog[b]]
        }

        var gen = [1]
        for (var d = 0; d < cfg.ecCw; d++) {
            var ng = []
            for (var z = 0; z < gen.length + 1; z++) ng.push(0)
            for (var gi = 0; gi < gen.length; gi++) {
                ng[gi] = ng[gi] ^ gen[gi]
                ng[gi + 1] = ng[gi + 1] ^ gfMul(gen[gi], gfExp[d])
            }
            gen = ng
        }
        var ec = []
        for (var ez = 0; ez < cfg.ecCw; ez++) ec.push(0)
        for (var di = 0; di < data.length; di++) {
            var factor = data[di] ^ ec[0]
            ec.shift()
            ec.push(0)
            for (var gj = 1; gj < gen.length; gj++) {
                ec[gj - 1] = ec[gj - 1] ^ gfMul(gen[gj], factor)
            }
        }
        var codewords = data.concat(ec)

        var sz = cfg.sz
        var m = []
        var isFn = []
        for (var r = 0; r < sz; r++) {
            var rowM = []
            var rowF = []
            for (var c2 = 0; c2 < sz; c2++) { rowM.push(0); rowF.push(false) }
            m.push(rowM)
            isFn.push(rowF)
        }
        function setFn(rr, cc, v) {
            if (rr >= 0 && rr < sz && cc >= 0 && cc < sz) {
                m[rr][cc] = v ? 1 : 0
                isFn[rr][cc] = true
            }
        }
        function drawFinder(r0, c0) {
            for (var dr = -1; dr <= 7; dr++) {
                for (var dc = -1; dc <= 7; dc++) {
                    var in7 = dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6
                    var on = in7 && (dr === 0 || dr === 6 || dc === 0 || dc === 6 || (dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4))
                    setFn(r0 + dr, c0 + dc, on)
                }
            }
        }
        drawFinder(0, 0)
        drawFinder(0, sz - 7)
        drawFinder(sz - 7, 0)
        for (var i2 = 8; i2 < sz - 8; i2++) {
            setFn(6, i2, i2 % 2 === 0)
            setFn(i2, 6, i2 % 2 === 0)
        }
        if (cfg.align.length > 0) {
            var ar = cfg.align[1]
            var ac = cfg.align[1]
            for (var dr2 = -2; dr2 <= 2; dr2++) {
                for (var dc2 = -2; dc2 <= 2; dc2++) {
                    setFn(ar + dr2, ac + dc2, Math.max(Math.abs(dr2), Math.abs(dc2)) !== 1)
                }
            }
        }
        setFn(4 * cfg.v + 9, 8, true)

        var fmt = 0x77c4
        for (var fi = 0; fi < 15; fi++) {
            var bit = ((fmt >> (14 - fi)) & 1) === 1
            if (fi < 6) setFn(8, fi, bit)
            else if (fi < 8) setFn(8, fi + 1, bit)
            else setFn(8, sz - 15 + fi, bit)

            if (fi < 7) setFn(sz - 1 - fi, 8, bit)
            else if (fi === 7) setFn(8, 8, bit)
            else if (fi === 8) setFn(7, 8, bit)
            else setFn(14 - fi, 8, bit)
        }

        var bitIdx = 0
        var totalBits = codewords.length * 8
        var up = true
        for (var right = sz - 1; right >= 1; right -= 2) {
            if (right === 6) right = 5
            for (var step = 0; step < sz; step++) {
                var rr = up ? (sz - 1 - step) : step
                for (var lr = 0; lr < 2; lr++) {
                    var cc = right - lr
                    if (!isFn[rr][cc]) {
                        var db = 0
                        if (bitIdx < totalBits) db = (codewords[bitIdx >> 3] >> (7 - (bitIdx & 7))) & 1
                        bitIdx++
                        m[rr][cc] = db ^ (((rr + cc) % 2 === 0) ? 1 : 0)
                    }
                }
            }
            up = !up
        }
        return m
    }

    function applyFilter() {
        var out = []
        for (var i = 0; i < root.networks.length; i++) {
            var n = root.networks[i]
            if (root.filterMode === "5g" && n.freq < 4900) continue
            if (root.filterMode === "24g" && n.freq >= 4900) continue
            if (root.filterMode === "saved" && !n.saved) continue
            out.push(n)
        }
        root.filteredNetworks = out
    }

    function inspectVaultFor(ssid) {
        var target = (ssid && ssid.length > 0) ? ssid : (root.activeSsid.length > 0 ? root.activeSsid : (root.savedSsids.length > 0 ? root.savedSsids[0] : ""))
        root.lockVault()
        root.savedPassword = ""
        root.vaultSsid = target
        root.viewMode = "vault"
        root.readPasswordFor(target)
    }

    function lockVault() {
        root.vaultState = "locked"
        root.vaultPendingAction = ""
        vaultAutohideTimer.stop()
    }

    // Ver / Copiar / mostrar QR con la bóveda bloqueada abre primero la
    // confirmación explícita; copiar también la exige si está bloqueada.
    function requestVaultReveal(action) {
        if (root.vaultState === "revealed") {
            if (action === "copy") root.copySavedPassword()
            return
        }
        root.vaultPendingAction = action
        root.vaultState = "confirming"
    }

    function confirmVaultReveal() {
        var action = root.vaultPendingAction
        root.vaultPendingAction = ""
        root.vaultState = "revealed"
        vaultAutohideTimer.restart()
        if (action === "copy") root.copySavedPassword()
    }

    function cancelVaultReveal() {
        root.vaultPendingAction = ""
        root.vaultState = "locked"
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
            qrCanvas.requestPaint()
            return
        }
        passwordReader.command = [
            "nmcli", "-s", "-g", "802-11-wireless-security.psk",
            "connection", "show", ssid
        ]
        passwordReader.running = true
    }

    Timer {
        id: statusClearTimer
        interval: 3500
        repeat: false
        onTriggered: root.statusText = ""
    }

    Timer {
        id: copyBadgeTimer
        interval: 1800
        repeat: false
        onTriggered: root.copiedBadge = false
    }

    Timer {
        id: vaultAutohideTimer
        interval: root.vaultAutohideSeconds * 1000
        repeat: false
        onTriggered: root.lockVault()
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
                root.applyFilter()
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
                qrCanvas.requestPaint()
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
        running: root.visible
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
        root.markInput()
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
        root.markInput()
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
        root.markInput()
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
        root.markInput()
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

    function copySavedPassword() {
        if (!root.savedPassword || clipboardWriter.running) return
        clipboardWriter.pendingSecret = root.savedPassword
        clipboardWriter.running = true
        root.copiedBadge = true
        copyBadgeTimer.restart()
    }

    onVaultSsidChanged: { root.lockVault(); qrCanvas.requestPaint() }
    onSavedPasswordChanged: qrCanvas.requestPaint()
    onVaultStateChanged: qrCanvas.requestPaint()
    onViewModeChanged: if (root.viewMode !== "vault") root.lockVault()
    onVisibleChanged: if (!root.visible) root.lockVault()

    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: "transparent"
        border.width: 0

        // Fondo sutil integrado detrás del vidrio obsidiana
        Image {
            anchors.fill: parent
            source: Theme.bgWifi
            fillMode: Image.PreserveAspectCrop
            opacity: Theme.moduleBgOpacity
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#73090B14" }
                GradientStop { position: 0.55; color: "#80090B14" }
                GradientStop { position: 1.0; color: "#99090B14" }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            // LEFT COLUMN: Wi-Fi Switch + Status Emblem + Actions + Real Telemetry Box
            GlassPanel {
                Layout.preferredWidth: 244
                Layout.minimumWidth: 244
                Layout.maximumWidth: 244
                Layout.fillHeight: true
                cornerRadius: 16
                surfaceOpacity: Theme.glassCardOpacity
                borderAccent: Theme.accentBlue
                borderOpacity: 0.38

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 11
                    spacing: 8

                    // Top Switch Pill Box
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        implicitHeight: 38
                        radius: 11
                        color: "#770F1424"
                        border.width: 1
                        border.color: "#402E9BFF"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 8
                            Text {
                                text: "Interruptor Wi-Fi"
                                color: "#F4F7FB"
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: 44; height: 22; radius: 11
                                color: (root.wifiOn && !root.airplaneOn) ? "#BF6BFF" : "#161C30"
                                border.width: 1; border.color: (root.wifiOn && !root.airplaneOn) ? "#FFFFFF" : "#26FFFFFF"
                                Rectangle {
                                    width: 16; height: 16; radius: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: (root.wifiOn && !root.airplaneOn) ? 24 : 3
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 140 } }
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleWifi() }
                            }
                        }
                    }

                    // Spacer above Wi-Fi emblem so it sits lower from the top switch
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 16
                        Layout.minimumHeight: 14
                    }

                    // Center Circular Wi-Fi Ring + Status
                    Column {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 4

                        Rectangle {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 64; height: 64; radius: 32
                            color: Qt.rgba(0.75, 0.42, 1.00, 0.14)
                            border.width: 2
                            border.color: root.airplaneOn
                                ? "#BF6BFF"
                                : (!root.wifiOn ? "#8B96AC" : (root.activeSsid.length > 0 ? "#BF6BFF" : "#FF4D7E"))

                            Canvas {
                                id: emblemArcCanvas
                                anchors.centerIn: parent
                                width: 34; height: 34
                                property bool isConnected: root.activeSsid.length > 0 && root.wifiOn && !root.airplaneOn
                                property color arcCol: root.airplaneOn ? "#BF6BFF" : (!root.wifiOn ? "#8B96AC" : (isConnected ? "#BF6BFF" : "#FF4D7E"))
                                onArcColChanged: requestPaint()
                                onIsConnectedChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    var cx = width / 2
                                    var cy = height * 0.76
                                    ctx.lineCap = "round"
                                    var radii = [7, 13, 19]
                                    for (var i = 0; i < 3; i++) {
                                        ctx.beginPath()
                                        ctx.arc(cx, cy, radii[i], -Math.PI * 0.78, -Math.PI * 0.22)
                                        ctx.lineWidth = 2.6
                                        ctx.strokeStyle = isConnected ? arcCol : "rgba(198,210,255,0.45)"
                                        ctx.stroke()
                                    }
                                    ctx.beginPath()
                                    ctx.arc(cx, cy, 2.3, 0, Math.PI * 2)
                                    ctx.fillStyle = arcCol
                                    ctx.fill()
                                }
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "Wi-Fi"
                            color: "#FFFFFF"
                            font.pixelSize: 15
                            font.bold: true
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 5
                            Rectangle {
                                width: 7; height: 7; radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.airplaneOn
                                    ? "#BF6BFF"
                                    : (!root.wifiOn ? "#8B96AC" : (root.activeSsid.length > 0 ? "#2EE6A8" : "#FF4D7E"))
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.airplaneOn
                                    ? "Modo avión"
                                    : (!root.wifiOn ? "Apagado" : (root.activeSsid.length > 0 ? "Conectado" : "Desconectado"))
                                color: root.airplaneOn
                                    ? "#BF6BFF"
                                    : (!root.wifiOn ? "#8B96AC" : (root.activeSsid.length > 0 ? "#2EE6A8" : "#FF4D7E"))
                                font.pixelSize: 11
                                font.bold: true
                            }
                        }
                    }

                    // Considerable space between Wi-Fi emblem and lower controls/telemetry
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 24
                    }

                    // Connected SSID + Band Pill
                    RowLayout {
                        visible: root.activeSsid.length > 0 && root.wifiOn && !root.airplaneOn
                        Layout.fillWidth: true
                        spacing: 6
                        Canvas {
                            width: 15; height: 15
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.lineCap = "round"
                                ctx.strokeStyle = "#BF6BFF"
                                ctx.lineWidth = 1.8
                                for (var i = 0; i < 3; i++) {
                                    ctx.beginPath()
                                    ctx.arc(7.5, 11.5, 3 + i * 3.2, -Math.PI * 0.78, -Math.PI * 0.22)
                                    ctx.stroke()
                                }
                                ctx.fillStyle = "#BF6BFF"
                                ctx.beginPath(); ctx.arc(7.5, 11.5, 1.3, 0, Math.PI * 2); ctx.fill()
                            }
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.activeSsid
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.bold: true
                        }
                        Rectangle {
                            Layout.preferredWidth: bandBadgeTxt.implicitWidth + 10
                            Layout.preferredHeight: 19
                            implicitWidth: bandBadgeTxt.implicitWidth + 10
                            implicitHeight: 19
                            radius: 5
                            color: Qt.rgba(0.75, 0.42, 1.00, 0.18)
                            border.width: 1; border.color: Theme.accent
                            Text {
                                id: bandBadgeTxt
                                anchors.centerIn: parent
                                text: root.activeBand
                                color: Theme.accent
                                font.pixelSize: 9
                                font.bold: true
                            }
                        }
                    }

                    // Disconnect + Inspect Key Action Buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            implicitHeight: 28
                            radius: 8
                            opacity: root.activeSsid.length > 0 ? 1.0 : 0.45
                            color: "#660F1424"
                            border.width: 1; border.color: "#24FFFFFF"
                            Text { anchors.centerIn: parent; text: "Desconectar"; color: "#F4F7FB"; font.pixelSize: 11; font.bold: true }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: root.activeSsid.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    if (root.activeSsid.length > 0) {
                                        Quickshell.execDetached(["nmcli", "connection", "down", root.activeSsid])
                                        root.setBanner("Desconectado de " + root.activeSsid, "info")
                                    }
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            implicitHeight: 28
                            radius: 8
                            color: "#24BF6BFF"
                            border.width: 1; border.color: "#55BF6BFF"
                            Text { anchors.centerIn: parent; text: "⚿ Ver clave"; color: "#F4F7FB"; font.pixelSize: 11; font.bold: true }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.inspectVaultFor(root.activeSsid)
                            }
                        }
                    }

                    // Telemetry Box: 4-Bar Señal + dBm | Descarga / Subida | Ping + Medir
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 112
                        implicitHeight: 112
                        radius: 13
                        color: "#77090B14"
                        border.width: 1; border.color: "#402E9BFF"

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 9
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Row {
                                    spacing: 2
                                    Layout.alignment: Qt.AlignVCenter
                                    Repeater {
                                        model: 4
                                        delegate: Rectangle {
                                            required property int index
                                            readonly property int lvl: root.signalPct >= 75 ? 4 : (root.signalPct >= 50 ? 3 : (root.signalPct >= 25 ? 2 : 1))
                                            width: 3; height: 4 + index * 3; radius: 1
                                            anchors.bottom: parent.bottom
                                            color: Theme.accentElectric
                                            opacity: (root.activeSsid.length > 0 && index < lvl) ? 1.0 : 0.25
                                        }
                                    }
                                }
                                Text { text: "Señal"; color: "#C3CCDC"; font.pixelSize: 11 }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.activeSsid.length > 0 ? (root.signalDbm + " dBm") : "—"
                                    color: "#00E5FF"
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    spacing: 1
                                    Text { text: "↓ Descarga"; color: "#C3CCDC"; font.pixelSize: 9 }
                                    Text {
                                        text: root.activeSsid.length > 0 ? root.downSpeedStr : "—"
                                        color: "#00E5FF"; font.pixelSize: 11; font.bold: true
                                    }
                                }
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    spacing: 1
                                    Text { text: "↑ Subida"; color: "#C3CCDC"; font.pixelSize: 9 }
                                    Text {
                                        text: root.activeSsid.length > 0 ? root.upSpeedStr : "—"
                                        color: "#00E5FF"; font.pixelSize: 11; font.bold: true
                                    }
                                }
                            }

                            Rectangle { Layout.fillWidth: true; height: 1; color: Qt.rgba(1, 1, 1, 0.12) }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "Ping  " + (root.activeSsid.length > 0 ? root.pingMs : "—")
                                    color: Theme.success
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Rectangle {
                                    width: 48; height: 21; radius: 6
                                    color: "#660F1424"; border.width: 1; border.color: Qt.rgba(0.75, 0.42, 1.00, 0.55)
                                    Text { anchors.centerIn: parent; text: "Medir"; color: Theme.accentBlue; font.pixelSize: 10; font.bold: true }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pingRunner.running = true }
                                }
                            }
                        }
                    }
                }
            }

            // RIGHT COLUMN: Networks/QR Vault Panel + 3-Toggle Opciones Avanzadas
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 9

                // Top Card: Redes | Claves y QR
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 7

                        // Card Header Row
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            spacing: 6

                            Rectangle {
                                Layout.preferredWidth: 196
                                Layout.preferredHeight: 30
                                implicitWidth: 196
                                implicitHeight: 30
                                radius: 10
                                color: "#88090B14"
                                border.width: 1; border.color: "#382E9BFF"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 2
                                    spacing: 2
                                    Repeater {
                                        model: [
                                            { id: "networks", label: "Redes" },
                                            { id: "vault", label: "Claves y QR" }
                                        ]
                                        delegate: Rectangle {
                                            required property var modelData
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 8
                                            color: root.viewMode === modelData.id ? "#30BF6BFF" : "transparent"
                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                color: root.viewMode === modelData.id ? "#F4F7FB" : "#8B96AC"
                                                font.pixelSize: 11
                                                font.bold: true
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (modelData.id === "vault") root.inspectVaultFor(root.vaultSsid)
                                                    else {
                                                        root.lockVault()
                                                        root.viewMode = "networks"
                                                        root.savedPassword = ""
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: root.statusText.length > 0
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.statusText
                                color: root.statusKind === "ok" ? Theme.success : (root.statusKind === "err" ? "#FF4D7E" : "#C3CCDC")
                                font.pixelSize: 10
                            }

                            Item { visible: root.statusText.length === 0; Layout.fillWidth: true }

                            Rectangle {
                                Layout.preferredWidth: 72; Layout.preferredHeight: 28; implicitWidth: 72; implicitHeight: 28; radius: 8
                                color: "#660F1424"; border.width: 1; border.color: "#452E9BFF"
                                Text { anchors.centerIn: parent; text: "+ Oculta"; color: "#F4F7FB"; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.hiddenOpen = true }
                            }

                            Rectangle {
                                Layout.preferredWidth: 88; Layout.preferredHeight: 28; implicitWidth: 88; implicitHeight: 28; radius: 8
                                color: "#24BF6BFF"; border.width: 1; border.color: "#55BF6BFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: root.scanning ? "Buscando…" : "↻ Actualizar"
                                    color: "#F4F7FB"; font.pixelSize: 10; font.bold: true
                                }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.rescanWifi() }
                            }
                        }

                        // Filter Chips Row (Todas | 5 GHz | 2.4 GHz | Guardadas (N))
                        RowLayout {
                            visible: root.viewMode === "networks" && !root.pwdPromptOpen && !root.hiddenOpen
                            Layout.fillWidth: true
                            Layout.preferredHeight: 24
                            spacing: 5
                            Repeater {
                                model: [
                                    { id: "all", label: "Todas" },
                                    { id: "5g", label: "5 GHz" },
                                    { id: "24g", label: "2.4 GHz" },
                                    { id: "saved", label: "Guardadas (" + root.savedSsids.length + ")" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.preferredWidth: fltLbl.implicitWidth + 16
                                    Layout.preferredHeight: 23
                                    implicitWidth: fltLbl.implicitWidth + 16
                                    implicitHeight: 23
                                    radius: 7
                                    color: root.filterMode === modelData.id ? Qt.rgba(0.75, 0.42, 1.00, 0.20) : "#660F1424"
                                    border.width: 1
                                    border.color: root.filterMode === modelData.id ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                    Text {
                                        id: fltLbl
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: root.filterMode === modelData.id ? Theme.accent : "#C3CCDC"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.filterMode = modelData.id
                                            root.applyFilter()
                                        }
                                    }
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }

                        // Networks ListView
                        ListView {
                            visible: root.viewMode === "networks" && !root.pwdPromptOpen && !root.hiddenOpen
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            model: root.filteredNetworks
                            delegate: Rectangle {
                                id: netItem
                                required property var modelData
                                width: ListView.view ? ListView.view.width : 0
                                height: 43
                                radius: 11
                                color: modelData.inuse ? "#24BF6BFF" : "#660F1424"
                                border.width: 1
                                border.color: modelData.inuse ? "#66BF6BFF" : "#382E9BFF"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 9
                                    spacing: 7

                                    // Crisp Wi-Fi Arcs Icon
                                    Canvas {
                                        width: 18; height: 18
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var lvl = modelData.signal >= 67 ? 3 : (modelData.signal >= 34 ? 2 : 1)
                                            ctx.lineCap = "round"
                                            for (var i = 0; i < 3; i++) {
                                                ctx.beginPath()
                                                ctx.arc(9, 14, 3.5 + i * 3.8, -Math.PI * 0.78, -Math.PI * 0.22)
                                                ctx.lineWidth = 1.9
                                                ctx.strokeStyle = i < lvl ? (modelData.inuse ? "#BF6BFF" : "#C3CCDC") : "rgba(255,255,255,0.18)"
                                                ctx.stroke()
                                            }
                                            ctx.fillStyle = modelData.inuse ? "#BF6BFF" : "#C3CCDC"
                                            ctx.beginPath(); ctx.arc(9, 14, 1.4, 0, Math.PI * 2); ctx.fill()
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: modelData.ssid
                                        color: "#FFFFFF"
                                        font.pixelSize: 12
                                        font.bold: modelData.inuse
                                    }

                                    Text {
                                        text: (modelData.saved ? "Guardada · " : "") + modelData.band
                                        color: Theme.textSecondary
                                        font.pixelSize: 10
                                    }

                                    // Per-row Key + Forget buttons on saved networks
                                    Rectangle {
                                        visible: modelData.saved
                                        width: 24; height: 24; radius: 7
                                        color: Qt.rgba(1, 1, 1, 0.06)
                                        border.width: 1; border.color: Qt.rgba(0.75, 0.42, 1.00, 0.28)
                                        Text { anchors.centerIn: parent; text: "⚿"; color: Theme.accent; font.pixelSize: 12 }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.inspectVaultFor(modelData.ssid)
                                        }
                                    }

                                    Rectangle {
                                        visible: modelData.saved
                                        width: 24; height: 24; radius: 7
                                        color: Qt.rgba(1, 1, 1, 0.06)
                                        border.width: 1; border.color: Qt.rgba(0.98, 0.44, 0.52, 0.40)
                                        Text { anchors.centerIn: parent; text: "✕"; color: Theme.danger; font.pixelSize: 10; font.bold: true }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.forgetNetwork(modelData.ssid)
                                        }
                                    }

                                    Text {
                                        visible: modelData.secured && !modelData.inuse && !modelData.saved
                                        text: "🔒"
                                        color: "#C3CCDC"
                                        font.pixelSize: 10
                                    }

                                    // Connected accent Check circle OR 4-Bar signal strength
                                    Rectangle {
                                        visible: modelData.inuse
                                        width: 22; height: 22; radius: 11
                                        color: Theme.accent
                                        Text { anchors.centerIn: parent; text: "✓"; color: "#090B14"; font.pixelSize: 12; font.bold: true }
                                    }

                                    Row {
                                        visible: !modelData.inuse
                                        spacing: 2
                                        Layout.alignment: Qt.AlignVCenter
                                        Repeater {
                                            model: 4
                                            delegate: Rectangle {
                                                required property int index
                                                readonly property int lvl: netItem.modelData.signal >= 75 ? 4 : (netItem.modelData.signal >= 50 ? 3 : (netItem.modelData.signal >= 25 ? 2 : 1))
                                                width: 3; height: 4 + index * 3; radius: 1
                                                anchors.bottom: parent.bottom
                                                color: Theme.accent
                                                opacity: index < lvl ? 1.0 : 0.22
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    z: -1
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.inuse) return
                                        if (modelData.saved) {
                                            root.connectSaved(modelData.ssid)
                                        } else if (modelData.secured) {
                                            root.pwdTargetSsid = modelData.ssid
                                            root.pwdInput = ""
                                            root.pwdPromptOpen = true
                                        } else {
                                            root.connectTo(modelData.ssid, "", false)
                                        }
                                    }
                                }
                            }
                        }

                        // Claves y QR Vault View
                        ColumnLayout {
                            visible: root.viewMode === "vault" && !root.pwdPromptOpen && !root.hiddenOpen
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 7

                            // Saved SSID Chips
                            Flow {
                                Layout.fillWidth: true
                                spacing: 5
                                Repeater {
                                    model: root.savedSsids
                                    delegate: Rectangle {
                                        required property string modelData
                                        readonly property bool sel: root.vaultSsid === modelData
                                        width: Math.min(chipTxt.implicitWidth + 18, parent ? parent.width : chipTxt.implicitWidth + 18)
                                        height: 23
                                        radius: 7
                                        color: sel ? Qt.rgba(0.75, 0.42, 1.00, 0.20) : "#660F1424"
                                        border.width: 1; border.color: sel ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                        Text {
                                            id: chipTxt
                                            anchors.centerIn: parent
                                            width: Math.min(implicitWidth, parent.width - 18)
                                            elide: Text.ElideRight
                                            text: (modelData === root.activeSsid ? "● " : "") + modelData
                                            color: sel ? "#FFFFFF" : "#C3CCDC"
                                            font.pixelSize: 10
                                            font.bold: sel
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.inspectVaultFor(modelData)
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 8

                                // Left Vault Details
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 11
                                    color: "#88090B14"
                                    border.width: 1; border.color: Qt.rgba(0.75, 0.42, 1.00, 0.42)

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 9
                                        spacing: 6

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: "⚿ Contraseña guardada (" + (root.vaultSsid || "—") + ")"
                                            color: Theme.accentBlue
                                            font.pixelSize: 11
                                            font.bold: true
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 5
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 30; implicitHeight: 30; radius: 7
                                                color: Qt.rgba(0.086, 0.110, 0.188, 0.85); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.16)
                                                Text {
                                                    anchors.verticalCenter: parent.verticalCenter
                                                    anchors.left: parent.left; anchors.leftMargin: 8; anchors.right: parent.right; anchors.rightMargin: 8
                                                    elide: Text.ElideRight
                                                    text: root.savedPassword.length > 0
                                                        ? (root.revealPassword ? root.savedPassword : "••••••••••••")
                                                        : "No guardada"
                                                    color: "#FFFFFF"; font.pixelSize: 11
                                                }
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 54; Layout.preferredHeight: 30; implicitWidth: 54; implicitHeight: 30; radius: 7
                                                color: Theme.bgElevated; border.width: 1; border.color: Theme.accent
                                                Text { anchors.centerIn: parent; text: root.revealPassword ? "Ocultar" : "Ver"; color: Theme.accent; font.pixelSize: 10; font.bold: true }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.revealPassword ? root.lockVault() : root.requestVaultReveal("reveal") }
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 58; Layout.preferredHeight: 30; implicitWidth: 58; implicitHeight: 30; radius: 7
                                                color: Theme.bgElevated; border.width: 1; border.color: Theme.accent
                                                Text { anchors.centerIn: parent; text: root.copiedBadge ? "✓ Lista" : "Copiar"; color: root.copiedBadge ? Theme.success : "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.requestVaultReveal("copy") }
                                            }
                                        }

                                        // Confirmación explícita antes de revelar
                                        RowLayout {
                                            visible: root.vaultState === "confirming"
                                            Layout.fillWidth: true
                                            spacing: 5
                                            Text {
                                                Layout.fillWidth: true
                                                wrapMode: Text.WordWrap
                                                text: "¿Mostrar la contraseña de " + (root.vaultSsid || "—") + "? Se ocultará en " + root.vaultAutohideSeconds + " segundos."
                                                color: "#F4F7FB"; font.pixelSize: 10
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 62; Layout.preferredHeight: 26; implicitWidth: 62; implicitHeight: 26; radius: 7
                                                color: Qt.rgba(1, 1, 1, 0.06); border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.22)
                                                Text { anchors.centerIn: parent; text: "Cancelar"; color: "#C3CCDC"; font.pixelSize: 10; font.bold: true }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cancelVaultReveal() }
                                            }
                                            Rectangle {
                                                Layout.preferredWidth: 62; Layout.preferredHeight: 26; implicitWidth: 62; implicitHeight: 26; radius: 7
                                                color: Qt.rgba(0.75, 0.42, 1.00, 0.22); border.width: 1; border.color: Theme.accent
                                                Text { anchors.centerIn: parent; text: "Mostrar"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.confirmVaultReveal() }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 34; implicitHeight: 34; radius: 7; color: Qt.rgba(1, 1, 1, 0.05)
                                                Column {
                                                    anchors.centerIn: parent; spacing: 1
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "IP Local"; color: "#C3CCDC"; font.pixelSize: 9 }
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, 110); elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: root.localIp; color: "#00E5FF"; font.pixelSize: 10; font.bold: true }
                                                }
                                            }
                                            Rectangle {
                                                Layout.fillWidth: true; Layout.preferredHeight: 34; implicitHeight: 34; radius: 7; color: Qt.rgba(1, 1, 1, 0.05)
                                                Column {
                                                    anchors.centerIn: parent; spacing: 1
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Puerta enlace"; color: "#C3CCDC"; font.pixelSize: 9 }
                                                    Text { anchors.horizontalCenter: parent.horizontalCenter; width: Math.min(implicitWidth, 110); elide: Text.ElideRight; horizontalAlignment: Text.AlignHCenter; text: root.gatewayIp; color: "#00E5FF"; font.pixelSize: 10; font.bold: true }
                                                }
                                            }
                                        }

                                        Item { Layout.fillHeight: true }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4
                                            Text { text: "DNS:"; color: "#C3CCDC"; font.pixelSize: 10 }
                                            Repeater {
                                                model: [
                                                    { id: "auto", label: "Auto" },
                                                    { id: "cloudflare", label: "1.1.1.1" },
                                                    { id: "google", label: "8.8.8.8" }
                                                ]
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    Layout.preferredWidth: 46; Layout.preferredHeight: 22; implicitWidth: 46; implicitHeight: 22; radius: 5
                                                    color: root.dnsPreset === modelData.id ? Theme.accent : Qt.rgba(1, 1, 1, 0.06)
                                                    border.width: 1; border.color: root.dnsPreset === modelData.id ? Theme.accent : Qt.rgba(1, 1, 1, 0.12)
                                                    Text { anchors.centerIn: parent; text: modelData.label; color: "#FFFFFF"; font.pixelSize: 9; font.bold: true }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setDns(modelData.id) }
                                                }
                                            }
                                            Item { Layout.fillWidth: true }
                                            Rectangle {
                                                Layout.preferredWidth: 56; Layout.preferredHeight: 22; implicitWidth: 56; implicitHeight: 22; radius: 5
                                                color: Qt.rgba(0.98, 0.44, 0.52, 0.18); border.width: 1; border.color: Theme.danger
                                                Text { anchors.centerIn: parent; text: "Olvidar"; color: "#FF4D7E"; font.pixelSize: 9; font.bold: true }
                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        root.forgetNetwork(root.vaultSsid)
                                                        root.lockVault()
                                                        root.savedPassword = ""
                                                        root.viewMode = "networks"
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Right Vault QR Share Card
                                Rectangle {
                                    Layout.preferredWidth: 162
                                    Layout.fillHeight: true
                                    radius: 11
                                    color: "#88090B14"
                                    border.width: 1; border.color: Qt.rgba(0.18, 0.61, 1.0, 0.55)

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 8
                                        spacing: 4
                                        Text {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "Compartir Wi-Fi (QR)"
                                            color: "#FFFFFF"; font.pixelSize: 10; font.bold: true
                                        }
                                        Rectangle {
                                            Layout.alignment: Qt.AlignHCenter
                                            width: 98; height: 98; radius: 9
                                            color: root.revealPassword ? "#FFFFFF" : "#161C30"
                                            border.width: root.revealPassword ? 0 : 1
                                            border.color: Qt.rgba(0.75, 0.42, 1.00, 0.55)
                                            Canvas {
                                                id: qrCanvas
                                                anchors.centerIn: parent
                                                width: 86; height: 86
                                                visible: root.revealPassword
                                                Component.onCompleted: requestPaint()
                                                onPaint: {
                                                    var ctx = getContext("2d")
                                                    ctx.clearRect(0, 0, width, height)
                                                    if (!root.revealPassword) return
                                                    var ssidVal = root.vaultSsid || root.activeSsid || "MINATO"
                                                    var payload = "WIFI:T:" + (root.savedPassword.length > 0 ? "WPA" : "nopass") + ";S:" + ssidVal + ";P:" + root.savedPassword + ";;"
                                                    var mat = root.makeQrMatrix(payload)
                                                    var n = mat.length
                                                    var cell = width / n
                                                    ctx.fillStyle = "#090B14"
                                                    for (var y = 0; y < n; y++) {
                                                        for (var x = 0; x < n; x++) {
                                                            if (mat[y][x]) ctx.fillRect(x * cell, y * cell, Math.ceil(cell), Math.ceil(cell))
                                                        }
                                                    }
                                                }
                                            }
                                            Column {
                                                anchors.centerIn: parent
                                                spacing: 3
                                                visible: !root.revealPassword
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "🔒"; font.pixelSize: 20 }
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "QR protegido"; color: "#F4F7FB"; font.pixelSize: 10; font.bold: true }
                                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: "Pulsa para mostrar"; color: "#C3CCDC"; font.pixelSize: 8 }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: !root.revealPassword
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.requestVaultReveal("reveal")
                                            }
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            text: root.vaultSsid || "—"
                                            color: Theme.accent; font.pixelSize: 10; font.bold: true
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                            text: root.revealPassword ? "Escanea con tu celular" : "Protegido hasta confirmar"
                                            color: "#C3CCDC"; font.pixelSize: 9
                                        }
                                    }
                                }
                            }
                        }

                        // Password Prompt Modal View
                        ColumnLayout {
                            visible: root.pwdPromptOpen
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8
                            Item { Layout.fillHeight: true }
                            Text {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: "Contraseña de \"" + root.pwdTargetSsid + "\""
                                color: "#FFFFFF"; font.pixelSize: 13; font.bold: true
                            }
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 280; Layout.maximumWidth: 280; Layout.minimumWidth: 0; Layout.fillWidth: true; Layout.preferredHeight: 36; implicitWidth: 280; implicitHeight: 36; radius: 8
                                color: Theme.bgDeep; border.width: 1; border.color: Theme.accent
                                TextInput {
                                    anchors.fill: parent; anchors.margins: 8
                                    color: "#FFFFFF"; font.pixelSize: 12
                                    echoMode: root.showPwdInput ? TextInput.Normal : TextInput.Password
                                    text: root.pwdInput
                                    onTextChanged: root.pwdInput = text
                                }
                            }
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter; spacing: 8
                                Rectangle {
                                    width: 96; height: 30; radius: 8; color: Theme.bgElevated; border.width: 1; border.color: Theme.accent
                                    Text { anchors.centerIn: parent; text: "Cancelar"; color: "#FFFFFF"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.pwdPromptOpen = false }
                                }
                                Rectangle {
                                    width: 96; height: 30; radius: 8; color: Theme.accent; border.width: 1; border.color: Theme.accent
                                    Text { anchors.centerIn: parent; text: "Conectar"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.connectTo(root.pwdTargetSsid, root.pwdInput, false)
                                            root.pwdPromptOpen = false
                                        }
                                    }
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }

                        // Hidden Network Modal View
                        ColumnLayout {
                            visible: root.hiddenOpen
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8
                            Item { Layout.fillHeight: true }
                            Text { Layout.alignment: Qt.AlignHCenter; text: "Conectar a red oculta"; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true }
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 280; Layout.maximumWidth: 280; Layout.minimumWidth: 0; Layout.fillWidth: true; Layout.preferredHeight: 32; implicitWidth: 280; implicitHeight: 32; radius: 8
                                color: Theme.bgDeep; border.width: 1; border.color: Theme.accent
                                TextInput {
                                    anchors.fill: parent; anchors.margins: 8
                                    color: "#FFFFFF"; font.pixelSize: 12
                                    text: root.hiddenSsid
                                    onTextChanged: root.hiddenSsid = text
                                }
                                Text {
                                    visible: root.hiddenSsid.length === 0
                                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                                    text: "Nombre de la red (SSID)"; color: "#8B96AC"; font.pixelSize: 11
                                }
                            }
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 280; Layout.maximumWidth: 280; Layout.minimumWidth: 0; Layout.fillWidth: true; Layout.preferredHeight: 32; implicitWidth: 280; implicitHeight: 32; radius: 8
                                color: Theme.bgDeep; border.width: 1; border.color: Theme.accent
                                TextInput {
                                    anchors.fill: parent; anchors.margins: 8
                                    color: "#FFFFFF"; font.pixelSize: 12
                                    text: root.hiddenPwd
                                    onTextChanged: root.hiddenPwd = text
                                }
                                Text {
                                    visible: root.hiddenPwd.length === 0
                                    anchors.verticalCenter: parent.verticalCenter; anchors.left: parent.left; anchors.leftMargin: 8
                                    text: "Contraseña (opcional)"; color: "#8B96AC"; font.pixelSize: 11
                                }
                            }
                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter; spacing: 8
                                Rectangle {
                                    width: 96; height: 28; radius: 8; color: Theme.bgElevated; border.width: 1; border.color: Theme.accent
                                    Text { anchors.centerIn: parent; text: "Cancelar"; color: "#FFFFFF"; font.pixelSize: 11 }
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.hiddenOpen = false }
                                }
                                Rectangle {
                                    width: 96; height: 28; radius: 8; color: Theme.accent; border.width: 1; border.color: Theme.accent
                                    Text { anchors.centerIn: parent; text: "Conectar"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                    MouseArea {
                                        anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.connectTo(root.hiddenSsid, root.hiddenPwd, true)
                                            root.hiddenOpen = false
                                        }
                                    }
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }

                // Bottom Card: Opciones Avanzadas (3 equal toggles)
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumHeight: 74
                    Layout.preferredHeight: 74
                    Layout.maximumHeight: 74
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 8
                        anchors.bottomMargin: 8
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            IconImage { source: Quickshell.iconPath("preferences-system"); implicitSize: 13 }
                            Text { text: "Opciones Avanzadas"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                            Item { Layout.fillWidth: true }
                        }

                        // RowLayout (no Row con anchos calculados a mano):
                        // cada opción ocupa 1/3 exacto y nunca se sale de
                        // la tarjeta, sea cual sea el ancho del panel.
                        RowLayout {
                            id: advRow
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 10

                            // 1. Modo Avión
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                Layout.fillHeight: true
                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 6
                                    Canvas {
                                        id: planeIconCanvas
                                        Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                        Layout.alignment: Qt.AlignVCenter
                                        width: 16; height: 16
                                        property bool active: root.airplaneOn
                                        onActiveChanged: requestPaint()
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var s = width / 24.0
                                            ctx.save()
                                            ctx.scale(s, s)
                                            ctx.strokeStyle = active ? "#C3CCDC" : "#C3CCDC"
                                            ctx.lineWidth = 2.0
                                            ctx.lineCap = "round"
                                            ctx.lineJoin = "round"
                                            ctx.beginPath()
                                            // Lucide-style crisp vector airplane
                                            ctx.moveTo(17.8, 19.2)
                                            ctx.lineTo(16, 11)
                                            ctx.lineTo(21.5, 5.5)
                                            ctx.quadraticCurveTo(22.3, 4.7, 21.5, 3.5)
                                            ctx.quadraticCurveTo(20.3, 2.7, 19.5, 3.5)
                                            ctx.lineTo(14, 9)
                                            ctx.lineTo(5.8, 7.2)
                                            ctx.lineTo(4.2, 8.8)
                                            ctx.lineTo(10.5, 12.5)
                                            ctx.lineTo(6.8, 16.2)
                                            ctx.lineTo(4.2, 15.8)
                                            ctx.lineTo(3, 17)
                                            ctx.lineTo(6.5, 18.5)
                                            ctx.lineTo(8, 22)
                                            ctx.lineTo(9.2, 20.8)
                                            ctx.lineTo(8.8, 18.2)
                                            ctx.lineTo(12.5, 14.5)
                                            ctx.lineTo(16.2, 20.8)
                                            ctx.closePath()
                                            ctx.stroke()
                                            ctx.restore()
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 0
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Modo Avión"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Cortar radios"; color: "#C3CCDC"; font.pixelSize: 9 }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: 38; Layout.minimumWidth: 38; Layout.maximumWidth: 38
                                        Layout.preferredHeight: 20; Layout.alignment: Qt.AlignVCenter
                                        width: 38; height: 20; radius: 10
                                        color: root.airplaneOn ? Theme.accent : "#161C30"
                                        border.width: 1; border.color: root.airplaneOn ? "#FFFFFF" : "#26FFFFFF"
                                        Rectangle {
                                            width: 14; height: 14; radius: 7
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: root.airplaneOn ? 21 : 3
                                            color: "#FFFFFF"
                                            Behavior on x { NumberAnimation { duration: 140 } }
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleAirplane() }
                                    }
                                }
                            }

                            // 2. Autoconexión
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                Layout.fillHeight: true
                                opacity: root.activeSsid.length > 0 ? 1.0 : 0.45
                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 6
                                    IconImage { source: Quickshell.iconPath("view-refresh"); implicitSize: 15; Layout.alignment: Qt.AlignVCenter }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 0
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Autoconexión"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.activeSsid.length > 0 ? "Activa en esta red" : "Sin red activa"; color: "#C3CCDC"; font.pixelSize: 9 }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: 38; Layout.minimumWidth: 38; Layout.maximumWidth: 38
                                        Layout.preferredHeight: 20; Layout.alignment: Qt.AlignVCenter
                                        width: 38; height: 20; radius: 10
                                        color: (root.autoConnectOn && root.activeSsid.length > 0) ? Theme.accent : "#161C30"
                                        border.width: 1; border.color: (root.autoConnectOn && root.activeSsid.length > 0) ? "#FFFFFF" : "#26FFFFFF"
                                        Rectangle {
                                            width: 14; height: 14; radius: 7
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: (root.autoConnectOn && root.activeSsid.length > 0) ? 21 : 3
                                            color: "#FFFFFF"
                                            Behavior on x { NumberAnimation { duration: 140 } }
                                        }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleAutoConnect() }
                                    }
                                }
                            }

                            // 3. Zona Wi-Fi
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                Layout.minimumWidth: 0
                                Layout.fillHeight: true
                                opacity: root.airplaneOn ? 0.45 : 1.0
                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 6
                                    IconImage { source: Quickshell.iconPath("network-wireless-hotspot"); implicitSize: 15; Layout.alignment: Qt.AlignVCenter }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 0
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: "Zona Wi-Fi"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: root.hotspotOn ? "MINATO-Hotspot activa" : "Compartir red"; color: "#C3CCDC"; font.pixelSize: 9 }
                                    }
                                    Rectangle {
                                        Layout.preferredWidth: 38; Layout.minimumWidth: 38; Layout.maximumWidth: 38
                                        Layout.preferredHeight: 20; Layout.alignment: Qt.AlignVCenter
                                        width: 38; height: 20; radius: 10
                                        color: root.hotspotOn ? Theme.success : "#161C30"
                                        border.width: 1; border.color: root.hotspotOn ? "#FFFFFF" : "#26FFFFFF"
                                        Rectangle {
                                            width: 14; height: 14; radius: 7
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: root.hotspotOn ? 21 : 3
                                            color: "#FFFFFF"
                                            Behavior on x { NumberAnimation { duration: 140 } }
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: root.airplaneOn ? Qt.ArrowCursor : Qt.PointingHandCursor
                                            onClicked: { if (!root.airplaneOn) root.toggleHotspot() }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
