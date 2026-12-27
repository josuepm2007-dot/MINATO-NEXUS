import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "../../resources/themes"
import "../components"

Item {
    id: root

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
    property string visualizerMode: "bars"
    property string rightPane: "list"
    property bool lyricsOnCover: false
    property bool lyricsLoading: false
    property var parsedLyrics: [] // [{ timeSec: real, text: string }]
    property var trackHistory: [] // [{ title, artist, album, cover, player }]
    property var likedKeys: []
    property int sleepRemainingSec: 0
    readonly property bool isFavorite: root.isKeyLiked(root.trackArtist + "||" + root.trackTitle)
    property bool shuffleOn: false
    property string loopMode: "None"
    property real animPhase: 0
    property double lastInputMs: 0

    readonly property var eqLabels: ["60Hz", "230Hz", "910Hz", "3.6k", "14k"]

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

    readonly property int activeLyricIdx: {
        if (!root.parsedLyrics || root.parsedLyrics.length === 0) return -1
        var best = 0
        var hasTimed = false
        for (var i = 0; i < root.parsedLyrics.length; i++) {
            var t = root.parsedLyrics[i].timeSec
            if (t >= 0) {
                hasTimed = true
                if (root.positionSec >= t) best = i
            }
        }
        if (!hasTimed) {
            var frac = root.durationSec > 0 ? Math.min(0.99, root.positionSec / root.durationSec) : 0
            return Math.min(root.parsedLyrics.length - 1, Math.floor(frac * root.parsedLyrics.length))
        }
        return best
    }

    function markInput() {
        root.lastInputMs = Date.now()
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

    function playerDotColor(id) {
        if (id === "spotify") return Theme.accent
        if (id === "firefox") return "#BF6BFF"
        if (id === "elisa") return Theme.accent
        return Theme.accent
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
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!mprisPoller.running) mprisPoller.running = true
        }
    }

    Timer {
        interval: 75
        running: root.visible && root.isPlaying
        repeat: true
        onTriggered: {
            root.animPhase = (root.animPhase + 0.24) % 62.8
            vizCanvas.requestPaint()
        }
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

    function fmtTime(sec) {
        var s = Math.max(0, Math.floor(sec))
        var m = Math.floor(s / 60)
        var r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }

    function runMpris(action) {
        root.markInput()
        if (action === "play-pause") root.isPlaying = !root.isPlaying
        Quickshell.execDetached(root.playerctlArgs([action]))
    }

    function toggleShuffle() {
        root.markInput()
        root.shuffleOn = !root.shuffleOn
        Quickshell.execDetached(root.playerctlArgs(["shuffle", root.shuffleOn ? "On" : "Off"]))
    }

    function setLoop(mode) {
        root.markInput()
        root.loopMode = (root.loopMode === mode) ? "None" : mode
        Quickshell.execDetached(root.playerctlArgs(["loop", root.loopMode]))
    }

    function cycleLoop() {
        var next = root.loopMode === "None" ? "Playlist" : (root.loopMode === "Playlist" ? "Track" : "None")
        root.markInput()
        root.loopMode = next
        Quickshell.execDetached(root.playerctlArgs(["loop", next]))
    }

    function seekTo(sec) {
        if (root.durationSec <= 0) return
        root.markInput()
        var s = Math.max(0, Math.min(root.durationSec, Math.floor(sec)))
        root.positionSec = s
        Quickshell.execDetached(root.playerctlArgs(["position", String(s)]))
    }

    function setSystemVol(pct) {
        root.markInput()
        root.systemVolume = Math.max(0, Math.min(100, Math.round(pct)))
        Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", (root.systemVolume / 100).toFixed(2)])
    }

    function setPlayerVol(pct) {
        root.markInput()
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

    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: "transparent"
        border.width: 0

        // Fondo sutil integrado detrás del vidrio obsidiana
        Image {
            anchors.fill: parent
            source: Theme.bgMusic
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

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 10

            // 1. Compact Top Control Strip (fixed 38px Tahoe capsule)
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: 38
                Layout.preferredHeight: 38
                Layout.maximumHeight: 38
                radius: 13
                color: "#8C0F1424"
                border.width: 1
                border.color: "#402E9BFF"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    spacing: 5

                    Text {
                        text: "FUENTE"
                        color: "#8B96AC"
                        font.pixelSize: 10
                        font.bold: true
                        font.letterSpacing: 1
                    }

                    Repeater {
                        model: root.availablePlayers
                        delegate: Rectangle {
                            required property string modelData
                            Layout.preferredWidth: 70
                            Layout.preferredHeight: 25
                            implicitWidth: 70
                            implicitHeight: 25
                            radius: 8
                            color: root.activePlayer === modelData ? "#30BF6BFF" : "#440F1424"
                            border.width: 1
                            border.color: root.activePlayer === modelData ? "#77BF6BFF" : "#302E9BFF"

                            Row {
                                anchors.centerIn: parent
                                spacing: 5
                                Rectangle {
                                    width: 7; height: 7; radius: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: root.playerDotColor(modelData)
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData === "auto" ? "Auto" : (modelData.charAt(0).toUpperCase() + modelData.slice(1))
                                    color: root.activePlayer === modelData ? "#F4F7FB" : "#C3CCDC"
                                    font.pixelSize: 11
                                    font.bold: root.activePlayer === modelData
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activePlayer = modelData
                                    mprisPoller.running = true
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Visualizer Switcher
                    Rectangle {
                        Layout.preferredWidth: 114
                        Layout.preferredHeight: 25
                        implicitWidth: 114
                        implicitHeight: 25
                        radius: 8
                        color: "#88090B14"
                        border.width: 1
                        border.color: "#382E9BFF"
                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 2
                            spacing: 2
                            Repeater {
                                model: [
                                    { id: "bars", label: "Barras" },
                                    { id: "wave", label: "Onda" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: 6
                                    color: root.visualizerMode === modelData.id ? "#30BF6BFF" : "transparent"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: root.visualizerMode === modelData.id ? "#F4F7FB" : "#8B96AC"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.visualizerMode = modelData.id
                                            vizCanvas.requestPaint()
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Rectangle { width: 1; height: 16; color: "#22FFFFFF" }

                    // Sleep Timer
                    Row {
                        spacing: 3
                        Repeater {
                            model: root.sleepRemainingSec > 0 ? [0] : [15, 30, 60]
                            delegate: Rectangle {
                                required property int modelData
                                width: root.sleepRemainingSec > 0 ? 60 : 34
                                height: 25
                                radius: 8
                                color: root.sleepRemainingSec > 0 ? "#28BF6BFF" : "#550F1424"
                                border.width: 1
                                border.color: root.sleepRemainingSec > 0 ? "#66BF6BFF" : "#382E9BFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: root.sleepRemainingSec > 0 ? root.fmtTime(root.sleepRemainingSec) + " ×" : modelData + "m"
                                    color: root.sleepRemainingSec > 0 ? "#BF6BFF" : "#C3CCDC"
                                    font.pixelSize: 10
                                    font.bold: root.sleepRemainingSec > 0
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.sleepRemainingSec = (modelData === 0 ? 0 : modelData * 60)
                                }
                            }
                        }
                    }
                }
            }

            // 2. Main Middle Area (3-column layout compacted cleanly)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 220
                Layout.preferredHeight: 264
                spacing: 12

                // Column A (Left): Cover Art Card with Live Karaoke
                Rectangle {
                    Layout.preferredWidth: 186
                    Layout.minimumWidth: 186
                    Layout.maximumWidth: 186
                    Layout.fillHeight: true
                    radius: 20
                    border.width: 1
                    border.color: "#28FFFFFF"
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#00E5FF" }
                        GradientStop { position: 0.55; color: "#BF6BFF" }
                        GradientStop { position: 1.0; color: "#00E5FF" }
                    }

                    // Rounded inner cover art (cache=false + local file fallback for 100% reliability)
                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: 19
                        color: "transparent"
                        visible: coverArtImg.status === Image.Ready && !root.lyricsOnCover
                        Image {
                            id: coverArtImg
                            anchors.fill: parent
                            source: root.localCoverUrl.length > 0 ? root.localCoverUrl : root.coverUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                        }
                    }

                    // Soft dark vignette for floating buttons legibility
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: 19
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(0.035, 0.043, 0.078, 0.40) }
                            GradientStop { position: 0.5; color: Qt.rgba(0.035, 0.043, 0.078, 0.14) }
                            GradientStop { position: 1.0; color: Qt.rgba(0.035, 0.043, 0.078, 0.58) }
                        }
                    }

                    // Disc emblem when cover is missing or still loading
                    Column {
                        anchors.centerIn: parent
                        visible: coverArtImg.status !== Image.Ready && !root.lyricsOnCover
                        spacing: 8
                        Canvas {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 54; height: 54
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                ctx.strokeStyle = "#FFFFFF"
                                ctx.lineWidth = 3
                                ctx.beginPath(); ctx.arc(27, 27, 21, 0, Math.PI * 2); ctx.stroke()
                                ctx.lineWidth = 2
                                ctx.beginPath(); ctx.arc(27, 27, 11, -Math.PI * 0.8, -Math.PI * 0.2); ctx.stroke()
                                ctx.beginPath(); ctx.arc(27, 27, 11, Math.PI * 0.2, Math.PI * 0.8); ctx.stroke()
                                ctx.fillStyle = "#FFFFFF"
                                ctx.beginPath(); ctx.arc(27, 27, 5, 0, Math.PI * 2); ctx.fill()
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 162
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignHCenter
                            text: (root.trackAlbum.length > 0 ? root.trackAlbum : "MPRIS AUDIO").toUpperCase()
                            color: "#FFFFFF"
                            font.pixelSize: 10
                            font.letterSpacing: 1
                            font.bold: true
                        }
                    }

                    // Synced 3-Line Karaoke Overlay (Prev · Active Glow · Next)
                    Rectangle {
                        anchors.fill: parent
                        visible: root.lyricsOnCover
                        color: Qt.rgba(0.035, 0.043, 0.078, 0.84)
                    }

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 12
                        visible: root.lyricsOnCover
                        spacing: 8

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignHCenter
                            visible: root.parsedLyrics.length > 0 && root.activeLyricIdx > 0
                            text: (root.parsedLyrics.length > 0 && root.activeLyricIdx > 0) ? root.parsedLyrics[root.activeLyricIdx - 1].text : ""
                            color: Qt.rgba(1, 1, 1, 0.48)
                            font.pixelSize: 10
                        }

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignHCenter
                            text: root.lyricsLoading
                                ? "Buscando letra…"
                                : (root.parsedLyrics.length > 0 && root.activeLyricIdx >= 0
                                    ? root.parsedLyrics[root.activeLyricIdx].text
                                    : "Letra no disponible para esta pista")
                            color: "#FFFFFF"
                            font.pixelSize: 13
                            font.bold: true
                        }

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignHCenter
                            visible: root.parsedLyrics.length > 0 && root.activeLyricIdx >= 0 && root.activeLyricIdx + 1 < root.parsedLyrics.length
                            text: (root.parsedLyrics.length > 0 && root.activeLyricIdx + 1 < root.parsedLyrics.length) ? root.parsedLyrics[root.activeLyricIdx + 1].text : ""
                            color: Qt.rgba(0.75, 0.42, 1.00, 0.78)
                            font.pixelSize: 10
                        }
                    }

                    // Floating top-left Karaoke + top-right Heart pills inside cover
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: 9
                        width: 68; height: 24; radius: 7
                        color: root.lyricsOnCover ? Qt.rgba(0.75, 0.42, 1.00, 0.28) : Qt.rgba(0, 0, 0, 0.45)
                        border.width: 1
                        border.color: root.lyricsOnCover ? Theme.accent : Qt.rgba(1, 1, 1, 0.25)
                        Text { anchors.centerIn: parent; text: "Karaoke"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.lyricsOnCover = !root.lyricsOnCover
                                if (root.lyricsOnCover && root.parsedLyrics.length === 0 && !root.lyricsLoading) {
                                    root.fetchLyricsForCurrentTrack()
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 9
                        width: 26; height: 24; radius: 7
                        color: root.isFavorite ? Qt.rgba(0.75, 0.42, 1.00, 0.30) : Qt.rgba(0, 0, 0, 0.45)
                        border.width: 1
                        border.color: root.isFavorite ? "#BF6BFF" : Qt.rgba(1, 1, 1, 0.25)
                        Text { anchors.centerIn: parent; text: root.isFavorite ? "♥" : "♡"; color: root.isFavorite ? "#BF6BFF" : "#FFFFFF"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleLikeKey(root.trackArtist + "||" + root.trackTitle) }
                    }
                }

                // Column B (Center): Balanced Open Track Info + Visualizer + Scrubber + Transport
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    Item { Layout.fillHeight: true; Layout.maximumHeight: 8 }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                width: 14; height: 14; radius: 7
                                color: root.playerDotColor(root.detectedPlayer.indexOf("spotify") >= 0 ? "spotify" : (root.detectedPlayer.indexOf("firefox") >= 0 ? "firefox" : (root.detectedPlayer.indexOf("elisa") >= 0 ? "elisa" : root.activePlayer)))
                                Text { anchors.centerIn: parent; text: "♪"; color: "#090B14"; font.pixelSize: 9; font.bold: true }
                            }
                            Text {
                                text: {
                                    var src = root.activePlayer === "auto"
                                        ? (root.detectedPlayer.length > 0 ? root.detectedPlayer.split(".")[0] : "Auto")
                                        : root.activePlayer
                                    return (src.charAt(0).toUpperCase() + src.slice(1)) + " · " + (root.isPlaying ? "Reproduciendo" : "En pausa")
                                }
                                color: Theme.accent
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                visible: root.eqPreset !== "flat"
                                width: 72; height: 18; radius: 5
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                border.width: 1; border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                                Text { anchors.centerIn: parent; text: "EQ " + root.eqPreset; color: "#C3CCDC"; font.pixelSize: 9; font.bold: true }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: root.trackTitle
                            color: "#FFFFFF"
                            font.pixelSize: 20
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (root.trackAlbum && root.trackAlbum !== root.trackTitle) ? (root.trackArtist + " · " + root.trackAlbum) : root.trackArtist
                            color: "#C3CCDC"
                            font.pixelSize: 12
                        }
                    }

                    // Sleek 36-Bar Visualizer Canvas (Tahoe obsidian surface)
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 56
                        implicitHeight: 56
                        radius: 14
                        color: "#BA090B14"
                        border.width: 1
                        border.color: "#402E9BFF"

                        Canvas {
                            id: vizCanvas
                            anchors.fill: parent
                            anchors.margins: 7
                            Component.onCompleted: requestPaint()
                            onPaint: {
                                var ctx = getContext("2d")
                                ctx.clearRect(0, 0, width, height)
                                if (root.visualizerMode === "bars") {
                                    var bars = 36
                                    var gap = 3
                                    var bw = Math.max(2, (width - gap * (bars - 1)) / bars)
                                    for (var i = 0; i < bars; i++) {
                                        var amp = root.isPlaying
                                            ? (0.18 + 0.74 * Math.abs(Math.sin(root.animPhase + i * 0.42) * Math.cos(root.animPhase * 0.65 + i * 0.21)))
                                            : 0.08
                                        var bh = Math.max(3, amp * (height - 5))
                                        var gx = i * (bw + gap)
                                        var gy = height - bh
                                        var grad = ctx.createLinearGradient(0, height, 0, 0)
                                        grad.addColorStop(0, "#BF6BFF")
                                        grad.addColorStop(0.55, "#2E9BFF")
                                        grad.addColorStop(1, "#00E5FF")
                                         ctx.fillStyle = grad
                                         var r = Math.min(2, bw / 2, bh / 2)
                                         ctx.beginPath()
                                         ctx.moveTo(gx, gy + bh)
                                         ctx.lineTo(gx, gy + r)
                                         ctx.quadraticCurveTo(gx, gy, gx + r, gy)
                                         ctx.lineTo(gx + bw - r, gy)
                                         ctx.quadraticCurveTo(gx + bw, gy, gx + bw, gy + r)
                                         ctx.lineTo(gx + bw, gy + bh)
                                         ctx.closePath()
                                         ctx.fill()
                                         ctx.fillStyle = root.isPlaying ? "#00E5FF" : "rgba(0,229,255,0.35)"
                                         ctx.fillRect(gx, Math.max(0, gy - 3), bw, 2)
                                     }
                                 } else {
                                    var midY = height / 2
                                    ctx.strokeStyle = "rgba(255,255,255,0.12)"
                                    ctx.lineWidth = 1
                                    ctx.beginPath()
                                    ctx.moveTo(0, midY); ctx.lineTo(width, midY)
                                    ctx.stroke()

                                    ctx.beginPath()
                                    var steps = 38
                                    for (var j = 0; j <= steps; j++) {
                                        var px = (j / steps) * width
                                        var py = midY - (root.isPlaying ? Math.sin(root.animPhase + j * 0.35) * (height * 0.30) : Math.sin(j * 0.35) * 3)
                                        if (j === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
                                    }
                                    ctx.strokeStyle = "rgba(184,77,255,0.55)"
                                    ctx.lineWidth = 2
                                    ctx.stroke()

                                    ctx.beginPath()
                                    for (var k = 0; k <= steps; k++) {
                                        var kx = (k / steps) * width
                                        var ky = midY + (root.isPlaying ? Math.sin(root.animPhase + k * 0.38) * (height * 0.40) : Math.sin(k * 0.38) * 4)
                                        if (k === 0) ctx.moveTo(kx, ky); else ctx.lineTo(kx, ky)
                                    }
                                    ctx.strokeStyle = "#BF6BFF"
                                    ctx.lineWidth = 2.4
                                    ctx.stroke()
                                }
                            }
                        }
                    }

                    // Seek Bar
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 16
                            implicitHeight: 16
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width; height: 5; radius: 3
                                color: "#161C30"
                                Rectangle {
                                    width: Math.max(5, parent.width * Math.min(1, root.positionSec / Math.max(1, root.durationSec)))
                                    height: parent.height; radius: 3
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: Theme.accent }
                                        GradientStop { position: 1.0; color: Theme.accentElectric }
                                    }
                                }
                            }
                            Rectangle {
                                width: 12; height: 12; radius: 6
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(0, Math.min(parent.width - 12, parent.width * Math.min(1, root.positionSec / Math.max(1, root.durationSec)) - 6))
                                color: "#FFFFFF"
                                border.width: 2; border.color: Theme.accent
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: (m) => root.seekTo((m.x / width) * root.durationSec)
                                onPositionChanged: (m) => { if (pressed) root.seekTo((m.x / width) * root.durationSec) }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: root.fmtTime(root.positionSec); color: "#C3CCDC"; font.pixelSize: 10 }
                            Item { Layout.fillWidth: true }
                            Text { text: root.durationSec > 0 ? root.fmtTime(root.durationSec) : "--:--"; color: "#C3CCDC"; font.pixelSize: 10 }
                        }
                    }

                    Item { Layout.fillHeight: true; Layout.maximumHeight: 12 }

                    // 5 Vector Transport Controls
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 14

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: "transparent"
                            Canvas {
                                anchors.centerIn: parent
                                width: 15; height: 15
                                property bool active: root.shuffleOn
                                onActiveChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.strokeStyle = active ? "#BF6BFF" : "#C3CCDC"
                                    ctx.lineWidth = 1.6
                                    ctx.lineCap = "round"
                                    ctx.lineJoin = "round"
                                    ctx.beginPath()
                                    ctx.moveTo(1.5, 4); ctx.lineTo(5.5, 4); ctx.lineTo(9.5, 11); ctx.lineTo(13.5, 11)
                                    ctx.moveTo(1.5, 11); ctx.lineTo(5.5, 11); ctx.lineTo(9.5, 4); ctx.lineTo(13.5, 4)
                                    ctx.moveTo(11.5, 2); ctx.lineTo(13.5, 4); ctx.lineTo(11.5, 6)
                                    ctx.moveTo(11.5, 9); ctx.lineTo(13.5, 11); ctx.lineTo(11.5, 13)
                                    ctx.stroke()
                                }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleShuffle() }
                        }

                        Rectangle {
                            width: 36; height: 36; radius: 18
                            color: "#A80F1424"
                            border.width: 1; border.color: "#26FFFFFF"
                            Canvas {
                                anchors.centerIn: parent
                                width: 14; height: 14
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#FFFFFF"
                                    ctx.fillRect(1, 2, 2.5, 10)
                                    ctx.beginPath()
                                    ctx.moveTo(13, 2); ctx.lineTo(5, 7); ctx.lineTo(13, 12); ctx.closePath()
                                    ctx.fill()
                                }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runMpris("previous") }
                        }

                        Rectangle {
                            width: 48; height: 48; radius: 24
                            color: "#38BF6BFF"
                            border.width: 1.5; border.color: "#AABF6BFF"
                            Canvas {
                                id: playPauseCanvas
                                anchors.centerIn: parent
                                width: 18; height: 18
                                property bool playing: root.isPlaying
                                onPlayingChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#FFFFFF"
                                    if (playing) {
                                        ctx.fillRect(3, 2, 4, 14)
                                        ctx.fillRect(11, 2, 4, 14)
                                    } else {
                                        ctx.beginPath()
                                        ctx.moveTo(4, 2); ctx.lineTo(16, 9); ctx.lineTo(4, 16); ctx.closePath()
                                        ctx.fill()
                                    }
                                }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runMpris("play-pause") }
                        }

                        Rectangle {
                            width: 36; height: 36; radius: 18
                            color: "#A80F1424"
                            border.width: 1; border.color: "#26FFFFFF"
                            Canvas {
                                anchors.centerIn: parent
                                width: 14; height: 14
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.fillStyle = "#FFFFFF"
                                    ctx.beginPath()
                                    ctx.moveTo(1, 2); ctx.lineTo(9, 7); ctx.lineTo(1, 12); ctx.closePath()
                                    ctx.fill()
                                    ctx.fillRect(10.5, 2, 2.5, 10)
                                }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.runMpris("next") }
                        }

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: "transparent"
                            Canvas {
                                anchors.centerIn: parent
                                width: 15; height: 15
                                property string mode: root.loopMode
                                onModeChanged: requestPaint()
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.strokeStyle = mode !== "None" ? "#BF6BFF" : "#C3CCDC"
                                    ctx.lineWidth = 1.6
                                    ctx.lineCap = "round"
                                    ctx.lineJoin = "round"
                                    ctx.beginPath()
                                    ctx.moveTo(11, 2); ctx.lineTo(13, 4); ctx.lineTo(11, 6)
                                    ctx.moveTo(2, 6); ctx.lineTo(2, 4); ctx.lineTo(13, 4)
                                    ctx.moveTo(4, 13); ctx.lineTo(2, 11); ctx.lineTo(4, 9)
                                    ctx.moveTo(13, 9); ctx.lineTo(13, 11); ctx.lineTo(2, 11)
                                    ctx.stroke()
                                }
                            }
                            Text {
                                visible: root.loopMode === "Track"
                                anchors.centerIn: parent
                                text: "1"
                                color: Theme.accent
                                font.pixelSize: 8
                                font.bold: true
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.cycleLoop() }
                        }
                    }
                }

                // Column C (Right): 3-Tab Lista | Letras | EQ Panel
                GlassPanel {
                    Layout.preferredWidth: 254
                    Layout.minimumWidth: 254
                    Layout.maximumWidth: 254
                    Layout.fillHeight: true
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        // 3-Tab Switcher: Lista | Letras | EQ
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            implicitHeight: 30
                            radius: 9
                            color: "#88090B14"
                            border.width: 1
                            border.color: "#302E9BFF"
                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: 2
                                spacing: 2
                                Repeater {
                                    model: [
                                        { id: "list", label: "Lista" },
                                        { id: "lyrics", label: "Letras" },
                                        { id: "eq", label: "EQ" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 6
                                        color: root.rightPane === modelData.id ? "#161C30" : "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: root.rightPane === modelData.id ? Theme.accent : "#C3CCDC"
                                            font.pixelSize: 10
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.rightPane = modelData.id
                                        }
                                    }
                                }
                            }
                        }

                        // Lista (Recent MPRIS session tracks with clickable Heart ♥)
                        ListView {
                            visible: root.rightPane === "list"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 5
                            model: root.trackHistory.length > 0 ? root.trackHistory : [{ title: root.trackTitle, artist: root.trackArtist, album: "", cover: root.localCoverUrl.length > 0 ? root.localCoverUrl : root.coverUrl }]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property string itemKey: modelData.artist + "||" + modelData.title
                                readonly property bool isCur: modelData.title === root.trackTitle && modelData.artist === root.trackArtist
                                readonly property string thumbSource: (isCur && root.localCoverUrl.length > 0) ? root.localCoverUrl : (modelData.cover ? modelData.cover : (isCur ? root.coverUrl : ""))
                                readonly property bool liked: root.likedKeys.indexOf(itemKey) >= 0
                                width: ListView.view ? ListView.view.width : 0
                                height: 42
                                radius: 9
                                color: isCur ? "#8C0F1424" : "transparent"
                                border.width: isCur ? 1 : 0
                                border.color: Theme.accent
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 7
                                    spacing: 8
                                    Rectangle {
                                        width: 28; height: 28; radius: 14
                                        border.width: 1; border.color: isCur ? Theme.accent : "#BF6BFF"
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: Theme.accentElectric }
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: rowThumbImg.status !== Image.Ready
                                            text: "♪"
                                            color: "#FFFFFF"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        ClippingRectangle {
                                            anchors.fill: parent
                                            anchors.margins: 1
                                            radius: 13
                                            color: "transparent"
                                            visible: rowThumbImg.status === Image.Ready
                                            Image {
                                                id: rowThumbImg
                                                anchors.fill: parent
                                                source: thumbSource
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: false
                                            }
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.title; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.artist; color: "#C3CCDC"; font.pixelSize: 10 }
                                    }
                                    Rectangle {
                                        width: 24; height: 24; radius: 12
                                        color: "transparent"
                                        Text {
                                            anchors.centerIn: parent
                                            text: liked ? "♥" : "♡"
                                            color: liked ? "#BF6BFF" : "#8B96AC"
                                            font.pixelSize: 13
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleLikeKey(itemKey)
                                        }
                                    }
                                }
                            }
                        }

                        // Letras (Real synced LRCLIB lyrics with click-to-seek!)
                        ListView {
                            id: lyricsListView
                            visible: root.rightPane === "lyrics"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 4
                            currentIndex: root.activeLyricIdx
                            highlightFollowsCurrentItem: true
                            model: root.lyricsLoading
                                ? [{ timeSec: -1, text: "Buscando letra sincronizada…" }]
                                : (root.parsedLyrics.length > 0
                                    ? root.parsedLyrics
                                    : [{ timeSec: -1, text: "Sin letra encontrada para esta pista" }])
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool isCur: root.parsedLyrics.length > 0 && index === root.activeLyricIdx
                                width: ListView.view ? ListView.view.width : 0
                                height: lyricTxt.implicitHeight + 10
                                radius: 7
                                color: isCur ? Qt.rgba(0.75, 0.42, 1.00, 0.16) : "transparent"
                                border.width: isCur ? 1 : 0
                                border.color: Qt.rgba(0.75, 0.42, 1.00, 0.50)

                                Text {
                                    id: lyricTxt
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 7
                                    wrapMode: Text.WordWrap
                                    text: (modelData.timeSec >= 0 ? (root.fmtTime(modelData.timeSec) + "  ") : "") + modelData.text
                                    color: isCur ? "#FFFFFF" : "#C3CCDC"
                                    font.pixelSize: 11
                                    font.bold: isCur
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: modelData.timeSec >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (modelData.timeSec >= 0) root.seekTo(modelData.timeSec)
                                    }
                                }
                            }
                        }

                        // EQ View
                        ColumnLayout {
                            visible: root.rightPane === "eq"
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Repeater {
                                    model: [
                                        { id: "flat", label: "Plano" },
                                        { id: "bass", label: "Graves+" },
                                        { id: "vocal", label: "Vocal" },
                                        { id: "night", label: "Noche" }
                                    ]
                                    delegate: Rectangle {
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 24
                                        implicitHeight: 24
                                        radius: 6
                                        color: root.eqPreset === modelData.id ? Theme.accent : "#660F1424"
                                        border.width: 1
                                        border.color: root.eqPreset === modelData.id ? Theme.accent : "#452E9BFF"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: root.eqPreset === modelData.id ? "#FFFFFF" : "#C3CCDC"
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.applyEqPreset(modelData.id)
                                        }
                                    }
                                }
                            }

                            // 5 Vertical Gradient EQ Bands (Full-width equal columns centered symmetrically)
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.eqStatusText
                                color: root.eqSupported ? Theme.success : Theme.warning
                                font.pixelSize: 9
                            }

                            RowLayout {
                                id: eqBandRow
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                spacing: 4
                                Repeater {
                                    model: 5
                                    delegate: Item {
                                        required property int index
                                        readonly property int gainVal: root.eqBands[index] || 0
                                        readonly property real fillFrac: (gainVal + 6) / 12.0
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 1
                                        Layout.minimumWidth: 0
                                        Layout.fillHeight: true

                                        ColumnLayout {
                                            anchors.fill: parent
                                            spacing: 4

                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: (gainVal > 0 ? "+" : "") + gainVal
                                                color: Theme.accentElectric
                                                font.pixelSize: 9
                                                font.bold: true
                                            }

                                            Item {
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true

                                                Rectangle {
                                                    anchors.horizontalCenter: parent.horizontalCenter
                                                    width: 7
                                                    height: parent.height
                                                    radius: 4
                                                    color: "#161C30"

                                                    Rectangle {
                                                        anchors.bottom: parent.bottom
                                                        width: parent.width
                                                        height: Math.max(6, parent.height * fillFrac)
                                                        radius: 4
                                                        gradient: Gradient {
                                                            GradientStop { position: 0.0; color: Theme.accent }
                                                            GradientStop { position: 1.0; color: Theme.accentElectric }
                                                        }
                                                    }
                                                }

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onPressed: (m) => root.setEqBand(index, 6 - (m.y / height) * 12)
                                                    onPositionChanged: (m) => { if (pressed) root.setEqBand(index, 6 - (m.y / height) * 12) }
                                                }
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                horizontalAlignment: Text.AlignHCenter
                                                text: root.eqLabels[index]
                                                color: "#C3CCDC"
                                                font.pixelSize: 9
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 3. Bottom Row: 3 Balanced Compact Cards (fixed 76px height matching Web Preview!)
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.minimumHeight: 76
                Layout.preferredHeight: 76
                Layout.maximumHeight: 76
                spacing: 10

                // Card 1: Dual Mixer
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage { source: Quickshell.iconPath("audio-volume-high"); implicitSize: 13 }
                            Text { text: "Mezclador"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text {
                                text: "Sys " + (root.systemVolume >= 0 ? root.systemVolume + "%" : "N/D") +
                                      " · App " + (root.appVolume >= 0 ? root.appVolume + "%" : "N/D")
                                color: "#C3CCDC"; font.pixelSize: 10
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { Layout.preferredWidth: 50; text: "Sistema"; color: "#C3CCDC"; font.pixelSize: 10 }
                            Item {
                                Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                readonly property real sysRatio: root.systemVolume >= 0 ? (root.systemVolume / 100) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 5; radius: 3; color: "#161C30"
                                    Rectangle {
                                        width: parent.sysRatio > 0 ? Math.max(5, parent.width * parent.sysRatio) : 0
                                        height: parent.height; radius: 3
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: Theme.accent }
                                            GradientStop { position: 1.0; color: Theme.accentElectric }
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 11; height: 11; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - 11, parent.width * parent.sysRatio - 5))
                                    color: "#FFFFFF"; border.width: 2; border.color: Theme.accentElectric
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => root.setSystemVol((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) root.setSystemVol((m.x / width) * 100) }
                                }
                            }
                            Text {
                                Layout.preferredWidth: 30; horizontalAlignment: Text.AlignRight
                                text: root.systemVolume >= 0 ? (root.systemVolume + "%") : "N/D"
                                color: Theme.accentElectric; font.pixelSize: 10; font.bold: true
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { Layout.preferredWidth: 50; elide: Text.ElideRight; text: root.activePlayer === "auto" ? "App" : root.activePlayer; color: "#C3CCDC"; font.pixelSize: 10 }
                            Item {
                                Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                readonly property real appRatio: root.appVolume >= 0 ? (root.appVolume / 100) : 0
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width; height: 5; radius: 3; color: "#161C30"
                                    Rectangle {
                                        width: parent.appRatio > 0 ? Math.max(5, parent.width * parent.appRatio) : 0
                                        height: parent.height; radius: 3
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: Theme.accent }
                                            GradientStop { position: 1.0; color: Theme.accentElectric }
                                        }
                                    }
                                }
                                Rectangle {
                                    width: 11; height: 11; radius: 6; anchors.verticalCenter: parent.verticalCenter
                                    x: Math.max(0, Math.min(parent.width - 11, parent.width * parent.appRatio - 5))
                                    color: "#FFFFFF"; border.width: 2; border.color: Theme.accentElectric
                                }
                                MouseArea {
                                    anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                    onPressed: (m) => root.setPlayerVol((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) root.setPlayerVol((m.x / width) * 100) }
                                }
                            }
                            Text {
                                Layout.preferredWidth: 30; horizontalAlignment: Text.AlignRight
                                text: root.appVolume >= 0 ? (root.appVolume + "%") : "N/D"
                                color: Theme.accentElectric; font.pixelSize: 10; font.bold: true
                            }
                        }
                    }
                }

                // Card 2: Playback Modes
                GlassPanel {
                    Layout.preferredWidth: 238
                    Layout.minimumWidth: 238
                    Layout.fillHeight: true
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: "Modo de reproducción"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Text { text: "♥ " + root.likedKeys.length + "/" + Math.max(1, root.trackHistory.length); color: "#BF6BFF"; font.pixelSize: 10; font.bold: true }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 30; implicitHeight: 30; radius: 8
                                color: root.shuffleOn ? "#34BF6BFF" : "#660F1424"
                                border.width: 1; border.color: root.shuffleOn ? "#88BF6BFF" : "#402E9BFF"
                                Text { anchors.centerIn: parent; text: "Aleatorio"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.toggleShuffle() }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 30; implicitHeight: 30; radius: 8
                                color: root.loopMode === "Playlist" ? "#34BF6BFF" : "#660F1424"
                                border.width: 1; border.color: root.loopMode === "Playlist" ? "#88BF6BFF" : "#402E9BFF"
                                Text { anchors.centerIn: parent; text: "Lista"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setLoop("Playlist") }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 30; implicitHeight: 30; radius: 8
                                color: root.loopMode === "Track" ? "#34BF6BFF" : "#660F1424"
                                border.width: 1; border.color: root.loopMode === "Track" ? "#88BF6BFF" : "#402E9BFF"
                                Text { anchors.centerIn: parent; text: "Pista"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.setLoop("Track") }
                            }
                        }
                    }
                }

                // Card 3: Audio Sink Output + Compact Abrir Chip
                GlassPanel {
                    Layout.preferredWidth: 238
                    Layout.minimumWidth: 238
                    Layout.fillHeight: true
                    cornerRadius: 16
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            IconImage { source: Quickshell.iconPath("audio-speakers"); implicitSize: 13 }
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: root.sinkStatusMsg.length > 0
                                    ? root.sinkStatusMsg
                                    : (root.audioSink === "bluetooth" ? "Bluetooth" : (root.audioSink === "hdmi" ? "Salida HDMI" : "Altavoces"))
                                color: root.sinkStatusMsg.length > 0 ? "#FFCE3A" : "#FFFFFF"
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Rectangle {
                                width: 62; height: 20; radius: 6
                                color: "#660F1424"
                                border.width: 1; border.color: "#28FFFFFF"
                                Text { anchors.centerIn: parent; text: "Abrir ↗"; color: "#F4F7FB"; font.pixelSize: 10 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openActiveApp() }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: [
                                    { id: "speakers", label: "PC" },
                                    { id: "bluetooth", label: "BT" },
                                    { id: "hdmi", label: "HDMI" }
                                ]
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 30
                                    implicitHeight: 30
                                    radius: 8
                                    color: root.audioSink === modelData.id ? "#30BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: root.audioSink === modelData.id ? "#77BF6BFF" : "#402E9BFF"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: root.audioSink === modelData.id ? "#FFFFFF" : "#C3CCDC"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.switchSink(modelData.id)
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
