// LauncherService — datos del lanzador estilo Kickoff (Essentials).
//
// Instancia por consumidor, NO singleton. Sin UI: nombre/avatar del
// usuario del sistema (sin datos personales en el repo), lugares
// (carpetas XDG que existan), ventanas abiertas de KWin y acciones
// de abrir lugar / módulo de Preferencias del sistema / enfocar
// ventana. Las aplicaciones y su lanzamiento siguen en DockService;
// la sesión, en SessionService.
//
// Ventanas: se listan con un script de KWin cargado por qdbus6 que
// imprime "token|clase|título" al journal (mismo mecanismo que
// scripts/applications/minato-action.sh). Enfocar busca por clase +
// título exactos. Si qdbus6/KWin no responden, la lista queda vacía
// y el lanzador simplemente no muestra la categoría Ventanas.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // El lanzador lo activa solo mientras está abierto.
    property bool active: false

    property string userName: ""
    property string avatarPath: ""
    // [{ name, path, icon }] carpetas del usuario que existen.
    property var places: []
    // [{ title, resourceClass, icon }] ventanas abiertas (KWin).
    property var windows: []

    function refresh() {
        if (!infoReader.running)
            infoReader.running = true
        if (!windowsReader.running)
            windowsReader.running = true
    }

    onActiveChanged: if (active) refresh()

    // Usuario, avatar y lugares en una sola lectura. Los lugares
    // salen de xdg-user-dir cuando existe; si no, de las carpetas
    // estándar bajo $HOME. Solo se listan las que existen.
    Process {
        id: infoReader
        running: false
        command: [
            "sh", "-c",
            "U=$(id -un 2>/dev/null); " +
            "G=$(getent passwd \"$U\" 2>/dev/null | cut -d: -f5 | cut -d, -f1); " +
            "[ -n \"$G\" ] || G=\"$U\"; " +
            "A=\"\"; for f in \"$HOME/.face\" \"$HOME/.face.icon\"; do " +
            "  [ -f \"$f\" ] && A=\"$f\" && break; done; " +
            "printf 'USER|%s|%s\\n' \"$G\" \"$A\"; " +
            "emit() { [ -d \"$2\" ] && printf 'PLACE|%s|%s|%s\\n' \"$1\" \"$2\" \"$3\"; }; " +
            "emit 'Inicio' \"$HOME\" 'user-home'; " +
            "D=$(xdg-user-dir DOWNLOAD 2>/dev/null); emit 'Descargas' \"${D:-$HOME/Downloads}\" 'folder-download'; " +
            "D=$(xdg-user-dir DOCUMENTS 2>/dev/null); emit 'Documentos' \"${D:-$HOME/Documents}\" 'folder-documents'; " +
            "D=$(xdg-user-dir PICTURES 2>/dev/null); emit 'Imágenes' \"${D:-$HOME/Pictures}\" 'folder-pictures'; " +
            "D=$(xdg-user-dir MUSIC 2>/dev/null); emit 'Música' \"${D:-$HOME/Music}\" 'folder-music'; " +
            "D=$(xdg-user-dir VIDEOS 2>/dev/null); emit 'Vídeos' \"${D:-$HOME/Videos}\" 'folder-videos'"
        ]
        stdout: SplitParser {
            onRead: (line) => {
                let p = String(line).split("|")
                if (p[0] === "USER") {
                    root.userName = p[1] || ""
                    root.avatarPath = p[2] || ""
                    root.places = []
                } else if (p[0] === "PLACE" && p.length >= 4) {
                    let list = root.places.slice()
                    list.push({ name: p[1], path: p[2], icon: p[3] })
                    root.places = list
                }
            }
        }
    }

    // Ventanas abiertas vía script de KWin (ver cabecera). El token
    // evita leer líneas viejas del journal.
    Process {
        id: windowsReader
        running: false
        command: [
            "bash", "-lc",
            "command -v qdbus6 >/dev/null 2>&1 || exit 0; " +
            "TOKEN=\"MINATO-WIN-$$-$RANDOM\"; " +
            "F=$(mktemp /tmp/minato-win-XXXXXX.js) || exit 0; " +
            "trap 'rm -f \"$F\"' EXIT; " +
            "cat > \"$F\" <<JS\n" +
            "var token = \"$TOKEN\";\n" +
            "var ws = workspace.stackingOrder;\n" +
            "for (var i = ws.length - 1; i >= 0; i--) {\n" +
            "  var w = ws[i];\n" +
            "  var title = String(w.caption || \"\").replace(/\\|/g, \" \").trim();\n" +
            "  if (!title || w.skipTaskbar) continue;\n" +
            "  print(token + \"|\" + String(w.resourceClass || \"\") + \"|\" + title);\n" +
            "}\n" +
            "JS\n" +
            "ID=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \"$F\" \"minato-win-$$\" 2>/dev/null || true); " +
            "case \"$ID\" in ''|*[!0-9]*) exit 0;; esac; " +
            "qdbus6 org.kde.KWin \"/Scripting/Script$ID\" org.kde.kwin.Script.run >/dev/null 2>&1 || true; " +
            "sleep 0.08; " +
            "journalctl --user -b -o cat --no-pager 2>/dev/null | grep -F \"$TOKEN|\" | tail -n 30; " +
            "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript \"$ID\" >/dev/null 2>&1 || true"
        ]
        property var collected: []
        onStarted: collected = []
        stdout: SplitParser {
            onRead: (line) => {
                let p = String(line).split("|")
                if (p.length >= 3 && p[0].indexOf("MINATO-WIN-") === 0) {
                    let list = windowsReader.collected.slice()
                    list.push({
                        resourceClass: p[1],
                        title: p.slice(2).join("|"),
                        icon: p[1] || "application-x-executable"
                    })
                    windowsReader.collected = list
                }
            }
        }
        onExited: root.windows = collected
    }

    function openPlace(path) {
        if (!path) return
        Quickshell.execDetached(["xdg-open", String(path)])
    }

    // Módulo de Preferencias del sistema (kcmshell6 <kcm_id>).
    function openSettingsModule(moduleId) {
        if (!moduleId) return
        Quickshell.execDetached(["kcmshell6", String(moduleId)])
    }

    // Enfocar una ventana abierta por clase + título (script KWin,
    // mismo mecanismo que el listado; el título viaja por entorno
    // para no interpolarlo en el script).
    function focusWindow(win) {
        if (!win) return
        focusRunner.environment = {
            "MINATO_WIN_CLASS": String(win.resourceClass || ""),
            "MINATO_WIN_TITLE": String(win.title || "")
        }
        if (!focusRunner.running)
            focusRunner.running = true
    }

    Process {
        id: focusRunner
        running: false
        command: [
            "bash", "-lc",
            "command -v qdbus6 >/dev/null 2>&1 || exit 0; " +
            "F=$(mktemp /tmp/minato-focus-XXXXXX.js) || exit 0; " +
            "trap 'rm -f \"$F\"' EXIT; " +
            "python3 - \"$F\" <<'PY'\n" +
            "import json, os, sys\n" +
            "cls = json.dumps(os.environ.get('MINATO_WIN_CLASS', '').lower())\n" +
            "title = json.dumps(os.environ.get('MINATO_WIN_TITLE', ''))\n" +
            "script = (\n" +
            "    'var cls = ' + cls + '; var title = ' + title + ';\\n'\n" +
            "    'var ws = workspace.stackingOrder;\\n'\n" +
            "    'for (var i = ws.length - 1; i >= 0; i--) {\\n'\n" +
            "    '  var w = ws[i];\\n'\n" +
            "    '  if (String(w.resourceClass || \"\").toLowerCase() === cls'\n" +
            "    ' && String(w.caption || \"\").trim() === title) {\\n'\n" +
            "    '    w.minimized = false; workspace.activeWindow = w; break;\\n'\n" +
            "    '  }\\n}\\n'\n" +
            ")\n" +
            "open(sys.argv[1], 'w', encoding='utf-8').write(script)\n" +
            "PY\n" +
            "ID=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \"$F\" \"minato-focus-$$\" 2>/dev/null || true); " +
            "case \"$ID\" in ''|*[!0-9]*) exit 0;; esac; " +
            "qdbus6 org.kde.KWin \"/Scripting/Script$ID\" org.kde.kwin.Script.run >/dev/null 2>&1 || true; " +
            "sleep 0.05; " +
            "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript \"$ID\" >/dev/null 2>&1 || true"
        ]
    }
}
