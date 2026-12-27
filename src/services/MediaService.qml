// MediaService — capa de servicios QML (Fase 5), extraído de MusicTab.
//
// Instancia por consumidor, NO singleton: cada pestaña crea la suya y liga
// `active` a su `visible`, así el sondeo MPRIS (1200 ms, triggeredOnStart)
// corre solo con esa pestaña visible, igual que antes de la extracción.
//
// Sin UI: solo estado y acciones de medios (reproducción MPRIS/playerctl,
// carátulas y letras vía python3, volumen sistema/app con wpctl/playerctl,
// sinks con pactl, ecualizador EasyEffects, historial/likes persistidos en
// music-state.json y temporizador de sueño; mismos comandos, intervalos y
// textos que tenía la pestaña). El temporizador de sueño vive aquí entero
// (conteo + pausa + notify-send): no dependía de `visible` y partirlo
// obligaría a duplicar su estado entre pestaña y servicio.
// Lo visual queda en la pestaña (visualizerMode, rightPane, lyricsOnCover,
// animPhase, eqLabels, playerDotColor, fmtTime, activeLyricIdx y
// lastInputMs): lastInputMs entra por binding y aquí es de solo lectura;
// las acciones emiten inputMarked() para que la pestaña lo actualice.
// El parseo no llamaba funciones visuales (sin requestPaint): la pestaña se
// repinta por bindings sobre este estado, como antes.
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

    property string activePlayer: "auto"
    property string detectedPlayer: ""
    property var availablePlayers: ["auto", "spotify", "firefox", "elisa"]
    property string trackTitle: "Sin reproducción"
    property string trackArtist: "MINATO MPRIS"
    property string trackAlbum: ""
    property string coverUrl: ""
    property string localCoverUrl: ""
    property string lastCoverKey: ""
    property string lastFetchedTrackKey: ""
    property bool isPlaying: false
    property real positionSec: 0
    property real durationSec: 0
    property int systemVolume: -1
    property int appVolume: -1
    property string audioSink: "speakers"
    property var sinkAvailability: ({ speakers: false, bluetooth: false, hdmi: false })
    property string sinkStatusMsg: ""
    property string eqPreset: "flat"
    property var eqBands: [0, 0, 0, 0, 0]
    property bool eqSupported: false
    property string eqStatusText: "Comprobando EasyEffects…"
    property bool lyricsLoading: false
    property var parsedLyrics: [] // [{ timeSec: real, text: string }]
    property var trackHistory: [] // [{ title, artist, album, cover, player }]
    property var likedKeys: []
    property int sleepRemainingSec: 0
    readonly property bool isFavorite: root.isKeyLiked(root.trackArtist + "||" + root.trackTitle)
    property bool shuffleOn: false
    property string loopMode: "None"

    function isKeyLiked(key) {
        return root.likedKeys.indexOf(key) >= 0
    }

    function toggleLikeKey(key) {
        if (!key || root.trackTitle === "Sin reproducción") return
        var copy = root.likedKeys.slice()
        var idx = copy.indexOf(key)
        if (idx >= 0) copy.splice(idx, 1)
        else copy.push(key)
        root.likedKeys = copy
        root.saveMusicState()
    }

    function isSpotifyAd(title, artist) {
        var lowT = (title || "").toLowerCase()
        var lowA = (artist || "").toLowerCase()
        return lowT.indexOf("sin anuncios") >= 0 || lowT === "advertisement" || (lowT === "spotify" && (lowA === "spotify" || lowA === ""))
    }

    function playerctlArgs(extraArgs) {
        var cmd = ["playerctl"]
        var target = ""
        if (root.activePlayer !== "auto") target = root.activePlayer
        else if (root.detectedPlayer && root.detectedPlayer.length > 0) target = root.detectedPlayer
        if (target.length > 0) {
            cmd.push("-p")
            cmd.push(target)
        }
        for (var i = 0; i < extraArgs.length; i++) cmd.push(extraArgs[i])
        return cmd
    }

    function parseOptInt(val) {
        if (val === undefined || val === null) return -1
        var s = String(val).trim()
        if (s === "" || s === "N/D" || s === "--") return -1
        var n = parseInt(s, 10)
        return isNaN(n) ? -1 : n
    }

    function saveMusicState() {
        var payload = JSON.stringify({
            likedKeys: root.likedKeys,
            trackHistory: root.trackHistory
        })
        Quickshell.execDetached([
            "python3", "-c",
            "import json, os, sys\n" +
            "d = os.path.join(os.environ.get('XDG_DATA_HOME') or os.path.expanduser('~/.local/share'), 'minato')\n" +
            "os.makedirs(d, exist_ok=True)\n" +
            "p = os.path.join(d, 'music-state.json')\n" +
            "open(p, 'w', encoding='utf-8').write(sys.argv[1])\n",
            payload
        ])
    }

    Component.onCompleted: {
        musicStateLoader.running = true
        audioCapPoller.running = true
    }

    function presetBands(id) {
        if (id === "bass") return [5, 4, 0, -1, 1]
        if (id === "vocal") return [-2, 1, 4, 3, 1]
        if (id === "night") return [2, 1, -1, -2, -3]
        return [0, 0, 0, 0, 0]
    }

    function fetchLyricsForCurrentTrack() {
        if (root.trackTitle === "Sin reproducción" || root.trackTitle.length === 0) {
            root.parsedLyrics = []
            return
        }
        if (lyricsFetcher.running) lyricsFetcher.running = false
        root.lyricsLoading = true
        root.parsedLyrics = []
        lyricsFetcher.command = [
            "python3", "-c",
            "import json, re, sys, unicodedata, urllib.parse, urllib.request\n" +
            "artist, title = sys.argv[1], sys.argv[2]\n" +
            "def strip_accents(s):\n" +
            "    return ''.join(c for c in unicodedata.normalize('NFKD', s) if not unicodedata.combining(c))\n" +
            "clean_t = re.sub(r'\\s*[\\(\\[].*?[\\)\\]]', '', title).strip()\n" +
            "clean_t = re.sub(r'\\s+-\\s+(?:remaster|live|acoustic|version|edit|radio).*$', '', clean_t, flags=re.I).strip()\n" +
            "clean_t = re.sub(r'\\s+(?:ft\\.?|feat\\.?)\\s+.*$', '', clean_t, flags=re.I).strip() or title\n" +
            "clean_a = re.split(r'[,·&/]|\\bfeat\\.?\\b|\\bft\\.?\\b', artist, flags=re.I)[0].strip()\n" +
            "def fetch_json(url):\n" +
            "    req = urllib.request.Request(url, headers={'User-Agent': 'MINATO-Shell/1.0'})\n" +
            "    with urllib.request.urlopen(req, timeout=6) as r:\n" +
            "        return json.loads(r.read().decode('utf-8'))\n" +
            "synced, plain = '', ''\n" +
            "for a_q, t_q in [(clean_a, clean_t), (strip_accents(clean_a), strip_accents(clean_t))]:\n" +
            "    if synced or plain: break\n" +
            "    try:\n" +
            "        d = fetch_json('https://lrclib.net/api/get?' + urllib.parse.urlencode({'artist_name': a_q, 'track_name': t_q}))\n" +
            "        synced = d.get('syncedLyrics') or ''\n" +
            "        plain = d.get('plainLyrics') or ''\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "if not synced:\n" +
            "    for q in [f'{clean_a} {clean_t}', f'{strip_accents(clean_a)} {strip_accents(clean_t)}', clean_t]:\n" +
            "        try:\n" +
            "            res = fetch_json('https://lrclib.net/api/search?' + urllib.parse.urlencode({'q': q}))\n" +
            "            if isinstance(res, list) and res:\n" +
            "                for item in res:\n" +
            "                    if item.get('syncedLyrics'): synced = item['syncedLyrics']; break\n" +
            "                if not synced and not plain:\n" +
            "                    for item in res:\n" +
            "                        if item.get('plainLyrics'): plain = item['plainLyrics']; break\n" +
            "                if synced or plain: break\n" +
            "        except Exception:\n" +
            "            pass\n" +
            "if not synced and not plain:\n" +
            "    try:\n" +
            "        d = fetch_json('https://api.lyrics.ovh/v1/' + urllib.parse.quote(clean_a) + '/' + urllib.parse.quote(clean_t))\n" +
            "        plain = d.get('lyrics') or ''\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "if synced:\n" +
            "    entries = []\n" +
            "    for line in synced.splitlines():\n" +
            "        tags = re.findall(r'\\[(\\d+):(\\d+(?:\\.\\d+)?)\\]', line)\n" +
            "        txt = re.sub(r'(?:\\[\\d+:\\d+(?:\\.\\d+)?\\])+', '', line).strip()\n" +
            "        if tags and txt:\n" +
            "            for m_str, s_str in tags:\n" +
            "                entries.append((int(m_str)*60 + float(s_str), txt))\n" +
            "    entries.sort(key=lambda x: x[0])\n" +
            "    for sec, txt in entries:\n" +
            "        print(f'{sec:.2f}|{txt}')\n" +
            "elif plain:\n" +
            "    for line in plain.splitlines():\n" +
            "        t = line.strip()\n" +
            "        if t: print(f'-1|{t}')\n",
            root.trackArtist,
            root.trackTitle
        ]
        lyricsFetcher.running = true
    }

    function fetchCoverForCurrentTrack(artUrl, artist, title) {
        var reqKey = (artist || "") + "||" + (title || "") + "||" + (artUrl || "")
        if (coverFetcher.running) {
            if (coverFetcher.pendingKey === reqKey) return
            coverFetcher.running = false
        }
        coverFetcher.pendingKey = reqKey
        coverFetcher.command = [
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
            "    print(f'{artist}||{title}||file://{dst}'); sys.exit(0)\n" +
            "if art.startswith('file://'):\n" +
            "    p = os.path.realpath(urllib.parse.unquote(art[7:]))\n" +
            "    if os.path.isfile(p) and os.path.getsize(p) > 256:\n" +
            "        tmp_dst = os.path.join(cache_dir, f'.{key}.{os.getpid()}.tmp')\n" +
            "        try:\n" +
            "            shutil.copyfile(p, tmp_dst)\n" +
            "            os.chmod(tmp_dst, 0o600)\n" +
            "            os.replace(tmp_dst, dst)\n" +
            "            prune_cache(dst)\n" +
            "            print(f'{artist}||{title}||file://{dst}'); sys.exit(0)\n" +
            "        except OSError:\n" +
            "            try:\n" +
            "                if os.path.exists(tmp_dst):\n" +
            "                    os.remove(tmp_dst)\n" +
            "            except OSError:\n" +
            "                pass\n" +
            "if art.startswith('http://') or art.startswith('https://'):\n" +
            "    try:\n" +
            "        req = urllib.request.Request(art, headers={'User-Agent': 'Mozilla/5.0'})\n" +
            "        with urllib.request.urlopen(req, timeout=6) as r:\n" +
            "            if save_bytes(r.read(8 * 1024 * 1024)):\n" +
            "                print(f'{artist}||{title}||file://{dst}'); sys.exit(0)\n" +
            "    except Exception:\n" +
            "        pass\n" +
            "clean_t = re.sub(r'\\s*[\\(\\[].*?[\\)\\]]', '', title).strip()\n" +
            "clean_t = re.sub(r'\\s+(?:ft\\.?|feat\\.?)\\s+.*$', '', clean_t, flags=re.I).strip() or title\n" +
            "clean_a = re.split(r'[,·&/]|\\bfeat\\.?\\b|\\bft\\.?\\b', artist, flags=re.I)[0].strip()\n" +
            "if clean_a == 'MINATO MPRIS': clean_a = ''\n" +
            "for q in [f'{clean_a} {clean_t}'.strip(), clean_t]:\n" +
            "    if not q:\n" +
            "        continue\n" +
            "    try:\n" +
            "        req = urllib.request.Request('https://api.deezer.com/search?limit=3&q=' + urllib.parse.quote(q), headers={'User-Agent': 'Mozilla/5.0'})\n" +
            "        with urllib.request.urlopen(req, timeout=6) as r:\n" +
            "            items = json.loads(r.read(512 * 1024).decode('utf-8')).get('data') or []\n" +
            "            for it in items:\n" +
            "                img_url = (it.get('album') or {}).get('cover_big') or (it.get('album') or {}).get('cover_medium')\n" +
            "                if img_url and (img_url.startswith('https://') or img_url.startswith('http://')):\n" +
            "                    with urllib.request.urlopen(urllib.request.Request(img_url, headers={'User-Agent': 'Mozilla/5.0'}), timeout=6) as ir:\n" +
            "                        if save_bytes(ir.read(8 * 1024 * 1024)):\n" +
            "                            print(f'{artist}||{title}||file://{dst}'); sys.exit(0)\n" +
            "    except Exception:\n" +
            "        pass\n",
            artUrl, artist, title
        ]
        coverFetcher.running = true
    }

    Process {
        id: coverFetcher
        property string pendingKey: ""
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim()
                if (raw.length === 0) return
                var parts = raw.split("||")
                if (parts.length < 3) {
                    root.localCoverUrl = raw
                    return
                }
                var cArtist = parts[0]
                var cTitle = parts[1]
                var cPath = parts.slice(2).join("||")
                if (cArtist === root.trackArtist && cTitle === root.trackTitle) {
                    root.localCoverUrl = cPath
                }
                var hist = root.trackHistory.slice()
                var changed = false
                for (var i = 0; i < hist.length; i++) {
                    if (hist[i].title === cTitle && hist[i].artist === cArtist && hist[i].cover !== cPath) {
                        hist[i] = {
                            title: hist[i].title,
                            artist: hist[i].artist,
                            album: hist[i].album,
                            cover: cPath
                        }
                        changed = true
                    }
                }
                if (changed) root.trackHistory = hist
            }
        }
    }

    Process {
        id: musicStateLoader
        command: [
            "python3", "-c",
            "import json, os\n" +
            "p = os.path.join(os.environ.get('XDG_DATA_HOME') or os.path.expanduser('~/.local/share'), 'minato', 'music-state.json')\n" +
            "if os.path.exists(p):\n" +
            "    print(open(p, 'r', encoding='utf-8').read())\n"
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = text.trim()
                if (!raw) return
                try {
                    var obj = JSON.parse(raw)
                    if (Array.isArray(obj.likedKeys)) root.likedKeys = obj.likedKeys
                    if (Array.isArray(obj.trackHistory)) root.trackHistory = obj.trackHistory
                } catch (e) {}
            }
        }
    }

    Process {
        id: audioCapPoller
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "SINKS=$(pactl list short sinks 2>/dev/null | awk '{print $2}' | tr '\\n' ','); " +
            "DEFSINK=$(pactl get-default-sink 2>/dev/null || true); " +
            "EE=$(command -v easyeffects >/dev/null 2>&1 && echo 1 || echo 0); " +
            "EEDIR=\"${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects/output\"; " +
            "PRESETS=$(ls \"$EEDIR\"/minato-*.json 2>/dev/null | wc -l); " +
            "echo \"${SINKS}|${DEFSINK}|${EE}|${PRESETS}\""
        ]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var parts = text.trim().split("|")
                if (parts.length < 4) return
                var sinks = (parts[0] || "").toLowerCase()
                var defSink = (parts[1] || "").toLowerCase()
                var hasEe = (parts[2] === "1")
                var presetCount = parseInt(parts[3], 10) || 0

                root.sinkAvailability = {
                    speakers: sinks.indexOf("analog") >= 0 || sinks.indexOf("alsa") >= 0 || sinks.length > 0,
                    bluetooth: sinks.indexOf("bluez") >= 0,
                    hdmi: sinks.indexOf("hdmi") >= 0
                }
                if (defSink.indexOf("bluez") >= 0) root.audioSink = "bluetooth"
                else if (defSink.indexOf("hdmi") >= 0) root.audioSink = "hdmi"
                else root.audioSink = "speakers"

                root.eqSupported = hasEe && presetCount > 0
                if (!hasEe) root.eqStatusText = "Solo visual (EasyEffects no instalado)"
                else if (presetCount === 0) root.eqStatusText = "Solo visual (sin presets minato-* en EasyEffects)"
                else root.eqStatusText = "EasyEffects listo (" + presetCount + " presets)"
            }
        }
    }

    Process {
        id: mprisPoller
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "P=\"$1\"; " +
            "ACTIVE_P=\"$P\"; " +
            "if [ \"$P\" = \"auto\" ]; then " +
            "  ACTIVE_P=''; " +
            "  for PL in $(playerctl -l 2>/dev/null); do " +
            "    ST=$(playerctl -p \"$PL\" status 2>/dev/null); " +
            "    if [ \"$ST\" = \"Playing\" ]; then ACTIVE_P=\"$PL\"; break; fi; " +
            "    [ -z \"$ACTIVE_P\" ] && ACTIVE_P=\"$PL\"; " +
            "  done; " +
            "fi; " +
            "if [ -n \"$ACTIVE_P\" ]; then " +
            "  STAT=$(playerctl -p \"$ACTIVE_P\" status 2>/dev/null || echo Stopped); " +
            "  TITLE=$(playerctl -p \"$ACTIVE_P\" metadata title 2>/dev/null | tr '|\\n' '  '); " +
            "  ART=$(playerctl -p \"$ACTIVE_P\" metadata artist 2>/dev/null | tr '|\\n' '  '); " +
            "  ALB=$(playerctl -p \"$ACTIVE_P\" metadata album 2>/dev/null | tr '|\\n' '  '); " +
            "  POS=$(playerctl -p \"$ACTIVE_P\" position 2>/dev/null | awk '{printf \"%d\", $1}'); " +
            "  LEN=$(playerctl -p \"$ACTIVE_P\" metadata mpris:length 2>/dev/null | awk '{printf \"%d\", $1/1000000}'); " +
            "  PVOL=$(playerctl -p \"$ACTIVE_P\" volume 2>/dev/null | awk '{printf \"%d\", $1*100}'); " +
            "  COVER=$(playerctl -p \"$ACTIVE_P\" metadata mpris:artUrl 2>/dev/null | tr '|\\n' '  '); " +
            "  SHUF=$(playerctl -p \"$ACTIVE_P\" shuffle 2>/dev/null || echo Off); " +
            "  LOOP=$(playerctl -p \"$ACTIVE_P\" loop 2>/dev/null || echo None); " +
            "else " +
            "  STAT='Stopped'; TITLE=''; ART=''; ALB=''; POS='0'; LEN='0'; PVOL='N/D'; COVER=''; SHUF='Off'; LOOP='None'; " +
            "fi; " +
            "VOL=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\\.[0-9]+)?$/){printf \"%d\", $i*100; exit}}'); " +
            "echo \"$STAT|$TITLE|$ART|$ALB|${POS:-0}|${LEN:-0}|${VOL:-N/D}|${PVOL:-N/D}|$COVER|$SHUF|$LOOP|$ACTIVE_P\"",
            "_", root.activePlayer
        ]
        running: false
        stdout: SplitParser {
            onRead: (line) => {
                var parts = line.trim().split("|")
                if (parts.length < 8) return
                var fresh = (Date.now() - root.lastInputMs) > 1600
                if (fresh) {
                    root.isPlaying = (parts[0] === "Playing")
                    var posV = parseInt(parts[4], 10)
                    root.positionSec = isNaN(posV) ? 0 : Math.max(0, posV)
                    var sysV = root.parseOptInt(parts[6])
                    root.systemVolume = sysV >= 0 ? Math.max(0, Math.min(100, sysV)) : -1
                    var appV = root.parseOptInt(parts[7])
                    root.appVolume = appV >= 0 ? Math.max(0, Math.min(100, appV)) : -1
                    if (parts.length >= 10) root.shuffleOn = (parts[9] === "On")
                    if (parts.length >= 11 && parts[10]) root.loopMode = parts[10]
                }
                var newTitle = (parts[1] && parts[1].trim().length > 0) ? parts[1].trim() : "Sin reproducción"
                var newArtist = (parts[2] && parts[2].trim().length > 0) ? parts[2].trim() : "MINATO MPRIS"
                root.trackTitle = newTitle
                root.trackArtist = newArtist
                root.trackAlbum = (parts[3] || "").trim()
                var durV = parseInt(parts[5], 10)
                root.durationSec = isNaN(durV) ? 0 : Math.max(0, durV)
                if (parts.length >= 9) root.coverUrl = (parts[8] || "").trim()
                if (parts.length >= 12) root.detectedPlayer = (parts[11] || "").trim()

                var coverKey = newArtist + "||" + newTitle + "||" + root.coverUrl
                var isSameTrack = (root.lastFetchedTrackKey === (newArtist + "||" + newTitle))
                if (newTitle === "Sin reproducción" || root.isSpotifyAd(newTitle, newArtist)) {
                    if (newTitle === "Sin reproducción") {
                        root.localCoverUrl = ""
                        root.lastCoverKey = ""
                    }
                } else {
                    if (!isSameTrack) root.localCoverUrl = ""
                    if (coverKey !== root.lastCoverKey) {
                        root.lastCoverKey = coverKey
                        root.fetchCoverForCurrentTrack(root.coverUrl, newArtist, newTitle)
                    }
                }

                var key = newArtist + "||" + newTitle
                if (newTitle !== "Sin reproducción" && !root.isSpotifyAd(newTitle, newArtist) && key !== root.lastFetchedTrackKey) {
                    root.lastFetchedTrackKey = key
                    var hist = root.trackHistory.slice()
                    var exists = false
                    for (var h = 0; h < hist.length; h++) {
                        if (hist[h].title === newTitle && hist[h].artist === newArtist) { exists = true; break }
                    }
                    if (!exists) {
                        hist.unshift({ title: newTitle, artist: newArtist, album: root.trackAlbum, cover: root.coverUrl || "" })
                        if (hist.length > 8) hist.pop()
                        root.trackHistory = hist
                        root.saveMusicState()
                    }
                    root.fetchLyricsForCurrentTrack()
                }
            }
        }
    }

    Process {
        id: lyricsFetcher
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                root.lyricsLoading = false
                var raw = text.trim()
                if (!raw) {
                    root.parsedLyrics = []
                    return
                }
                var out = []
                var lines = raw.split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var idx = lines[i].indexOf("|")
                    if (idx < 0) continue
                    var t = parseFloat(lines[i].slice(0, idx))
                    var txt = lines[i].slice(idx + 1).trim()
                    if (txt.length > 0) out.push({ timeSec: isNaN(t) ? -1 : t, text: txt })
                }
                root.parsedLyrics = out
            }
        }
        onExited: root.lyricsLoading = false
    }

    Timer {
        interval: 1200
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!mprisPoller.running) mprisPoller.running = true
        }
    }

    // Sondeo inmediato al cambiar de reproductor en la pestaña (antes:
    // mprisPoller.running = true en el clic de la fuente).
    function pollNow() {
        mprisPoller.running = true
    }

    Timer {
        interval: 1000
        running: root.sleepRemainingSec > 0
        repeat: true
        onTriggered: {
            if (root.sleepRemainingSec > 1) {
                root.sleepRemainingSec -= 1
            } else {
                root.sleepRemainingSec = 0
                root.runMpris("pause")
                Quickshell.execDetached(["notify-send", "MINATO Música", "Temporizador finalizado: reproducción pausada."])
            }
        }
    }

    function runMpris(action) {
        root.inputMarked()
        if (action === "play-pause") root.isPlaying = !root.isPlaying
        Quickshell.execDetached(root.playerctlArgs([action]))
    }

    function toggleShuffle() {
        root.inputMarked()
        root.shuffleOn = !root.shuffleOn
        Quickshell.execDetached(root.playerctlArgs(["shuffle", root.shuffleOn ? "On" : "Off"]))
    }

    function setLoop(mode) {
        root.inputMarked()
        root.loopMode = (root.loopMode === mode) ? "None" : mode
        Quickshell.execDetached(root.playerctlArgs(["loop", root.loopMode]))
    }

    function cycleLoop() {
        var next = root.loopMode === "None" ? "Playlist" : (root.loopMode === "Playlist" ? "Track" : "None")
        root.inputMarked()
        root.loopMode = next
        Quickshell.execDetached(root.playerctlArgs(["loop", next]))
    }

    function seekTo(sec) {
        if (root.durationSec <= 0) return
        root.inputMarked()
        var s = Math.max(0, Math.min(root.durationSec, Math.floor(sec)))
        root.positionSec = s
        Quickshell.execDetached(root.playerctlArgs(["position", String(s)]))
    }

    function setSystemVol(pct) {
        root.inputMarked()
        root.systemVolume = Math.max(0, Math.min(100, Math.round(pct)))
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (root.systemVolume / 100).toFixed(2)])
    }

    function setPlayerVol(pct) {
        root.inputMarked()
        root.appVolume = Math.max(0, Math.min(100, Math.round(pct)))
        Quickshell.execDetached(root.playerctlArgs(["volume", (root.appVolume / 100).toFixed(2)]))
    }

    Process {
        id: sinkSwitcher
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var res = text.trim()
                if (res.indexOf("OK:") === 0) {
                    var parts = res.split(":")
                    root.audioSink = parts[1]
                    root.sinkStatusMsg = ""
                } else if (res === "MISSING:bluetooth") {
                    root.sinkStatusMsg = "Sin Bluetooth conectado"
                } else if (res === "MISSING:hdmi") {
                    root.sinkStatusMsg = "Sin salida HDMI"
                } else if (res === "MISSING:speakers") {
                    root.sinkStatusMsg = "Sin salida analógica"
                } else {
                    root.sinkStatusMsg = "Audio no disponible"
                }
                audioCapPoller.running = true
            }
        }
    }

    function switchSink(target) {
        var pattern = target === "bluetooth" ? "bluez" : (target === "hdmi" ? "hdmi" : "analog")
        sinkSwitcher.command = [
            "sh", "-c",
            "export LC_ALL=C; " +
            "command -v pactl >/dev/null 2>&1 || { echo 'NO_PACTL'; exit 0; }; " +
            "SINK=$(pactl list short sinks 2>/dev/null | grep -i \"$1\" | head -n1 | awk '{print $2}'); " +
            "[ -z \"$SINK\" ] && [ \"$2\" = \"speakers\" ] && SINK=$(pactl list short sinks 2>/dev/null | grep -viE 'bluez|hdmi' | head -n1 | awk '{print $2}'); " +
            "if [ -n \"$SINK\" ]; then pactl set-default-sink \"$SINK\" >/dev/null 2>&1 && echo \"OK:$2\"; else echo \"MISSING:$2\"; fi",
            "_", pattern, target
        ]
        sinkSwitcher.running = true
    }

    function openActiveApp() {
        Quickshell.execDetached([
            "sh", "-c",
            "case \"$1\" in " +
            "  firefox) nohup firefox >/dev/null 2>&1 & ;; " +
            "  spotify|auto) if command -v spotify >/dev/null 2>&1; then nohup spotify >/dev/null 2>&1 & " +
            "    elif command -v flatpak >/dev/null 2>&1 && flatpak info com.spotify.Client >/dev/null 2>&1; then nohup flatpak run com.spotify.Client >/dev/null 2>&1 & " +
            "    else xdg-open https://open.spotify.com >/dev/null 2>&1 & fi ;; " +
            "  *) nohup elisa >/dev/null 2>&1 & ;; " +
            "esac",
            "_", String(root.activePlayer || "auto")
        ])
    }

    Process {
        id: eqApplier
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var out = text.trim()
                if (out === "APPLIED") root.eqStatusText = "Preset aplicado en EasyEffects"
                else if (out === "NO_PRESET") root.eqStatusText = "Solo visual (preset minato-* no existe en EasyEffects)"
                else root.eqStatusText = "Solo visual (EasyEffects no disponible)"
            }
        }
    }

    function applyEqPreset(presetName) {
        root.eqPreset = presetName
        root.eqBands = root.presetBands(presetName)
        eqApplier.command = [
            "sh", "-c",
            "command -v easyeffects >/dev/null 2>&1 || { echo 'NO_EE'; exit 0; }; " +
            "PFILE=\"${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects/output/minato-$1.json\"; " +
            "if [ -f \"$PFILE\" ]; then easyeffects -l \"minato-$1\" >/dev/null 2>&1 && echo 'APPLIED' || echo 'NO_EE'; else echo 'NO_PRESET'; fi",
            "_", presetName
        ]
        eqApplier.running = true
    }

    function setEqBand(idx, gain) {
        var copy = root.eqBands.slice()
        copy[idx] = Math.max(-6, Math.min(6, Math.round(gain)))
        root.eqPreset = "custom"
        root.eqBands = copy
        if (!root.eqSupported) root.eqStatusText = "Solo visual (ajuste manual sin EasyEffects)"
    }
}
