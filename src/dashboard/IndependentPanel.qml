import QtQuick
import "../../resources/themes"
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

Item {
    id: root

    // ---------- Paleta Neón Nocturno con Transparencia ----------
    readonly property color cCard: "#59090B14"
    readonly property color cEdge: "#662E9BFF"
    readonly property color cText: "#F4F7FB"
    readonly property color cSub: "#C3CCDC"
    readonly property color cDim: "#8B96AC"
    readonly property color cAccent: "#BF6BFF"
    readonly property color cBlue: "#2E9BFF"
    readonly property color cElectric: "#00E5FF"
    readonly property color cPink: "#9333EA"
    readonly property color cViolet: "#9333EA"
    readonly property color cOff: "#161C30"

    readonly property string syncFile: Quickshell.env("HOME") + "/.cache/minato-net-sync.json"

    // ---------- Estado ----------
    property date now: new Date()
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    readonly property var cells: buildCells(viewYear, viewMonth)
    readonly property var dayNames: ["Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom"]

    property int cpu: -1
    property int ram: -1
    property int temp: -1
    property int volume: -1
    readonly property string weatherQuery: String(Quickshell.env("MINATO_WEATHER_QUERY") || "").trim()
    readonly property string weatherLabelEnv: String(Quickshell.env("MINATO_WEATHER_LABEL") || "").trim()
    readonly property bool weatherConfigured: weatherQuery.length > 0
    property string weatherLabel: weatherLabelEnv.length > 0 ? weatherLabelEnv : (weatherQuery.length > 0 ? weatherQuery : "Clima")
    property string weatherTemp: "N/D"
    property string weatherDesc: weatherConfigured ? "Sin datos" : "Configura tu ciudad"
    property var weatherForecast: []

    property string trackTitle: "Sin reproducción"
    property string trackArtist: ""
    property string trackArt: ""
    property bool isPlaying: false
    property real length: 0
    property real basePos: 0
    property real baseTime: 0
    property real currentTime: 0

    property var st: ({ wifi: true, bt: false, air: false, dnd: false })

    readonly property var toggles: [
        { key: "wifi", label: "Wi-Fi", icon: "ᯤ", tile: "#332E9BFF", ink: "#2E9BFF" },
        { key: "bt", label: "Bluetooth", icon: "ᛒ", tile: "#332E9BFF", ink: "#2E9BFF" },
        { key: "air", label: "Modo avión", icon: "✈", tile: "#332E9BFF", ink: "#C3CCDC" },
        { key: "dnd", label: "No molestar", icon: "☾", tile: "#332E9BFF", ink: "#2E9BFF" }
    ]

    readonly property var metrics: [
        { icon: "⚙", label: "CPU", ring: "#00E5FF" },
        { icon: "▤", label: "RAM", ring: "#00E5FF" },
        { icon: "🌡", label: "Temp.", ring: "#00E5FF" }
    ]

    // ---------- Fondo ----------
    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: "#0F1424"
        border.color: root.cEdge
        border.width: 1

        Image {
            anchors.fill: parent
            source: Theme.bgOverview
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#36090B14" }
                GradientStop { position: 1.0; color: "#52090B14" }
            }
        }
    }

    // ---------- Funciones ----------
    function buildCells(y, m) {
        var offset = (new Date(y, m, 1).getDay() + 6) % 7
        var daysInMonth = new Date(y, m + 1, 0).getDate()
        var daysInPrev = new Date(y, m, 0).getDate()
        var t = new Date()
        var thisMonth = t.getFullYear() === y && t.getMonth() === m
        var out = []
        var nextDay = 1
        for (var i = 0; i < 42; i++) {
            var d = i - offset + 1
            if (d < 1) {
                out.push({ d: daysInPrev + d, inMonth: false, today: false })
            } else if (d > daysInMonth) {
                out.push({ d: nextDay++, inMonth: false, today: false })
            } else {
                out.push({ d: d, inMonth: true, today: thisMonth && d === t.getDate() })
            }
        }
        return out
    }

    function monthLabel() {
        var s = Qt.locale("es_ES").monthName(viewMonth)
        return s.charAt(0).toUpperCase() + s.slice(1) + " " + viewYear
    }

    function shiftMonth(delta) {
        var m = viewMonth + delta
        if (m < 0) { viewMonth = 11; viewYear = viewYear - 1 }
        else if (m > 11) { viewMonth = 0; viewYear = viewYear + 1 }
        else viewMonth = m
    }

    function clockHtml() {
        var h = now.getHours()
        var mi = ("0" + now.getMinutes()).slice(-2)
        var hh = ("0" + ((h % 12) || 12)).slice(-2)
        var ap = h >= 12 ? "PM" : "AM"
        return "<span style='font-size:46px;font-weight:bold;color:#F4F7FB'>" + hh +
               "</span><span style='font-size:46px;font-weight:bold;color:#BF6BFF'>:" + mi +
               "</span> <span style='font-size:15px;color:#F4F7FB'>" + ap + "</span>"
    }

    function dateLabel() {
        var s = Qt.locale("es_ES").toString(now, "ddd, d 'de' MMM 'de' yyyy")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    function fmt(s) {
        var t = Math.max(0, Math.floor(s))
        return Math.floor(t / 60) + ":" + (t % 60 < 10 ? "0" : "") + (t % 60)
    }

    function subtitleOf(key) {
        if (key === "wifi") return st.air ? "Modo avión" : (st.wifi ? "Conectado" : "Desactivado")
        if (key === "bt") return st.bt ? "Activado" : "Desactivado"
        if (key === "air") return st.air ? "Activado" : "Desactivado"
        return st.dnd ? "Activado" : "Desactivado"
    }

    function parseOptInt(val) {
        if (val === undefined || val === null) return -1
        var s = String(val).trim()
        if (s === "" || s === "N/D" || s === "--") return -1
        var n = parseInt(s, 10)
        return isNaN(n) ? -1 : n
    }

    function metricFrac(i) {
        if (i === 0) return cpu >= 0 ? cpu / 100 : 0
        if (i === 1) return ram >= 0 ? ram / 100 : 0
        return temp >= 0 ? Math.min(1, temp / 100) : 0
    }

    function metricVal(i) {
        if (i === 0) return cpu >= 0 ? (cpu + "%") : "N/D"
        if (i === 1) return ram >= 0 ? (ram + "%") : "N/D"
        return temp >= 0 ? (temp + "°") : "N/D"
    }

    function writeSync(wifiState, airState) {
        var payload = JSON.stringify({
            wifi: !!wifiState,
            air: !!airState,
            updatedAt: Date.now()
        })
        Quickshell.execDetached([
            "bash", "-lc",
            "mkdir -p \"$HOME/.cache\" && printf '%s\\n' '" + payload.replace(/'/g, "'\\''") + "' > '" + root.syncFile + "'"
        ])
    }

    function applySyncFile(raw) {
        var s = raw.trim()
        if (s === "") return
        try {
            var obj = JSON.parse(s)
            var next = Object.assign({}, root.st)
            if (typeof obj.air === "boolean") next.air = obj.air
            if (typeof obj.wifi === "boolean") next.wifi = !next.air && obj.wifi
            root.st = next
        } catch (e) {}
    }

    function setToggle(key, value) {
        var s = Object.assign({}, root.st)
        s[key] = value
        if (key === "air") s.wifi = !value
        if (key === "wifi" && value) s.air = false
        root.st = s

        var cmd = ""
        if (key === "wifi") cmd = "nmcli radio wifi " + (value ? "on" : "off")
        else if (key === "bt") cmd = value ? "bluetoothctl power on" : "bluetoothctl power off"
        else if (key === "air") cmd = value ? "nmcli radio all off" : "nmcli radio all on"
        else cmd = "kwriteconfig6 --file kwinrc --group Notifications --key DoNotDisturb " + (value ? "true" : "false")

        actionProc.command = ["bash", "-lc", cmd + " 2>/dev/null || true"]
        actionProc.running = true

        if (key === "wifi" || key === "air") {
            writeSync(s.wifi && !s.air, s.air)
        }
        stateRefresh.restart()
    }

    function setVolume(percent) {
        var v = Math.max(0, Math.min(100, Math.round(percent)))
        volume = v
        volSetProc.command = ["bash", "-lc", "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + (v / 100).toFixed(2) + " 2>/dev/null || true"]
        volSetProc.running = true
    }

    function control(action) {
        ctrlProc.command = ["bash", "-lc", "playerctl " + action + " 2>/dev/null || true"]
        ctrlProc.running = true
        mediaRefresh.restart()
    }

    function seekTo(sec) {
        basePos = sec
        baseTime = Date.now()
        seekProc.command = ["bash", "-lc", "playerctl position " + sec.toFixed(1) + " 2>/dev/null || true"]
        seekProc.running = true
    }

    function applyMedia(raw) {
        var p = raw.trim().split("@@")
        var playing = (p[0] || "").trim() === "Playing"
        var title = (p[1] || "").trim() || "Sin reproducción"
        var artist = (p[2] || "").trim()
        var art = (p[3] || "").trim()
        var len = parseFloat(p[4])
        var pos = parseFloat(p[5]) || 0
        root.length = len > 0 ? len / 1000000 : 1
        root.trackArt = art
        root.trackArtist = artist
        root.trackTitle = title
        if (playing !== root.isPlaying || Math.abs(pos - root.currentTime) > 1) {
            root.basePos = pos
            root.baseTime = Date.now()
        }
        root.isPlaying = playing
    }

    function applyState(raw) {
        var bt = /bt=(\d+)/.exec(raw)
        var wf = /wf=(\w+)/.exec(raw)
        var s = Object.assign({}, root.st)
        if (bt) s.bt = parseInt(bt[1]) > 0
        if (wf && !s.air) s.wifi = wf[1] === "enabled"
        root.st = s
    }

    // ---------- Temporizadores y Procesos ----------
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.now = new Date() }
    Timer { interval: 3000; running: true; repeat: true; onTriggered: { if (!monitorProc.running) monitorProc.running = true } }
    Timer { interval: 1000; running: true; repeat: true; onTriggered: { if (!mediaProc.running) mediaProc.running = true } }
    Timer { interval: 2000; running: true; repeat: true; onTriggered: { if (!syncReadProc.running) syncReadProc.running = true } }
    Timer { interval: 15000; running: true; repeat: true; onTriggered: { if (!stateProc.running) stateProc.running = true } }
    Timer { id: mediaRefresh; interval: 300; onTriggered: mediaProc.running = true }
    Timer { id: stateRefresh; interval: 1200; onTriggered: stateProc.running = true }
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            if (root.isPlaying && root.length > 0) root.currentTime = Math.min(root.length, root.basePos + (Date.now() - root.baseTime) / 1000)
            else root.currentTime = root.basePos
        }
    }

    Component.onCompleted: {
        monitorProc.running = true
        mediaProc.running = true
        stateProc.running = true
        syncReadProc.running = true
        if (root.weatherConfigured) weatherProc.running = true
    }

    Process {
        id: monitorProc
        command: [
            "bash",
            Qt.resolvedUrl("../../scripts/system/monitor.sh").toString().replace(/^file:\/\//, ""),
            "--extended"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var kv = {}
                var lines = text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var idx = lines[i].indexOf("=")
                    if (idx < 0) continue
                    kv[lines[i].slice(0, idx).trim()] = lines[i].slice(idx + 1).trim()
                }
                root.cpu = root.parseOptInt(kv["cpu"])
                root.ram = root.parseOptInt(kv["ram"])
                root.temp = root.parseOptInt(kv["temp"])
                root.volume = root.parseOptInt(kv["volume"])
            }
        }
    }
    Process {
        id: weatherProc
        command: [
            "python3", "-c",
            "import datetime, json, os, urllib.parse, urllib.request\n" +
            "try:\n" +
            "    query = os.environ.get('MINATO_WEATHER_QUERY', '').strip()\n" +
            "    label = os.environ.get('MINATO_WEATHER_LABEL', '').strip() or query or 'Clima'\n" +
            "    if not query:\n" +
            "        print(json.dumps({'temp': 'N/D', 'desc': 'Configura tu ciudad', 'fc': [], 'label': label}))\n" +
            "        raise SystemExit(0)\n" +
            "    req = urllib.request.Request('https://wttr.in/' + urllib.parse.quote(query, safe='') + '?format=j1&lang=es', headers={'User-Agent': 'MINATO-Shell/1.0'})\n" +
            "    with urllib.request.urlopen(req, timeout=4) as r:\n" +
            "        d = json.loads(r.read().decode('utf-8'))\n" +
            "    cc = (d.get('current_condition') or [{}])[0]\n" +
            "    temp = str(cc.get('temp_C', '')).strip()\n" +
            "    desc_arr = cc.get('lang_es') or cc.get('weatherDesc') or []\n" +
            "    desc = str((desc_arr[0] if desc_arr else {}).get('value', '')).strip()\n" +
            "    days = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb']\n" +
            "    fc = []\n" +
            "    for w in (d.get('weather') or [])[:3]:\n" +
            "        ds = w.get('date', '')\n" +
            "        lbl = '--'\n" +
            "        if ds:\n" +
            "            dt = datetime.date.fromisoformat(ds)\n" +
            "            lbl = days[(dt.weekday() + 1) % 7]\n" +
            "        fc.append({'d': lbl, 'i': '☀', 't': str(w.get('maxtempC', '--')) + '°'})\n" +
            "    print(json.dumps({'temp': (temp + '°C') if temp else 'N/D', 'desc': desc or 'Sin datos', 'fc': fc, 'label': label}))\n" +
            "except Exception:\n" +
            "    pass\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim()
                if (!raw) return
                try {
                    var parsed = JSON.parse(raw)
                    if (parsed.label) root.weatherLabel = parsed.label
                    if (parsed.temp) root.weatherTemp = parsed.temp
                    if (parsed.desc) root.weatherDesc = parsed.desc
                    if (parsed.fc && parsed.fc.length > 0) root.weatherForecast = parsed.fc
                } catch (e) {}
            }
        }
    }
    Process { id: mediaProc; command: ["sh", "-c", "echo \"$(playerctl metadata --format '{{status}}@@{{title}}@@{{artist}}@@{{mpris:artUrl}}@@{{mpris:length}}' 2>/dev/null)@@$(playerctl position 2>/dev/null)\""]; stdout: StdioCollector { onStreamFinished: root.applyMedia(text) } }
    Process { id: stateProc; command: ["sh", "-c", "bt=$(bluetoothctl show 2>/dev/null | grep -c 'Powered: yes'); wf=$(nmcli -t radio wifi 2>/dev/null); echo \"bt=$bt wf=$wf\""]; stdout: StdioCollector { onStreamFinished: root.applyState(text) } }
    Process { id: syncReadProc; command: ["sh", "-c", "cat \"$1\" 2>/dev/null || true", "_", root.syncFile]; stdout: StdioCollector { onStreamFinished: root.applySyncFile(text) } }
    Process { id: volSetProc }
    Process { id: ctrlProc }
    Process { id: seekProc }
    Process { id: actionProc }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 14

        ColumnLayout {
            Layout.preferredWidth: Math.max(230, Math.min(285, root.width * 0.27))
            Layout.fillHeight: true
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: 195
                radius: 18
                clip: true
                color: root.cCard
                border.color: root.cAccent
                border.width: 1.2

                Column {
                    anchors.centerIn: parent
                    spacing: 6
                    Text { anchors.horizontalCenter: parent.horizontalCenter; textFormat: Text.RichText; text: root.clockHtml() }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.dateLabel(); color: root.cSub; font.pixelSize: 13 }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: "— MINATO —"; color: root.cDim; font.pixelSize: 10; font.letterSpacing: 4 }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 68
                radius: 18
                color: root.cCard
                border.color: root.cEdge
                border.width: 1.1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.topMargin: 10
                    anchors.bottomMargin: 10
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: "🔊"; font.pixelSize: 14; color: root.cAccent }
                        Text { text: "Volumen"; color: root.cText; font.pixelSize: 13; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Text { text: root.volume >= 0 ? (root.volume + "%") : "N/D"; color: root.cElectric; font.pixelSize: 12; font.bold: true }
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 16
                        readonly property real volRatio: root.volume >= 0 ? (root.volume / 100) : 0
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width; height: 6; radius: 3; color: root.cOff
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * Math.min(1, parent.volRatio)
                            height: 6; radius: 3
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: root.cAccent }
                                GradientStop { position: 1.0; color: root.cElectric }
                            }
                        }
                        Rectangle {
                            x: Math.max(0, Math.min(parent.width - 12, parent.width * parent.volRatio - 6))
                            anchors.verticalCenter: parent.verticalCenter
                            width: 12; height: 12; radius: 6; color: root.cText
                            border.color: root.cAccent; border.width: 1.5
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onPressed: (mouse) => root.setVolume((mouse.x / width) * 100)
                            onPositionChanged: (mouse) => { if (pressed) root.setVolume((mouse.x / width) * 100) }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 102
                radius: 18
                color: root.cCard
                border.color: root.cEdge
                border.width: 1.1

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 8

                    Repeater {
                        model: 3
                        delegate: Item {
                            required property int index
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Canvas {
                                id: mCanvas
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -5
                                width: Math.min(parent.width, parent.height - 14) * 0.85
                                height: width
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.reset()
                                    var cx = width / 2, cy = height / 2, r = Math.max(8, width / 2 - 4)
                                    ctx.lineWidth = 4.5; ctx.lineCap = "round"
                                    ctx.strokeStyle = "#161C30"
                                    ctx.beginPath(); ctx.arc(cx, cy, r, 0, 2 * Math.PI); ctx.stroke()
                                    ctx.strokeStyle = root.metrics[index].ring
                                    ctx.beginPath()
                                    ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * root.metricFrac(index))
                                    ctx.stroke()
                                }
                                onWidthChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                Connections {
                                    target: root
                                    function onCpuChanged() { mCanvas.requestPaint() }
                                    function onRamChanged() { mCanvas.requestPaint() }
                                    function onTempChanged() { mCanvas.requestPaint() }
                                }
                            }
                            Column {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -5
                                spacing: 0
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.metrics[index].icon; color: root.metrics[index].ring; font.pixelSize: 10 }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.metricVal(index); color: root.cText; font.pixelSize: 12; font.bold: true }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                text: root.metrics[index].label
                                color: root.cSub
                                font.pixelSize: 10
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 270
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 112
                Layout.maximumHeight: 118
                radius: 18
                clip: true
                border.color: root.cEdge
                border.width: 1.1
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#A6161C30" }
                    GradientStop { position: 1.0; color: "#A60F1424" }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 14

                    Text { text: "🌙"; font.pixelSize: 34 }
                    ColumnLayout {
                        spacing: 1
                        Text { text: root.weatherTemp; color: root.cText; font.pixelSize: 28; font.bold: true }
                        Text { Layout.maximumWidth: 220; elide: Text.ElideRight; text: root.weatherDesc; color: root.cBlue; font.pixelSize: 13 }
                        Text { Layout.maximumWidth: 220; elide: Text.ElideRight; text: root.weatherConfigured ? root.weatherLabel : (root.weatherLabel + " · ~/.config/minato-nexus/config.json"); color: root.cDim; font.pixelSize: 11 }
                    }
                    Item { Layout.fillWidth: true }
                    Rectangle {
                        width: 1
                        Layout.fillHeight: true
                        Layout.topMargin: 14
                        Layout.bottomMargin: 14
                        color: "#38FFFFFF"
                    }
                    RowLayout {
                        spacing: 14
                        Repeater {
                            model: root.weatherForecast.length > 0 ? root.weatherForecast : [
                                { d: "--", i: "·", t: "N/D" },
                                { d: "--", i: "·", t: "N/D" },
                                { d: "--", i: "·", t: "N/D" }
                            ]
                            delegate: Column {
                                required property var modelData
                                spacing: 3
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.d; color: root.cSub; font.pixelSize: 11 }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.i; color: "#BF6BFF"; font.pixelSize: 18 }
                                Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t; color: root.cText; font.pixelSize: 11 }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: calCard
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 18
                clip: true
                color: root.cCard
                border.color: root.cViolet
                border.width: 1.2

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.topMargin: 12
                    anchors.bottomMargin: 12
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        Rectangle {
                            width: 26; height: 26; radius: 8
                            color: prevCalMa.containsMouse ? "#33BF6BFF" : "transparent"
                            Text { anchors.centerIn: parent; text: "‹"; color: root.cSub; font.pixelSize: 20 }
                            MouseArea { id: prevCalMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(-1) }
                        }
                        Item { Layout.fillWidth: true }
                        Text { text: "🗓 " + root.monthLabel(); color: root.cText; font.pixelSize: 15; font.bold: true }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            width: 26; height: 26; radius: 8
                            color: nextCalMa.containsMouse ? "#33BF6BFF" : "transparent"
                            Text { anchors.centerIn: parent; text: "›"; color: root.cSub; font.pixelSize: 20 }
                            MouseArea { id: nextCalMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(1) }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 20
                        spacing: 0
                        Repeater {
                            model: root.dayNames
                            Text {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: root.cDim
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }
                    }

                    GridLayout {
                        id: calGrid
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        columns: 7
                        rows: 6
                        rowSpacing: 4
                        columnSpacing: 4

                        Repeater {
                            model: root.cells
                            Item {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                Layout.preferredWidth: 1
                                Layout.preferredHeight: 1

                                Rectangle {
                                    anchors.centerIn: parent
                                    width: Math.min(parent.width, parent.height) - 2
                                    height: width
                                    radius: width / 2
                                    visible: modelData.today
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: root.cAccent }
                                        GradientStop { position: 1.0; color: root.cElectric }
                                    }
                                    border.color: "#FFFFFF"
                                    border.width: 1
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.d
                                    color: modelData.today ? "#FFFFFF" : (modelData.inMonth ? root.cText : "#8B96AC")
                                    opacity: modelData.inMonth ? 1.0 : 0.72
                                    font.pixelSize: 13
                                    font.bold: modelData.today
                                }
                            }
                        }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.preferredWidth: Math.max(230, Math.min(285, root.width * 0.27))
            Layout.fillHeight: true
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 166
                radius: 18
                clip: true
                color: root.cCard
                border.color: root.cEdge
                border.width: 1.1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            width: 52; height: 52; radius: 10; clip: true
                            color: "#0F1424"
                            border.color: root.cViolet; border.width: 1
                            Image {
                                anchors.fill: parent
                                source: root.trackArt
                                fillMode: Image.PreserveAspectCrop
                                visible: root.trackArt !== ""
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "♪"
                                color: root.cAccent
                                font.pixelSize: 22
                                visible: root.trackArt === ""
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Text { text: root.trackTitle; color: root.cText; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                            Text { text: root.trackArtist || "Sin artista"; color: root.cSub; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 12
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 4; radius: 2; color: root.cOff }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * Math.min(1, root.currentTime / root.length)
                            height: 4; radius: 2
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: root.cAccent }
                                GradientStop { position: 1.0; color: root.cElectric }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: (mouse) => root.seekTo(Math.max(0, Math.min(1, mouse.x / width)) * root.length)
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Text { text: root.fmt(root.currentTime); color: root.cDim; font.pixelSize: 10 }
                        Item { Layout.fillWidth: true }
                        Text { text: root.fmt(root.length); color: root.cDim; font.pixelSize: 10 }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 18
                        Text {
                            text: "⏮"
                            color: root.cText; font.pixelSize: 18
                            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.control("previous") }
                        }
                        Rectangle {
                            width: 36; height: 36; radius: 18
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: root.cAccent }
                                GradientStop { position: 1.0; color: root.cElectric }
                            }
                            Text { anchors.centerIn: parent; text: root.isPlaying ? "⏸" : "▶"; color: "#FFFFFF"; font.pixelSize: 16 }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.control("play-pause") }
                        }
                        Text {
                            text: "⏭"
                            color: root.cText; font.pixelSize: 18
                            MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: root.control("next") }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 18
                color: root.cCard
                border.color: root.cEdge
                border.width: 1.1

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 12
                    spacing: 6

                    Repeater {
                        model: root.toggles
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 10

                            Rectangle {
                                Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 9
                                color: modelData.tile
                                border.color: root.st[modelData.key] ? modelData.ink : "transparent"
                                border.width: 1
                                Text { anchors.centerIn: parent; text: modelData.icon; color: modelData.ink; font.pixelSize: 16; font.bold: true }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Text { text: modelData.label; color: root.cText; font.pixelSize: 13; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                                Text { text: root.subtitleOf(modelData.key); color: root.st[modelData.key] ? root.cSub : root.cDim; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                            }
                            Rectangle {
                                Layout.preferredWidth: 40; Layout.preferredHeight: 22; radius: 11
                                color: root.st[modelData.key] ? root.cViolet : root.cOff
                                border.color: root.st[modelData.key] ? root.cAccent : "#8B96AC"
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 150 } }
                                Rectangle {
                                    y: 2
                                    x: root.st[modelData.key] ? parent.width - 20 : 2
                                    width: 18; height: 18; radius: 9
                                    color: "#FFFFFF"
                                    Behavior on x { NumberAnimation { duration: 150 } }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.setToggle(modelData.key, !root.st[modelData.key])
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
