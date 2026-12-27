// SystemService — capa de servicios QML (Fase 5), extraído de OverviewTab.
//
// Instancia por consumidor, NO singleton: la pestaña Inicio crea la suya y
// liga `active` a su `visible`, así el sondeo corre solo con Inicio visible,
// igual que antes de la extracción: telemetría+mini-MPRIS+DND cada 2000 ms
// (triggeredOnStart), clima cada 1800000 ms (30 min) y reintento de clima
// cada 45000 ms con sus condiciones originales (configurado y error o sin
// dato válido). refreshAllVisible() conserva su guarda y sus condiciones;
// la pestaña lo sigue invocando en Component.onCompleted y al hacerse
// visible, sin cambiar cuándo se invoca.
//
// Sin UI: solo estado, procesos, temporizadores, parseo y acciones de
// sistema (mismos comandos, intervalos y textos que tenía la pestaña):
// telemetría (monitor.sh --extended), clima completo (sin ciudad
// configurada no se consulta nada; variables MINATO_WEATHER_* de la Fase 4
// intactas), mini-MPRIS con su caché de carátulas, toggles wifi/bluetooth/
// avión/DND y setVolume/toggleMute/setBrightness/runPlayerctl/
// launchDetached. weatherIconName vive aquí porque es un dato que produce
// el parseo del clima (nombre de icono), no un elemento visual; la pestaña
// solo lo resuelve con Quickshell.iconPath. parseOptInt vive aquí porque
// solo lo usa el parseo de telemetría (fmtSec, que solo pinta, quedó en
// la pestaña junto al reloj y el calendario).
//
// lastInputMs y lastDndInputMs quedan en la pestaña y entran por binding
// (aquí son de solo lectura): las acciones emiten inputMarked() /
// dndInputMarked() para que la pestaña los actualice, como en los demás
// frentes de la Fase 5. El repintado del icono de volumen y del botón de
// clima (Canvas de la pestaña) se dispara desde la pestaña vía Connections
// sobre sys, como hacían los on*Changed originales.
//
// Duplicaciones detectadas con otros servicios (deuda para Fase 1, NO se
// unificó a ciegas porque ningún comando/estado coincide exactamente):
// - toggleWifi/toggleAirplane vs NetworkService: allí el comando va
//   parametrizado por "$1" y con banner de estado; el avión de red no
//   enciende bluetooth al salir ni toca btOn, el de Inicio sí.
// - toggleBluetooth vs BluetoothService.togglePower: parametrizado, con
//   scanning y texto de estado; Inicio usa comandos directos on/off.
// - setBrightness vs DisplayService.applyHardwareBrightness: mismo shell
//   interno, pero allí aplica extraDim y displayTarget (externo/sync).
// - setVolume vs MediaService.setSystemVol: Inicio desmutea antes si
//   estaba en mute y el destino es > 0; Media no.
// - runPlayerctl/mini-MPRIS/fetchMiniCover vs MediaService: allí el
//   destino sale de activePlayer/detectedPlayer, runMpris marca entrada y
//   voltea isPlaying, y la carátula reinicia el fetcher si cambia la
//   pista; Inicio usa mprisSourceRaw, no marca entrada (el volteo de
//   mprisPlaying lo hace la UI) y su fetcher retorna si ya corre, con
//   guarda de claves fallidas propia.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // true mientras la pestaña consumidora está visible; gobierna el sondeo.
    property bool active: false

    // Entradas desde la pestaña (binding); no escribir desde el servicio.
    property double lastInputMs: 0
    property double lastDndInputMs: 0
    signal inputMarked()
    signal dndInputMarked()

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
        if (!root.active) return
        if (!telemetryReader.running) telemetryReader.running = true
        if (!mprisReader.running) mprisReader.running = true
        if (!dndReader.running && !dndToggler.running) dndReader.running = true
        if (!root.weatherHasValidData || (Date.now() - root.lastWeatherSuccessMs) >= 1800000)
            root.refreshWeather(false)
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

    Timer {
        interval: 2000
        running: root.active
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
        running: root.active
        repeat: true
        onTriggered: root.refreshWeather(true)
    }

    Timer {
        interval: 45000 // Reintento automático cada 45 s si no hay conexión o falló
        running: root.active && root.weatherConfigured && (root.weatherError || !root.weatherHasValidData)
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
        root.inputMarked()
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
        root.inputMarked()
        root.volumeMuted = !root.volumeMuted
        Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
    }

    function setBrightness(pct) {
        root.inputMarked()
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
        root.inputMarked()
        root.wifiOn = !root.wifiOn
        if (root.wifiOn) root.airplaneOn = false
        if (root.wifiOn) {
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill unblock wifi 2>/dev/null || true; nmcli radio wifi on"])
        } else {
            Quickshell.execDetached(["nmcli", "radio", "wifi", "off"])
        }
    }

    function toggleBluetooth() {
        root.inputMarked()
        root.btOn = !root.btOn
        if (root.btOn) root.airplaneOn = false
        if (root.btOn) {
            Quickshell.execDetached(["sh", "-c", "export LC_ALL=C; rfkill unblock bluetooth 2>/dev/null || true; bluetoothctl power on"])
        } else {
            Quickshell.execDetached(["bluetoothctl", "power", "off"])
        }
    }

    function toggleAirplane() {
        root.inputMarked()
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
        root.dndInputMarked()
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
}
