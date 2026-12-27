import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../resources/themes"
import "../components"

Item {
    id: root

    // ---------- Reloj (inicializado de inmediato, sin "--:--") ----------
    property string clockTime: ""
    property string clockAp: ""
    property string clockDate: ""

    // ---------- Telemetría del sistema ----------
    property int cpuPct: -1
    property int ramPct: -1
    property int tempC: -1
    property int gpuPct: -1
    property int batteryPct: -1
    property string batteryStatus: "N/D"
    property bool onAc: false
    property bool hasAcInfo: false
    property int storagePct: -1
    property string storageLabel: "N/D"
    property int volumePct: -1
    property bool volumeMuted: false
    property int brightnessPct: -1

    // ---------- Clima (ciudad configurable vía MINATO_WEATHER_*) ----------
    readonly property string weatherQuery: String(Quickshell.env("MINATO_WEATHER_QUERY") || "").trim()
    readonly property string weatherLabelEnv: String(Quickshell.env("MINATO_WEATHER_LABEL") || "").trim()
    readonly property bool weatherConfigured: weatherQuery.length > 0
    property string weatherLabel: weatherLabelEnv.length > 0 ? weatherLabelEnv : (weatherQuery.length > 0 ? weatherQuery : "Clima")
    property string weatherTemp: "N/D"
    property string weatherDesc: weatherConfigured ? "Cargando clima…" : "Configura tu ciudad"
    property string weatherIconName: "weather-few-clouds"
    property var weatherForecast: []
    property bool weatherLoading: false
    property bool weatherError: false
    property bool weatherHasValidData: false
    property string weatherStatusMsg: weatherConfigured ? "" : "~/.config/minato-nexus/config.json"
    property double lastWeatherSuccessMs: 0
    property double lastWeatherAttemptMs: 0

    // ---------- Conectividad y DND ----------
    property bool wifiOn: false
    property string wifiSsid: ""
    property bool btOn: false
    property string btDeviceName: ""
    property bool airplaneOn: false
    property bool dndOn: false
    property bool dndAvailable: true
    property string dndStatusMsg: ""

    // ---------- Reproductor MPRIS ----------
    property string mprisTitle: "Sin reproducción"
    property string mprisArtist: "MINATO Audio"
    property string mprisSource: ""
    property string mprisSourceRaw: ""
    property string mprisRawArtUrl: ""
    property string mprisCoverUrl: ""
    property string lastCoverKey: ""
    property var failedCoverKeys: ({})
    property bool mprisPlaying: false
    property real mprisPosSec: 0
    property real mprisLenSec: 0

    // ---------- Control de interacción y calendario ----------
    property double lastInputMs: 0
    property double lastDndInputMs: 0
    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    property var calendarCells: []

    readonly property var monthNames: [
        "Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio",
        "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"
    ]
    readonly property var fullDays: ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"]
    readonly property var shortMonths: ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]

    function markUserInput() {
        root.lastInputMs = Date.now()
    }

    function updateClock() {
        var now = new Date()
        var h24 = now.getHours()
        var m = now.getMinutes()
        root.clockTime = (h24 < 10 ? "0" : "") + h24 + ":" + (m < 10 ? "0" : "") + m
        root.clockAp = ""
        var dayWord = root.fullDays[now.getDay()]
        dayWord = dayWord.charAt(0).toUpperCase() + dayWord.slice(1)
        root.clockDate = dayWord + ", " + now.getDate() + " de " + root.shortMonths[now.getMonth()] + " de " + now.getFullYear()
    }

    function rebuildCalendar() {
        var first = new Date(root.viewYear, root.viewMonth, 1)
        var offset = (first.getDay() + 6) % 7
        var daysInMonth = new Date(root.viewYear, root.viewMonth + 1, 0).getDate()
        var daysInPrev = new Date(root.viewYear, root.viewMonth, 0).getDate()
        var today = new Date()
        var isThisMonth = (today.getFullYear() === root.viewYear && today.getMonth() === root.viewMonth)
        var out = []
        var nextDay = 1
        for (var i = 0; i < 42; i++) {
            var d = i - offset + 1
            if (d < 1) {
                out.push({ d: daysInPrev + d, inMonth: false, today: false })
            } else if (d > daysInMonth) {
                out.push({ d: nextDay++, inMonth: false, today: false })
            } else {
                out.push({ d: d, inMonth: true, today: isThisMonth && d === today.getDate() })
            }
        }
        root.calendarCells = out
    }

    function shiftMonth(delta) {
        var m = root.viewMonth + delta
        if (m < 0) {
            root.viewMonth = 11
            root.viewYear = root.viewYear - 1
        } else if (m > 11) {
            root.viewMonth = 0
            root.viewYear = root.viewYear + 1
        } else {
            root.viewMonth = m
        }
        root.rebuildCalendar()
    }

    function fmtSec(sec) {
        var t = Math.max(0, Math.floor(sec))
        var m = Math.floor(t / 60)
        var s = t % 60
        return m + ":" + (s < 10 ? "0" : "") + s
    }

    function parseOptInt(val) {
        if (val === undefined || val === null) return -1
        var s = String(val).trim()
        if (s === "" || s === "N/D" || s === "--") return -1
        var n = parseInt(s, 10)
        return isNaN(n) ? -1 : n
    }

    function refreshWeather(manual) {
        if (!root.weatherConfigured) {
            root.weatherLoading = false
            root.weatherError = false
            root.weatherDesc = "Configura tu ciudad"
            root.weatherStatusMsg = "~/.config/minato-nexus/config.json"
            return
        }
        if (weatherReader.running) return
        var nowMs = Date.now()
        if (!manual && root.weatherHasValidData && (nowMs - root.lastWeatherSuccessMs) < 1800000)
            return
        if (!manual && !root.weatherHasValidData && (nowMs - root.lastWeatherAttemptMs) < 12000)
            return
        root.lastWeatherAttemptMs = nowMs
        root.weatherLoading = true
        if (!root.weatherHasValidData)
            root.weatherDesc = "Consultando clima…"
        weatherReader.running = true
    }

    function refreshAllVisible() {
        if (!root.visible) return
        if (!telemetryReader.running) telemetryReader.running = true
        if (!mprisReader.running) mprisReader.running = true
        if (!dndReader.running && !dndToggler.running) dndReader.running = true
        if (!root.weatherHasValidData || (Date.now() - root.lastWeatherSuccessMs) >= 1800000)
            root.refreshWeather(false)
    }

    Component.onCompleted: {
        updateClock()
        rebuildCalendar()
        if (root.visible)
            refreshAllVisible()
    }

    onVisibleChanged: {
        if (root.visible) {
            updateClock()
            refreshAllVisible()
        }
    }

    // ---------- Lector de telemetría real (scripts/system/monitor.sh --extended) ----------
    Process {
        id: telemetryReader
        command: [
            "bash",
            Qt.resolvedUrl("../../scripts/system/monitor.sh").toString().replace(/^file:\/\//, ""),
            "--extended"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var kv = {}
                var lines = text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var idx = lines[i].indexOf("=")
                    if (idx < 0) continue
                    kv[lines[i].slice(0, idx).trim()] = lines[i].slice(idx + 1).trim()
                }
                if (kv["cpu"] !== undefined) root.cpuPct = root.parseOptInt(kv["cpu"])
                if (kv["ram"] !== undefined) root.ramPct = root.parseOptInt(kv["ram"])
                if (kv["temp"] !== undefined) root.tempC = root.parseOptInt(kv["temp"])
                if (kv["gpu"] !== undefined) root.gpuPct = root.parseOptInt(kv["gpu"])
                if (kv["battery"] !== undefined) root.batteryPct = root.parseOptInt(kv["battery"])
                if (kv["charging"] !== undefined) root.batteryStatus = kv["charging"]
                if (kv["on_ac"] !== undefined) {
                    root.hasAcInfo = (kv["on_ac"] === "0" || kv["on_ac"] === "1")
                    root.onAc = (kv["on_ac"] === "1")
                }
                var sp = root.parseOptInt(kv["storage_pct"])
                root.storagePct = sp
                if (sp >= 0 && kv["storage_used"] && kv["storage_avail"]) {
                    root.storageLabel = kv["storage_used"] + " usados · " + kv["storage_avail"] + " libres"
                } else {
                    root.storageLabel = "N/D"
                }

                var freshControls = (Date.now() - root.lastInputMs) > 1800
                if (freshControls) {
                    root.volumePct = root.parseOptInt(kv["volume"])
                    if (kv["muted"] !== undefined)
                        root.volumeMuted = (kv["muted"] === "1")
                    root.brightnessPct = root.parseOptInt(kv["brightness"])
                    root.wifiOn = (kv["wifi_radio"] === "enabled" || kv["wifi_radio"] === "activado")
                    root.btOn = (kv["bt_powered"] === "yes")
                    root.airplaneOn = (kv["airplane"] === "1")
                }
                root.wifiSsid = kv["wifi_ssid"] || ""
                root.btDeviceName = kv["bt_device"] || ""
            }
        }
    }

    // ---------- Lector y conmutador real de No molestar (KDE Plasma 6 Wayland) ----------
    Process {
        id: dndReader
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "if command -v gdbus >/dev/null 2>&1; then " +
            "  OUT=$(gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications " +
            "    --method org.freedesktop.DBus.Properties.Get org.freedesktop.Notifications Inhibited 2>/dev/null || true); " +
            "  case \"$OUT\" in *true*) echo '1'; exit 0;; *false*) echo '0'; exit 0;; esac; " +
            "fi; " +
            "if command -v qdbus6 >/dev/null 2>&1; then " +
            "  OUT=$(qdbus6 org.freedesktop.Notifications /org/freedesktop/Notifications " +
            "    org.freedesktop.DBus.Properties.Get org.freedesktop.Notifications Inhibited 2>/dev/null | tr -d '[:space:]' || true); " +
            "  if [ \"$OUT\" = 'true' ]; then echo '1'; exit 0; fi; " +
            "  if [ \"$OUT\" = 'false' ]; then echo '0'; exit 0; fi; " +
            "fi; " +
            "echo 'N/D'"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var val = text.trim()
                if (val === "1" || val === "0") {
                    root.dndAvailable = true
                    root.dndStatusMsg = ""
                    if ((Date.now() - root.lastDndInputMs) > 1500)
                        root.dndOn = (val === "1")
                } else {
                    root.dndAvailable = false
                    root.dndOn = false
                    root.dndStatusMsg = "No disponible"
                }
            }
        }
    }

    Process {
        id: dndToggler
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var res = text.trim()
                if (res === "OK:1") {
                    root.dndAvailable = true
                    root.dndOn = true
                    root.dndStatusMsg = ""
                } else if (res === "OK:0") {
                    root.dndAvailable = true
                    root.dndOn = false
                    root.dndStatusMsg = ""
                } else if (res === "ERR:unavailable") {
                    root.dndAvailable = false
                    root.dndOn = false
                    root.dndStatusMsg = "No disponible"
                } else {
                    root.dndStatusMsg = "Sin permiso DND"
                    if (!dndReader.running) dndReader.running = true
                }
            }
        }
    }

    // ---------- Lector MPRIS ----------
    Process {
        id: mprisReader
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "ACTIVE_P=''; " +
            "for PL in $(playerctl -l 2>/dev/null); do " +
            "  ST=$(playerctl -p \"$PL\" status 2>/dev/null); " +
            "  if [ \"$ST\" = \"Playing\" ]; then ACTIVE_P=\"$PL\"; break; fi; " +
            "  [ -z \"$ACTIVE_P\" ] && ACTIVE_P=\"$PL\"; " +
            "done; " +
            "if [ -n \"$ACTIVE_P\" ]; then " +
            "  MSTAT=$(playerctl -p \"$ACTIVE_P\" status 2>/dev/null || echo Stopped); " +
            "  MTITLE=$(playerctl -p \"$ACTIVE_P\" metadata title 2>/dev/null | tr '|\\n' '  '); " +
            "  MARTIST=$(playerctl -p \"$ACTIVE_P\" metadata artist 2>/dev/null | tr '|\\n' '  '); " +
            "  MART=$(playerctl -p \"$ACTIVE_P\" metadata mpris:artUrl 2>/dev/null | tr '|\\n' '  '); " +
            "  MPOS=$(playerctl -p \"$ACTIVE_P\" position 2>/dev/null | awk '{printf \"%d\", $1}'); " +
            "  MLEN=$(playerctl -p \"$ACTIVE_P\" metadata mpris:length 2>/dev/null | awk '{printf \"%d\", $1/1000000}'); " +
            "else " +
            "  MSTAT='Stopped'; MTITLE=''; MARTIST=''; MART=''; MPOS='0'; MLEN='0'; " +
            "fi; " +
            "echo \"$MSTAT|$MTITLE|$MARTIST|${MPOS:-0}|${MLEN:-0}|$ACTIVE_P|$MART\""
        ]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                var p = line.split("|")
                if (p.length < 7) return
                root.mprisPlaying = (p[0] === "Playing")
                var titleVal = (p[1] || "").trim()
                var artistVal = (p[2] || "").trim()
                root.mprisTitle = titleVal.length > 0 ? titleVal : "Sin reproducción"
                root.mprisArtist = artistVal.length > 0 ? artistVal : "MINATO Audio"
                var posN = parseInt(p[3], 10)
                var lenN = parseInt(p[4], 10)
                root.mprisPosSec = isNaN(posN) ? 0 : Math.max(0, posN)
                root.mprisLenSec = isNaN(lenN) ? 0 : Math.max(0, lenN)
                var rawSrc = (p[5] || "").trim()
                root.mprisSourceRaw = rawSrc
                var lowSrc = rawSrc.toLowerCase()
                if (lowSrc.indexOf("spotify") >= 0) root.mprisSource = "Spotify"
                else if (lowSrc.indexOf("firefox") >= 0) root.mprisSource = "Firefox"
                else if (lowSrc.indexOf("chrom") >= 0 || lowSrc.indexOf("brave") >= 0) root.mprisSource = "Navegador"
                else if (lowSrc.indexOf("elisa") >= 0) root.mprisSource = "Elisa"
                else if (lowSrc.indexOf("vlc") >= 0) root.mprisSource = "VLC"
                else if (rawSrc.length > 0) root.mprisSource = rawSrc.split(".")[0]
                else root.mprisSource = ""
                var artVal = (p.slice(6).join("|") || "").trim()
                root.mprisRawArtUrl = artVal
                var cKey = root.mprisArtist + "||" + root.mprisTitle + "||" + artVal
                if (root.mprisTitle === "Sin reproducción") {
                    root.lastCoverKey = ""
                    root.mprisCoverUrl = ""
                } else if (cKey !== root.lastCoverKey) {
                    var failedTs = root.failedCoverKeys[cKey] || 0
                    if (Date.now() - failedTs > 300000) {
                        root.lastCoverKey = cKey
                        root.fetchMiniCover(artVal, root.mprisArtist, root.mprisTitle, cKey)
                    }
                }
            }
        }
    }

    // ---------- Caché controlada de carátulas ($XDG_CACHE_HOME/minato/covers, máx 20 archivos) ----------
    Process {
        id: miniCoverFetcher
        property string pendingKey: ""
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var path = text.trim()
                if (path.indexOf("file://") === 0) {
                    root.mprisCoverUrl = path
                } else if (miniCoverFetcher.pendingKey.length > 0) {
                    var map = Object.assign({}, root.failedCoverKeys)
                    map[miniCoverFetcher.pendingKey] = Date.now()
                    root.failedCoverKeys = map
                }
            }
        }
    }

    function fetchMiniCover(artUrl, artist, title, cacheKey) {
        if (miniCoverFetcher.running) return
        miniCoverFetcher.pendingKey = cacheKey || ""
        miniCoverFetcher.command = [
            "python3", "-B", "-c",
            "import hashlib, json, os, re, shutil, sys, urllib.parse, urllib.request\n" +
            "art, artist, title = sys.argv[1].strip(), sys.argv[2].strip(), sys.argv[3].strip()\n" +
            "xdg_cache = os.environ.get('XDG_CACHE_HOME', '').strip()\n" +
            "base_cache = os.path.expanduser(xdg_cache) if xdg_cache else os.path.expanduser('~/.cache')\n" +
            "if not os.path.isabs(base_cache):\n" +
            "    base_cache = os.path.expanduser('~/.cache')\n" +
            "cache_dir = os.path.join(base_cache, 'minato', 'covers')\n" +
            "try:\n" +
            "    os.makedirs(cache_dir, mode=0o700, exist_ok=True)\n" +
            "    os.chmod(cache_dir, 0o700)\n" +
            "except OSError:\n" +
            "    sys.exit(0)\n" +
            "key = hashlib.sha256(f'{art}|{artist}|{title}'.encode('utf-8')).hexdigest()[:32]\n" +
            "dst = os.path.join(cache_dir, f'{key}.jpg')\n" +
            "def prune_cache(keep_path):\n" +
            "    try:\n" +
            "        if keep_path and os.path.isfile(keep_path):\n" +
            "            os.utime(keep_path, None)\n" +
            "        files = []\n" +
            "        for fn in os.listdir(cache_dir):\n" +
            "            if not fn.endswith('.jpg'):\n" +
            "                continue\n" +
            "            fp = os.path.join(cache_dir, fn)\n" +
            "            if fp != keep_path and os.path.isfile(fp) and not os.path.islink(fp):\n" +
            "                files.append((os.path.getmtime(fp), fp))\n" +
            "        files.sort(reverse=True)\n" +
            "        for _, old_fp in files[19:]:\n" +
            "            try:\n" +
            "                os.remove(old_fp)\n" +
            "            except OSError:\n" +
            "                pass\n" +
            "    except OSError:\n" +
            "        pass\n" +
            "def save_bytes(data):\n" +
            "    if not data or len(data) <= 512:\n" +
            "        return False\n" +
            "    tmp_dst = os.path.join(cache_dir, f'.{key}.{os.getpid()}.tmp')\n" +
            "    try:\n" +
            "        with open(tmp_dst, 'wb') as f:\n" +
            "            f.write(data)\n" +
            "        os.chmod(tmp_dst, 0o600)\n" +
            "        os.replace(tmp_dst, dst)\n" +
            "        prune_cache(dst)\n" +
            "        return True\n" +
            "    except OSError:\n" +
            "        try:\n" +
            "            if os.path.exists(tmp_dst):\n" +
            "                os.remove(tmp_dst)\n" +
            "        except OSError:\n" +
            "            pass\n" +
            "        return False\n" +
            "if os.path.isfile(dst) and not os.path.islink(dst) and os.path.getsize(dst) > 512:\n" +
            "    prune_cache(dst)\n" +
            "    print('file://' + dst); sys.exit(0)\n" +
            "if art.startswith('file://'):\n" +
            "    p = os.path.realpath(urllib.parse.unquote(art[7:]))\n" +
            "    if os.path.isfile(p) and os.path.getsize(p) > 256:\n" +
            "        tmp_dst = os.path.join(cache_dir, f'.{key}.{os.getpid()}.tmp')\n" +
            "        try:\n" +
            "            shutil.copyfile(p, tmp_dst)\n" +
            "            os.chmod(tmp_dst, 0o600)\n" +
            "            os.replace(tmp_dst, dst)\n" +
            "            prune_cache(dst)\n" +
            "            print('file://' + dst); sys.exit(0)\n" +
            "        except OSError:\n" +
            "            try:\n" +
            "                if os.path.exists(tmp_dst):\n" +
            "                    os.remove(tmp_dst)\n" +
            "            except OSError:\n" +
            "                pass\n" +
            "if art.startswith('http://') or art.startswith('https://'):\n" +
            "    try:\n" +
            "        req = urllib.request.Request(art, headers={'User-Agent': 'Mozilla/5.0'})\n" +
            "        with urllib.request.urlopen(req, timeout=5) as r:\n" +
            "            if save_bytes(r.read(8 * 1024 * 1024)):\n" +
            "                print('file://' + dst); sys.exit(0)\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "clean_t = re.sub(r'\\s*[\\(\\[].*?[\\)\\]]', '', title).strip()\n" +
            "clean_a = re.split(r'[,·&/]|\\bfeat\\.?\\b|\\bft\\.?\\b', artist, flags=re.I)[0].strip()\n" +
            "if clean_a == 'MINATO Audio': clean_a = ''\n" +
            "try:\n" +
            "    q = f'{clean_a} {clean_t}'.strip()\n" +
            "    if q:\n" +
            "        req = urllib.request.Request('https://api.deezer.com/search?limit=3&q=' + urllib.parse.quote(q), headers={'User-Agent': 'Mozilla/5.0'})\n" +
            "        with urllib.request.urlopen(req, timeout=5) as r:\n" +
            "            items = json.loads(r.read(512 * 1024).decode('utf-8')).get('data') or []\n" +
            "            for it in items:\n" +
            "                img_url = (it.get('album') or {}).get('cover_medium') or (it.get('album') or {}).get('cover_big')\n" +
            "                if img_url and (img_url.startswith('https://') or img_url.startswith('http://')):\n" +
            "                    with urllib.request.urlopen(urllib.request.Request(img_url, headers={'User-Agent': 'Mozilla/5.0'}), timeout=5) as ir:\n" +
            "                        if save_bytes(ir.read(8 * 1024 * 1024)):\n" +
            "                            print('file://' + dst); sys.exit(0)\n" +
            "except Exception:\n" +
            "    pass\n",
            artUrl, artist, title
        ]
        miniCoverFetcher.running = true
    }

    // ---------- Clima configurable (30 min auto + reintento offline + conservación de datos válidos) ----------
    Process {
        id: weatherReader
        command: [
            "python3", "-B", "-c",
            "import datetime, json, os, urllib.error, urllib.parse, urllib.request\n" +
            "def pick_icon(code_str, is_day):\n" +
            "    try: c = int(str(code_str).strip())\n" +
            "    except Exception: c = 0\n" +
            "    if c == 113:\n" +
            "        return 'weather-clear' if is_day else 'weather-clear-night'\n" +
            "    if c == 116:\n" +
            "        return 'weather-few-clouds' if is_day else 'weather-few-clouds-night'\n" +
            "    if c in (119, 122):\n" +
            "        return 'weather-overcast' if c == 122 else 'weather-clouds'\n" +
            "    if c in (143, 248, 260):\n" +
            "        return 'weather-fog'\n" +
            "    if c in (200, 386, 389, 392, 395):\n" +
            "        return 'weather-storm'\n" +
            "    if c in (176, 263, 266, 293, 296, 353):\n" +
            "        return 'weather-showers-scattered'\n" +
            "    if c in (299, 302, 305, 308, 356, 359, 185, 281, 284, 311, 314, 317, 320):\n" +
            "        return 'weather-showers'\n" +
            "    if c in (179, 182, 227, 230, 323, 326, 329, 332, 335, 338, 350, 362, 365, 368, 371, 374, 377):\n" +
            "        return 'weather-snow'\n" +
            "    return 'weather-few-clouds' if is_day else 'weather-few-clouds-night'\n" +
            "try:\n" +
            "    query = os.environ.get('MINATO_WEATHER_QUERY', '').strip()\n" +
            "    label = os.environ.get('MINATO_WEATHER_LABEL', '').strip() or query or 'Clima'\n" +
            "    if not query:\n" +
            "        print(json.dumps({'ok': False, 'unconfigured': True, 'err': 'Configura tu ciudad', 'label': label}))\n" +
            "        raise SystemExit(0)\n" +
            "    req = urllib.request.Request('https://wttr.in/' + urllib.parse.quote(query, safe='') + '?format=j1&lang=es', headers={'User-Agent': 'MINATO-Shell/1.0'})\n" +
            "    with urllib.request.urlopen(req, timeout=5) as r:\n" +
            "        d = json.loads(r.read().decode('utf-8'))\n" +
            "    cc = (d.get('current_condition') or [{}])[0]\n" +
            "    temp = str(cc.get('temp_C', '')).strip()\n" +
            "    if not temp:\n" +
            "        print(json.dumps({'ok': False, 'err': 'Respuesta climática incompleta'}))\n" +
            "        raise SystemExit(0)\n" +
            "    hr = datetime.datetime.now().hour\n" +
            "    is_day = (6 <= hr < 19)\n" +
            "    desc_arr = cc.get('lang_es') or cc.get('weatherDesc') or []\n" +
            "    desc = str((desc_arr[0] if desc_arr else {}).get('value', '')).strip() or 'Sin descripción'\n" +
            "    cur_icon = pick_icon(cc.get('weatherCode', 116), is_day)\n" +
            "    days = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb']\n" +
            "    fc = []\n" +
            "    for w in (d.get('weather') or [])[:3]:\n" +
            "        ds = w.get('date', '')\n" +
            "        lbl = '--'\n" +
            "        if ds:\n" +
            "            dt = datetime.date.fromisoformat(ds)\n" +
            "            lbl = days[(dt.weekday() + 1) % 7]\n" +
            "        hourly = w.get('hourly') or []\n" +
            "        mid = hourly[len(hourly) // 2] if hourly else {}\n" +
            "        wcode = mid.get('weatherCode', 116)\n" +
            "        tmax = str(w.get('maxtempC', '--'))\n" +
            "        fc.append({'d': lbl, 'icon': pick_icon(wcode, True), 't': tmax + '°'})\n" +
            "    print(json.dumps({'ok': True, 'temp': temp + '°C', 'desc': desc, 'icon': cur_icon, 'fc': fc, 'label': label}))\n" +
            "except urllib.error.URLError:\n" +
            "    print(json.dumps({'ok': False, 'err': 'Sin conexión · Reintentando'}))\n" +
            "except TimeoutError:\n" +
            "    print(json.dumps({'ok': False, 'err': 'Tiempo agotado · Reintentando'}))\n" +
            "except Exception:\n" +
            "    print(json.dumps({'ok': False, 'err': 'Servicio no disponible'}))\n"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.weatherLoading = false
                var raw = text.trim()
                if (!raw) {
                    root.weatherError = true
                    root.weatherStatusMsg = root.weatherHasValidData ? "Último dato válido" : "Sin conexión"
                    if (!root.weatherHasValidData)
                        root.weatherDesc = "Sin conexión"
                    return
                }
                try {
                    var parsed = JSON.parse(raw)
                    if (parsed.label) root.weatherLabel = parsed.label
                    if (parsed.unconfigured) {
                        root.weatherError = false
                        root.weatherDesc = "Configura tu ciudad"
                        root.weatherStatusMsg = "~/.config/minato-nexus/config.json"
                    } else if (parsed.ok) {
                        root.weatherTemp = parsed.temp || "N/D"
                        root.weatherDesc = parsed.desc || "Sin datos"
                        root.weatherIconName = parsed.icon || "weather-few-clouds"
                        if (parsed.fc && parsed.fc.length > 0)
                            root.weatherForecast = parsed.fc
                        root.weatherHasValidData = true
                        root.weatherError = false
                        root.weatherStatusMsg = ""
                        root.lastWeatherSuccessMs = Date.now()
                    } else {
                        root.weatherError = true
                        var msg = parsed.err || "Servicio no disponible"
                        if (root.weatherHasValidData) {
                            root.weatherStatusMsg = "Sin red · Dato previo"
                        } else {
                            root.weatherDesc = msg
                            root.weatherStatusMsg = ""
                            root.weatherIconName = "weather-none-available"
                        }
                    }
                } catch (e) {
                    root.weatherError = true
                    if (!root.weatherHasValidData)
                        root.weatherDesc = "Error al leer clima"
                    else
                        root.weatherStatusMsg = "Dato previo conservado"
                }
            }
        }
        onExited: {
            if (root.weatherLoading) {
                root.weatherLoading = false
                root.weatherError = true
            }
        }
    }

    // ---------- Temporizadores (todos suspendidos cuando root.visible === false) ----------
    Timer {
        interval: 1000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateClock()
    }

    Timer {
        interval: 2000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!telemetryReader.running)
                telemetryReader.running = true
            if (!mprisReader.running)
                mprisReader.running = true
            if (!dndReader.running && !dndToggler.running)
                dndReader.running = true
        }
    }

    Timer {
        interval: 1800000 // 30 minutos
        running: root.visible
        repeat: true
        onTriggered: root.refreshWeather(true)
    }

    Timer {
        interval: 45000 // Reintento automático cada 45 s si no hay conexión o falló
        running: root.visible && root.weatherConfigured && (root.weatherError || !root.weatherHasValidData)
        repeat: true
        onTriggered: root.refreshWeather(true)
    }

    // ---------- Acciones de sistema ----------
    function runPlayerctl(args) {
        var cmd = ["playerctl"]
        if (root.mprisSourceRaw.length > 0) {
            cmd.push("-p")
            cmd.push(root.mprisSourceRaw)
        }
        for (var i = 0; i < args.length; i++) cmd.push(args[i])
        Quickshell.execDetached(cmd)
    }

    function launchDetached(cmd) {
        Quickshell.execDetached([cmd])
    }

    function setVolume(pct) {
        root.markUserInput()
        var target = Math.max(0, Math.min(100, Math.round(pct)))
        root.volumePct = target
        var ratio = (target / 100).toFixed(2)
        if (root.volumeMuted && target > 0) {
            root.volumeMuted = false
            Quickshell.execDetached([
                "sh", "-c",
                "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 2>/dev/null || true; wpctl set-volume @DEFAULT_AUDIO_SINK@ \"$1\"",
                "_", ratio
            ])
        } else {
            Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", ratio])
        }
    }

    function toggleMute() {
        root.markUserInput()
        root.volumeMuted = !root.volumeMuted
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
    }

    function setBrightness(pct) {
        root.markUserInput()
        var p = Math.max(2, Math.min(100, Math.round(pct)))
        root.brightnessPct = p
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; PCT=\"$1\"; " +
            "if command -v qdbus6 >/dev/null 2>&1 && MAX=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax 2>/dev/null) && [ -n \"$MAX\" ] && [ \"$MAX\" -gt 0 ] 2>/dev/null; then " +
            "  VAL=$(( MAX * PCT / 100 )); " +
            "  qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.setBrightness \"$VAL\" >/dev/null 2>&1 || true; " +
            "fi; " +
            "brightnessctl -c backlight set \"${PCT}%\" >/dev/null 2>&1 || brightnessctl set \"${PCT}%\" >/dev/null 2>&1 || true",
            "_", String(p)
        ])
    }

    function toggleWifi() {
        root.markUserInput()
        root.wifiOn = !root.wifiOn
        if (root.wifiOn) root.airplaneOn = false
        if (root.wifiOn) {
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill unblock wifi 2>/dev/null || true; nmcli radio wifi on"])
        } else {
            Quickshell.execDetached(["nmcli", "radio", "wifi", "off"])
        }
    }

    function toggleBluetooth() {
        root.markUserInput()
        root.btOn = !root.btOn
        if (root.btOn) root.airplaneOn = false
        if (root.btOn) {
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill unblock bluetooth 2>/dev/null || true; bluetoothctl power on"])
        } else {
            Quickshell.execDetached(["bluetoothctl", "power", "off"])
        }
    }

    function toggleAirplane() {
        root.markUserInput()
        root.airplaneOn = !root.airplaneOn
        if (root.airplaneOn) {
            root.wifiOn = false
            root.btOn = false
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill block all 2>/dev/null || true; nmcli radio all off 2>/dev/null || true; bluetoothctl power off 2>/dev/null || true"])
        } else {
            root.wifiOn = true
            root.btOn = true
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill unblock all 2>/dev/null || true; nmcli radio all on 2>/dev/null || true; bluetoothctl power on 2>/dev/null || true"])
        }
    }

    function toggleDnd() {
        if (dndToggler.running) return
        root.lastDndInputMs = Date.now()
        var desired = root.dndOn ? "0" : "1"
        dndToggler.command = [
            "sh", "-c",
            "export LC_ALL=C; DESIRED=\"$1\"; " +
            "read_dnd() { " +
            "  if command -v gdbus >/dev/null 2>&1; then " +
            "    O=$(gdbus call --session --dest org.freedesktop.Notifications --object-path /org/freedesktop/Notifications " +
            "      --method org.freedesktop.DBus.Properties.Get org.freedesktop.Notifications Inhibited 2>/dev/null || true); " +
            "    case \"$O\" in *true*) echo 1; return;; *false*) echo 0; return;; esac; " +
            "  fi; " +
            "  if command -v qdbus6 >/dev/null 2>&1; then " +
            "    O=$(qdbus6 org.freedesktop.Notifications /org/freedesktop/Notifications " +
            "      org.freedesktop.DBus.Properties.Get org.freedesktop.Notifications Inhibited 2>/dev/null | tr -d '[:space:]' || true); " +
            "    [ \"$O\" = 'true' ] && { echo 1; return; }; " +
            "    [ \"$O\" = 'false' ] && { echo 0; return; }; " +
            "  fi; " +
            "  echo N/D; " +
            "}; " +
            "CUR=$(read_dnd); " +
            "[ \"$CUR\" = 'N/D' ] && { echo 'ERR:unavailable'; exit 0; }; " +
            "if [ \"$CUR\" != \"$DESIRED\" ]; then " +
            "  if command -v qdbus6 >/dev/null 2>&1; then " +
            "    qdbus6 org.kde.kglobalaccel /component/plasmashell invokeShortcut 'toggle do not disturb' >/dev/null 2>&1 || true; " +
            "  elif command -v gdbus >/dev/null 2>&1; then " +
            "    gdbus call --session --dest org.kde.kglobalaccel --object-path /component/plasmashell " +
            "      --method org.kde.kglobalaccel.Component.invokeShortcut 'toggle do not disturb' >/dev/null 2>&1 || true; " +
            "  fi; " +
            "  sleep 0.12; " +
            "fi; " +
            "AFTER=$(read_dnd); " +
            "if [ \"$AFTER\" = '1' ] || [ \"$AFTER\" = '0' ]; then echo \"OK:$AFTER\"; else echo 'ERR:toggle_failed'; fi",
            "_", desired
        ]
        dndToggler.running = true
    }

    // ---------- Superficie base integrada con MainDashboard (sin doble marco de acento) ----------
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusMd
        clip: true
        color: "transparent"
        border.width: 0

        // Fondo gráfico sutil estilo MINATO Tahoe (integrado detrás del vidrio esmerilado)
        Image {
            anchors.fill: parent
            source: Theme.bgOverview
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: Theme.moduleBgOpacity
        }

        // Velo obsidiana profundo para jerarquía visual limpia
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
            anchors.margins: Theme.spaceMd
            spacing: Theme.spaceMd

            // ================= COLUMNA 1: Reloj + Volumen/Brillo + CPU/RAM/Temp + Batería =================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: Theme.spaceSm

                // Tarjeta 1: Reloj Digital + Fecha + MINATO Control Center + Captura
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 96
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    Column {
                        anchors.centerIn: parent
                        spacing: 3

                        RowLayout {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 2
                            Text {
                                text: (root.clockTime || "00:00").split(":")[0]
                                color: "#F4F7FB"
                                font.pixelSize: 40
                                font.bold: true
                            }
                            Text {
                                text: ":" + ((root.clockTime || "00:00").split(":")[1] || "00")
                                color: "#BF6BFF"
                                font.pixelSize: 40
                                font.bold: true
                            }
                            Text {
                                visible: root.clockAp.length > 0
                                text: root.clockAp
                                color: "#BF6BFF"
                                font.pixelSize: Theme.fontBodySm
                                font.bold: true
                                Layout.alignment: Qt.AlignBottom
                                Layout.bottomMargin: 7
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.clockDate
                            color: "#C3CCDC"
                            font.pixelSize: Theme.fontBodySm
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "MINATO · CONTROL CENTER"
                            color: Theme.accentBlue
                            font.pixelSize: Theme.fontCaption
                            font.letterSpacing: 2.0
                            font.bold: true
                        }
                    }

                    // Botón de captura de pantalla (Spectacle) con respaldo vectorial
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 9
                        width: 26; height: 26; radius: 7
                        color: shotMa.containsMouse ? "#33BF6BFF" : "#18FFFFFF"
                        border.width: 1
                        border.color: shotMa.containsMouse ? "#88BF6BFF" : "#44BF6BFF"

                        Behavior on color { ColorAnimation { duration: 130 } }

                        IconImage {
                            id: shotIcon
                            anchors.centerIn: parent
                            source: Quickshell.iconPath("spectacle")
                            implicitSize: 14
                            visible: status === Image.Ready
                        }
                        Canvas {
                            anchors.centerIn: parent
                            width: 14; height: 14
                            visible: shotIcon.status !== Image.Ready
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = "#C3CCDC"
                                ctx.lineWidth = 1.5
                                ctx.strokeRect(2, 3, 10, 8)
                                ctx.beginPath(); ctx.arc(7, 7, 2.2, 0, Math.PI * 2); ctx.stroke()
                            }
                        }
                        MouseArea {
                            id: shotMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.launchDetached("spectacle")
                        }
                    }
                }

                // Tarjeta 2: Sliders de Volumen (con Mute en icono) y Brillo
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 80
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Control de Volumen + Botón Mute en icono
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    width: 20; height: 20; radius: 6
                                    color: muteMa.containsMouse ? "#28BF6BFF" : "transparent"
                                    border.width: muteMa.containsMouse ? 1 : 0
                                    border.color: "#55BF6BFF"

                                    Canvas {
                                        id: volIconCanvas
                                        anchors.centerIn: parent
                                        width: 14; height: 14
                                        Component.onCompleted: requestPaint()

                                        Connections {
                                            target: root
                                            function onVolumeMutedChanged() { volIconCanvas.requestPaint() }
                                            function onVolumePctChanged() { volIconCanvas.requestPaint() }
                                        }

                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var s = 14.0 / 24.0
                                            ctx.save()
                                            ctx.scale(s, s)
                                            ctx.lineCap = "round"
                                            ctx.lineJoin = "round"

                                            var isMute = root.volumeMuted || root.volumePct === 0
                                            var col = isMute ? Theme.danger : Theme.accentElectric
                                            ctx.strokeStyle = col
                                            ctx.lineWidth = 2.1

                                            ctx.beginPath()
                                            ctx.moveTo(4, 9.5)
                                            ctx.lineTo(8, 9.5)
                                            ctx.lineTo(13, 5.2)
                                            ctx.lineTo(13, 18.8)
                                            ctx.lineTo(8, 14.5)
                                            ctx.lineTo(4, 14.5)
                                            ctx.closePath()
                                            ctx.stroke()

                                            if (isMute) {
                                                ctx.beginPath()
                                                ctx.moveTo(16.5, 9.5); ctx.lineTo(20.5, 14.5)
                                                ctx.moveTo(20.5, 9.5); ctx.lineTo(16.5, 14.5)
                                                ctx.stroke()
                                            } else {
                                                ctx.beginPath()
                                                ctx.arc(13.5, 12, 3.6, -Math.PI * 0.34, Math.PI * 0.34, false)
                                                ctx.stroke()
                                                if (root.volumePct > 40 || root.volumePct < 0) {
                                                    ctx.beginPath()
                                                    ctx.arc(13.5, 12, 6.8, -Math.PI * 0.38, Math.PI * 0.38, false)
                                                    ctx.stroke()
                                                }
                                            }
                                            ctx.restore()
                                        }
                                    }

                                    MouseArea {
                                        id: muteMa
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleMute()
                                    }
                                }

                                Text {
                                    text: "Volumen"
                                    color: "#F4F7FB"
                                    font.pixelSize: Theme.fontBodySm
                                    font.bold: true
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: root.volumeMuted
                                        ? (root.volumePct >= 0 ? ("Mudo (" + root.volumePct + "%)") : "Silenciado")
                                        : (root.volumePct >= 0 ? (root.volumePct + "%") : "N/D")
                                    color: root.volumeMuted ? Theme.danger : Theme.accentElectric
                                    font.pixelSize: Theme.fontCaption
                                    font.bold: true
                                }
                            }

                            Item {
                                id: volSliderItem
                                Layout.fillWidth: true
                                Layout.preferredHeight: 14
                                implicitHeight: 14
                                readonly property real volRatio: root.volumePct > 0 ? (root.volumePct / 100.0) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 5; radius: 2.5
                                    color: "#161C30"
                                    Rectangle {
                                        width: volSliderItem.volRatio > 0 ? Math.max(6, parent.width * volSliderItem.volRatio) : 0
                                        height: parent.height; radius: 2.5
                                        opacity: root.volumeMuted ? 0.45 : 1.0
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 0.65; color: "#00E5FF" }
                                            GradientStop { position: 1.0; color: "#BF6BFF" }
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 12; height: 12; radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - 12, parent.width * volSliderItem.volRatio - 6))
                                    color: "#FFFFFF"
                                    border.width: 2
                                    border.color: root.volumeMuted ? "#FF4D7E" : "#00E5FF"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => root.setVolume((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) root.setVolume((m.x / width) * 100) }
                                }
                            }
                        }

                        // Control de Brillo
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Item {
                                    width: 20; height: 20
                                    IconImage {
                                        id: briIcon
                                        anchors.centerIn: parent
                                        source: Quickshell.iconPath("brightness-high")
                                        implicitSize: 13
                                        visible: status === Image.Ready
                                    }
                                    Canvas {
                                        anchors.centerIn: parent
                                        width: 14; height: 14
                                        visible: briIcon.status !== Image.Ready
                                        Component.onCompleted: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            ctx.strokeStyle = "#BF6BFF"
                                            ctx.lineWidth = 1.6
                                            ctx.beginPath(); ctx.arc(7, 7, 3, 0, Math.PI * 2); ctx.stroke()
                                        }
                                    }
                                }
                                Text { text: "Brillo"; color: "#F4F7FB"; font.pixelSize: Theme.fontBodySm; font.bold: true }
                                Item { Layout.fillWidth: true }
                                Text { text: root.brightnessPct >= 0 ? (root.brightnessPct + "%") : "N/D"; color: "#00E5FF"; font.pixelSize: Theme.fontCaption; font.bold: true }
                            }

                            Item {
                                id: briSliderItem
                                Layout.fillWidth: true
                                Layout.preferredHeight: 14
                                implicitHeight: 14
                                readonly property real briRatio: root.brightnessPct > 0 ? (root.brightnessPct / 100.0) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 5; radius: 2.5
                                    color: "#161C30"
                                    Rectangle {
                                        width: briSliderItem.briRatio > 0 ? Math.max(6, parent.width * briSliderItem.briRatio) : 0
                                        height: parent.height; radius: 2.5
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: "#00E5FF" }
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 12; height: 12; radius: 6
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - 12, parent.width * briSliderItem.briRatio - 6))
                                    color: "#FFFFFF"
                                    border.width: 2; border.color: "#00E5FF"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => root.setBrightness((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) root.setBrightness((m.x / width) * 100) }
                                }
                            }
                        }
                    }
                }

                // Tarjeta 3: Indicadores circulares CPU, RAM y Temperatura
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 86
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: Theme.spaceXs

                        Repeater {
                            model: [
                                { kind: "cpu", label: "CPU", ring: "#00E5FF" },
                                { kind: "ram", label: "RAM", ring: "#00E5FF" },
                                { kind: "temp", label: "Temp.", ring: "#00E5FF" }
                            ]
                            delegate: ColumnLayout {
                                required property var modelData
                                readonly property real fracVal: modelData.kind === "cpu"
                                    ? (root.cpuPct > 0 ? root.cpuPct / 100.0 : 0)
                                    : (modelData.kind === "ram"
                                        ? (root.ramPct > 0 ? root.ramPct / 100.0 : 0)
                                        : (root.tempC > 0 ? Math.min(1.0, root.tempC / 100.0) : 0))
                                readonly property string displayVal: modelData.kind === "cpu"
                                    ? (root.cpuPct >= 0 ? (root.cpuPct + "%") : "N/D")
                                    : (modelData.kind === "ram"
                                        ? (root.ramPct >= 0 ? (root.ramPct + "%") : "N/D")
                                        : (root.tempC >= 0 ? (root.tempC + "°") : "N/D"))
                                Layout.fillWidth: true
                                spacing: 1

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 50
                                    Layout.preferredHeight: 50
                                    implicitWidth: 50
                                    implicitHeight: 50

                                    Canvas {
                                        id: ringCanvas
                                        anchors.fill: parent
                                        property real pct: fracVal
                                        property color strokeCol: modelData.ring
                                        Component.onCompleted: requestPaint()
                                        onPctChanged: requestPaint()
                                        onPaint: {
                                            var ctx = getContext("2d")
                                            ctx.clearRect(0, 0, width, height)
                                            var cx = width / 2
                                            var cy = height / 2
                                            var r = 20
                                            ctx.lineWidth = 4.2
                                            ctx.lineCap = "round"

                                            ctx.beginPath()
                                            ctx.arc(cx, cy, r, 0, Math.PI * 2)
                                            ctx.strokeStyle = "#161C30"
                                            ctx.stroke()

                                            if (pct > 0) {
                                                ctx.beginPath()
                                                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * Math.max(0.03, Math.min(1, pct)))
                                                ctx.strokeStyle = strokeCol
                                                ctx.stroke()
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: displayVal
                                        color: "#F4F7FB"
                                        font.pixelSize: Theme.fontCaption
                                        font.bold: true
                                    }
                                }

                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.label
                                    color: "#C3CCDC"
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.launchDetached("plasma-systemmonitor")
                    }
                }

                // Tarjeta 4: Batería y GPU
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 66
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: Theme.spaceXs

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage {
                                id: batIcon
                                source: Quickshell.iconPath("battery-good")
                                implicitSize: 13
                                visible: status === Image.Ready
                            }
                            Text { text: "Batería"; color: "#F4F7FB"; font.pixelSize: Theme.fontBody; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: root.batteryPct >= 0 ? (root.batteryPct + "%") : "N/D"; color: "#00E5FF"; font.pixelSize: Theme.fontBodySm; font.bold: true }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6; radius: 3
                            color: "#161C30"
                            Rectangle {
                                width: root.batteryPct > 0 ? Math.max(6, parent.width * (root.batteryPct / 100)) : 0
                                height: parent.height; radius: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#BF6BFF" }
                                    GradientStop { position: 1.0; color: "#00E5FF" }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.batteryPct >= 0
                                    ? (root.hasAcInfo ? (root.onAc ? "Conectada a corriente" : "En batería") : root.batteryStatus)
                                    : (root.hasAcInfo ? (root.onAc ? "AC conectado (sin batería)" : "Sin batería") : "Sin batería · N/D")
                                color: "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                            }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: root.gpuPct >= 0 ? ("GPU " + root.gpuPct + "%") : "GPU N/D"
                                color: "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                            }
                        }
                    }
                }
            }

            // ================= COLUMNA 2: Clima + Almacenamiento + Calendario =================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: Theme.spaceSm

                // Tarjeta 1: Clima (actualización cada 30 min + botón manual + estado)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 96
                    radius: Theme.radiusMd
                    color: "#DB0F1424"
                    border.width: 1
                    border.color: "#402E9BFF"

                    Rectangle {
                        anchors { top: parent.top; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                        height: 1
                        color: "#22FFFFFF"
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: Theme.spaceSm

                        Item {
                            width: 28; height: 28
                            IconImage {
                                id: curWeatherIcon
                                anchors.centerIn: parent
                                source: Quickshell.iconPath(root.weatherIconName)
                                implicitSize: 26
                                visible: status === Image.Ready
                            }
                            Canvas {
                                anchors.centerIn: parent
                                width: 24; height: 24
                                visible: curWeatherIcon.status !== Image.Ready
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.strokeStyle = "#BF6BFF"
                                    ctx.lineWidth = 1.8
                                    ctx.beginPath()
                                    ctx.arc(10, 13, 4.5, Math.PI * 0.5, Math.PI * 1.65)
                                    ctx.arc(14.5, 11, 4.5, Math.PI * 1.1, Math.PI * 0.25)
                                    ctx.stroke()
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Text {
                                text: root.weatherTemp
                                color: "#F4F7FB"
                                font.pixelSize: Theme.fontDisplay
                                font.bold: true
                            }
                            Text {
                                text: root.weatherDesc
                                color: root.weatherError && !root.weatherHasValidData ? Theme.warning : Theme.accentBlue
                                font.pixelSize: Theme.fontCaption
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                            Text {
                                text: root.weatherLoading
                                    ? (root.weatherLabel + " · Actualizando…")
                                    : (root.weatherStatusMsg.length > 0 ? (root.weatherLabel + " · " + root.weatherStatusMsg) : root.weatherLabel)
                                color: "#C3CCDC"
                                font.pixelSize: Theme.fontCaption
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle { width: 1; Layout.fillHeight: true; color: "#358B96AC" }

                        Row {
                            spacing: 6
                            Repeater {
                                model: root.weatherForecast.length > 0 ? root.weatherForecast : [
                                    { d: "--", icon: "weather-none-available", t: "N/D" },
                                    { d: "--", icon: "weather-none-available", t: "N/D" },
                                    { d: "--", icon: "weather-none-available", t: "N/D" }
                                ]
                                delegate: Column {
                                    required property var modelData
                                    spacing: 2
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.d; color: "#C3CCDC"; font.pixelSize: Theme.fontCaption }
                                    Item {
                                        width: 15; height: 15
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        IconImage {
                                            id: fcIcon
                                            anchors.centerIn: parent
                                            source: Quickshell.iconPath(modelData.icon)
                                            implicitSize: 15
                                            visible: status === Image.Ready
                                        }
                                        Canvas {
                                            anchors.centerIn: parent
                                            width: 14; height: 14
                                            visible: fcIcon.status !== Image.Ready
                                            Component.onCompleted: requestPaint()
                                            onPaint: {
                                                var ctx = getContext("2d")
                                                ctx.clearRect(0, 0, width, height)
                                                ctx.strokeStyle = "#C3CCDC"
                                                ctx.lineWidth = 1.4
                                                ctx.beginPath(); ctx.arc(7, 7, 4, 0, Math.PI * 2); ctx.stroke()
                                            }
                                        }
                                    }
                                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.t; color: "#F4F7FB"; font.pixelSize: Theme.fontCaption }
                                }
                            }
                        }
                    }

                    // Botón discreto de actualización manual de clima
                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 5
                        width: 18; height: 18; radius: 6
                        color: weatherRefreshMa.containsMouse ? "#30BF6BFF" : "transparent"
                        border.width: weatherRefreshMa.containsMouse ? 1 : 0
                        border.color: "#55BF6BFF"

                        Canvas {
                            id: weatherRefreshCanvas
                            anchors.centerIn: parent
                            width: 11; height: 11
                            opacity: root.weatherLoading ? 0.95 : 0.72
                            Component.onCompleted: requestPaint()

                            Connections {
                                target: root
                                function onWeatherLoadingChanged() { weatherRefreshCanvas.requestPaint() }
                            }

                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = root.weatherLoading ? "#00E5FF" : "#C3CCDC"
                                ctx.lineWidth = 1.5
                                ctx.lineCap = "round"
                                ctx.beginPath()
                                ctx.arc(5.5, 5.5, 3.6, 0.4, Math.PI * 1.75, false)
                                ctx.stroke()
                                ctx.beginPath()
                                ctx.moveTo(7.4, 2.3); ctx.lineTo(9.2, 2.5); ctx.lineTo(8.5, 4.3)
                                ctx.stroke()
                            }
                        }

                        MouseArea {
                            id: weatherRefreshMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!root.weatherLoading)
                                    root.refreshWeather(true)
                            }
                        }
                    }
                }

                // Tarjeta 2: Almacenamiento
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 68
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: Theme.spaceXs

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage {
                                id: diskIcon
                                source: Quickshell.iconPath("drive-harddisk")
                                implicitSize: 13
                                visible: status === Image.Ready
                            }
                            Text { text: "Almacenamiento"; color: "#F4F7FB"; font.pixelSize: Theme.fontBody; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: root.storagePct >= 0 ? (root.storagePct + "%") : "N/D"; color: "#00E5FF"; font.pixelSize: Theme.fontBodySm; font.bold: true }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            height: 6; radius: 3
                            color: "#161C30"
                            Rectangle {
                                width: root.storagePct > 0 ? Math.max(6, parent.width * (root.storagePct / 100)) : 0
                                height: parent.height; radius: 3
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#BF6BFF" }
                                    GradientStop { position: 1.0; color: "#00E5FF" }
                                }
                            }
                        }

                        Text {
                            text: root.storageLabel
                            color: "#C3CCDC"
                            font.pixelSize: Theme.fontCaption
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.launchDetached("dolphin")
                    }
                }

                // Tarjeta 3: Calendario mensual interactivo
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 186
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: Theme.spaceXs

                        RowLayout {
                            Layout.fillWidth: true
                            Rectangle {
                                width: 22; height: 22; radius: 6
                                color: prevCalMa.containsMouse ? "#33BF6BFF" : "transparent"
                                Text { anchors.centerIn: parent; text: "‹"; color: "#2E9BFF"; font.pixelSize: 16; font.bold: true }
                                MouseArea { id: prevCalMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(-1) }
                            }
                            Item { Layout.fillWidth: true }
                            Row {
                                spacing: 5
                                IconImage {
                                    source: Quickshell.iconPath("office-calendar")
                                    implicitSize: 13
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: status === Image.Ready
                                }
                                Text {
                                    text: root.monthNames[root.viewMonth] + " " + root.viewYear
                                    color: "#F4F7FB"
                                    font.pixelSize: Theme.fontBody
                                    font.bold: true
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: 22; height: 22; radius: 6
                                color: nextCalMa.containsMouse ? "#33BF6BFF" : "transparent"
                                Text { anchors.centerIn: parent; text: "›"; color: "#2E9BFF"; font.pixelSize: 16; font.bold: true }
                                MouseArea { id: nextCalMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.shiftMonth(1) }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 7
                            Repeater {
                                model: ["Lun", "Mar", "Mié", "Jue", "Vie", "Sáb", "Dom"]
                                delegate: Text {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData
                                    color: "#BF6BFF"
                                    font.pixelSize: Theme.fontCaption
                                    font.bold: true
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 7
                            rowSpacing: 1
                            columnSpacing: 1

                            Repeater {
                                model: root.calendarCells
                                delegate: Item {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 20; height: 20; radius: Theme.radiusSm
                                        visible: modelData.today
                                        border.width: 1; border.color: "#FFFFFF"
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: "#00E5FF" }
                                        }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        text: String(modelData.d)
                                        color: modelData.today ? "#FFFFFF" : (modelData.inMonth ? "#F4F7FB" : "#8B96AC")
                                        font.pixelSize: Theme.fontCaption
                                        font.bold: modelData.today
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ================= COLUMNA 3: Reproductor Musical + Wi-Fi + Bluetooth + Avión + DND =================
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                spacing: Theme.spaceSm

                // Tarjeta 1: Reproductor musical compacto
                GlassPanel {
                    Layout.fillWidth: true
                    implicitHeight: 152
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            ClippingRectangle {
                                width: 48; height: 48; radius: 12
                                contentUnderBorder: true
                                border.width: 1; border.color: "#2AFFFFFF"
                                color: "#0F1424"
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "#BF6BFF" }
                                        GradientStop { position: 1.0; color: "#00E5FF" }
                                    }
                                }
                                Image {
                                    id: miniCoverImg
                                    anchors.fill: parent
                                    source: root.mprisCoverUrl
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    visible: status === Image.Ready
                                }
                                IconImage {
                                    id: miniAudioFallback
                                    anchors.centerIn: parent
                                    visible: miniCoverImg.status !== Image.Ready && status === Image.Ready
                                    source: Quickshell.iconPath("audio-x-generic")
                                    implicitSize: 22
                                }
                                Text {
                                    anchors.centerIn: parent
                                    visible: miniCoverImg.status !== Image.Ready && miniAudioFallback.status !== Image.Ready
                                    text: "♪"
                                    color: "#F4F7FB"
                                    font.pixelSize: 20
                                    font.bold: true
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5
                                    Rectangle {
                                        width: 6; height: 6; radius: 3
                                        color: Theme.accent
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: root.mprisSource.length > 0
                                            ? (root.mprisSource + " · " + (root.mprisPlaying ? "Reproduciendo" : "En pausa"))
                                            : "Sin fuente activa"
                                        color: root.mprisPlaying ? "#BF6BFF" : "#8B96AC"
                                        font.pixelSize: Theme.fontCaption
                                        font.bold: true
                                    }
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: root.mprisTitle
                                    color: "#F4F7FB"
                                    font.pixelSize: Theme.fontBody
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: root.mprisArtist
                                    color: "#C3CCDC"
                                    font.pixelSize: Theme.fontCaption
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Item {
                                id: mediaSliderItem
                                Layout.fillWidth: true
                                Layout.preferredHeight: 10
                                implicitHeight: 10
                                readonly property real mediaRatio: root.mprisLenSec > 0 ? Math.min(1, root.mprisPosSec / root.mprisLenSec) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 4; radius: 2
                                    color: "#161C30"
                                    Rectangle {
                                        width: mediaSliderItem.mediaRatio > 0 ? Math.max(4, parent.width * mediaSliderItem.mediaRatio) : 0
                                        height: parent.height; radius: 2
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: "#00E5FF" }
                                        }
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: (m) => {
                                        if (root.mprisLenSec <= 0) return
                                        var sec = Math.floor((m.x / width) * root.mprisLenSec)
                                        root.runPlayerctl(["position", String(sec)])
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text { text: root.fmtSec(root.mprisPosSec); color: "#8B96AC"; font.pixelSize: Theme.fontCaption }
                                Item { Layout.fillWidth: true }
                                Text { text: root.mprisLenSec > 0 ? root.fmtSec(root.mprisLenSec) : "--:--"; color: "#8B96AC"; font.pixelSize: Theme.fontCaption }
                            }
                        }

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 18

                            Item {
                                width: 26; height: 26
                                Canvas {
                                    anchors.centerIn: parent
                                    width: 12; height: 12
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.fillStyle = "#F4F7FB"
                                        ctx.fillRect(1, 2, 2, 8)
                                        ctx.beginPath(); ctx.moveTo(11, 2); ctx.lineTo(4, 6); ctx.lineTo(11, 10); ctx.closePath(); ctx.fill()
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runPlayerctl(["previous"])
                                }
                            }

                            Rectangle {
                                width: 38; height: 38; radius: 19
                                color: playMa.containsMouse ? Theme.bgElevated : Theme.bgSurface
                                border.width: 1.5
                                border.color: playMa.containsMouse ? Theme.accent : Theme.accent

                                Behavior on border.color { ColorAnimation { duration: 130 } }

                                Canvas {
                                    id: miniPlayCanvas
                                    anchors.centerIn: parent
                                    width: 14; height: 14
                                    property bool playing: root.mprisPlaying
                                    onPlayingChanged: requestPaint()
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.fillStyle = "#FFFFFF"
                                        if (playing) {
                                            ctx.fillRect(2, 1, 3.5, 12)
                                            ctx.fillRect(8.5, 1, 3.5, 12)
                                        } else {
                                            ctx.beginPath(); ctx.moveTo(3, 1); ctx.lineTo(13, 7); ctx.lineTo(3, 13); ctx.closePath(); ctx.fill()
                                        }
                                    }
                                }
                                MouseArea {
                                    id: playMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.mprisPlaying = !root.mprisPlaying
                                        root.runPlayerctl(["play-pause"])
                                    }
                                }
                            }

                            Item {
                                width: 26; height: 26
                                Canvas {
                                    anchors.centerIn: parent
                                    width: 12; height: 12
                                    Component.onCompleted: requestPaint()
                                    onPaint: {
                                        var ctx = getContext("2d")
                                        ctx.clearRect(0, 0, width, height)
                                        ctx.fillStyle = "#F4F7FB"
                                        ctx.beginPath(); ctx.moveTo(1, 2); ctx.lineTo(8, 6); ctx.lineTo(1, 10); ctx.closePath(); ctx.fill()
                                        ctx.fillRect(9, 2, 2, 8)
                                    }
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.runPlayerctl(["next"])
                                }
                            }
                        }
                    }
                }

                // Tarjeta 2: Controles rápidos Wi-Fi, Bluetooth, Modo avión y No molestar
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 224
                    cornerRadius: Theme.radiusMd
                    surfaceOpacity: Theme.glassCardOpacity
                    borderWidth: 1
                    borderOpacity: 0.38
                    borderAccent: Theme.accentBlue

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        Repeater {
                            model: [
                                {
                                    key: "wifi",
                                    title: "Wi-Fi",
                                    icon: "network-wireless",
                                    sub: root.airplaneOn ? "Modo avión" : (root.wifiOn ? (root.wifiSsid || "Activado") : "Desactivado"),
                                    active: root.wifiOn && !root.airplaneOn,
                                    accent: "#BF6BFF"
                                },
                                {
                                    key: "bt",
                                    title: "Bluetooth",
                                    icon: "bluetooth-active",
                                    sub: root.btOn ? (root.btDeviceName || "Activado") : "Desactivado",
                                    active: root.btOn,
                                    accent: "#BF6BFF"
                                },
                                {
                                    key: "air",
                                    title: "Modo avión",
                                    icon: "network-offline",
                                    sub: root.airplaneOn ? "Activado" : "Desactivado",
                                    active: root.airplaneOn,
                                    accent: "#BF6BFF"
                                },
                                {
                                    key: "dnd",
                                    title: "No molestar",
                                    icon: "notifications-disabled",
                                    sub: !root.dndAvailable ? (root.dndStatusMsg || "No disponible") : (root.dndStatusMsg.length > 0 ? root.dndStatusMsg : (root.dndOn ? "Activado" : "Desactivado")),
                                    active: root.dndAvailable && root.dndOn,
                                    accent: "#BF6BFF"
                                }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 13
                                color: modelData.active
                                    ? "#590F1424"
                                    : (tileMa.containsMouse ? "#730F1424" : "#59090B14")
                                readonly property color accentCol: modelData.accent
                                border.width: 1
                                border.color: modelData.active ? Qt.rgba(accentCol.r, accentCol.g, accentCol.b, 0.55) : "#382E9BFF"

                                Behavior on color { ColorAnimation { duration: 130 } }
                                Behavior on border.color { ColorAnimation { duration: 130 } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 9
                                    anchors.rightMargin: 9
                                    spacing: 10

                                    Rectangle {
                                        width: 34; height: 34; radius: Theme.radiusSm
                                        color: modelData.active ? "#2C161C30" : "#18FFFFFF"
                                        border.width: 1
                                        border.color: modelData.active ? "#44BF6BFF" : "#402E9BFF"

                                        IconImage {
                                            id: toggleIconImg
                                            anchors.centerIn: parent
                                            source: Quickshell.iconPath(modelData.icon)
                                            implicitSize: 17
                                            visible: status === Image.Ready
                                        }
                                        Canvas {
                                            anchors.centerIn: parent
                                            width: 16; height: 16
                                            visible: toggleIconImg.status !== Image.Ready
                                            Component.onCompleted: requestPaint()
                                            onPaint: {
                                                var ctx = getContext("2d")
                                                ctx.clearRect(0, 0, width, height)
                                                ctx.strokeStyle = modelData.active ? modelData.accent : "#C3CCDC"
                                                ctx.lineWidth = 1.6
                                                ctx.beginPath(); ctx.arc(8, 8, 5, 0, Math.PI * 2); ctx.stroke()
                                            }
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.title
                                            color: "#F4F7FB"
                                            font.pixelSize: Theme.fontBody
                                            font.bold: true
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.sub
                                            color: modelData.active ? "#BF6BFF" : "#C3CCDC"
                                            font.pixelSize: Theme.fontCaption
                                        }
                                    }

                                    Rectangle {
                                        width: 40; height: 22; radius: 11
                                        color: modelData.active ? Theme.accent : "#161C30"
                                        border.width: 1
                                        border.color: modelData.active ? Theme.accent : "#26FFFFFF"

                                        Rectangle {
                                            width: 16; height: 16; radius: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            x: modelData.active ? 20 : 3
                                            color: "#FFFFFF"
                                            Behavior on x { NumberAnimation { duration: 140 } }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: tileMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.key === "wifi") root.toggleWifi()
                                        else if (modelData.key === "bt") root.toggleBluetooth()
                                        else if (modelData.key === "air") root.toggleAirplane()
                                        else root.toggleDnd()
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
