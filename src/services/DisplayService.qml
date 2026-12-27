// DisplayService — capa de servicios QML (Fase 5), extraído de BrightnessTab.
//
// Instancia por consumidor, NO singleton: cada pestaña crea la suya y liga
// `active` a su `visible`, así el sondeo (2500 ms) corre solo con esa
// pestaña visible, igual que antes de la extracción.
//
// Sin UI: solo estado, proceso lector, temporizador, parseo y acciones de
// sistema (brillo interno/externo, contraste, luz nocturna/Kelvin, Hz/modos,
// presets y modo descanso; mismos comandos e intervalos que tenía la pestaña).
// La selección visual queda en la pestaña (displayTarget, activePreset y
// lastInputMs): displayTarget y lastInputMs entran por binding y aquí son de
// solo lectura; las acciones emiten inputMarked()/presetRequested(nombre)
// para que la pestaña actualice su estado. El repintado del arco de brillo
// (Canvas de la pestaña) se dispara desde la pestaña vía Connections sobre
// brightness/extBrightness, como hacían los on*Changed originales.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    // true mientras la pestaña consumidora está visible; gobierna el sondeo.
    property bool active: false

    // Entradas desde la pestaña (binding); no escribir desde el servicio.
    property string displayTarget: "edp" // "edp" | "hdmi" | "sync"
    property double lastInputMs: 0
    signal inputMarked()
    signal presetRequested(string name)

    property int brightness: 80
    property int extBrightness: 75
    property bool restMode: false
    property bool nightOn: false
    property bool nightSchedule: false
    property int kelvin: 4200
    property int extraDim: 0
    property int contrastPct: 100
    property string refreshHzLabel: ""
    property bool extConnected: false
    property string extOutputName: "HDMI-1"
    property string internalOutputName: ""
    readonly property string displayResolutionEnv: String(Quickshell.env("MINATO_DISPLAY_RESOLUTION") || "").trim()
    readonly property string configuredResolution: /^[0-9]{3,5}x[0-9]{3,5}$/.test(displayResolutionEnv) ? displayResolutionEnv : ""
    property string displayResolution: configuredResolution

    property int savedBrightness: 80
    property int savedKelvin: 4200
    property bool savedNightOn: false
    property int savedExtraDim: 0

    Process {
        id: brightReader
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "BRI=''; " +
            "if command -v qdbus6 >/dev/null 2>&1; then " +
            "  BC=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightness 2>/dev/null || true); " +
            "  BM=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax 2>/dev/null || true); " +
            "  if [ -n \"$BC\" ] && [ -n \"$BM\" ] && [ \"$BM\" -gt 0 ] 2>/dev/null; then BRI=$(( BC * 100 / BM )); fi; " +
            "fi; " +
            "[ -z \"$BRI\" ] && BRI=$(brightnessctl -c backlight -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "[ -z \"$BRI\" ] && BRI=$(brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "NL=$(kreadconfig6 --file kwinrc --group NightColor --key Active 2>/dev/null || echo false); " +
            "NM=$(kreadconfig6 --file kwinrc --group NightColor --key Mode 2>/dev/null || echo Constant); " +
            "NT=$(kreadconfig6 --file kwinrc --group NightColor --key NightTemperature 2>/dev/null || echo 4200); " +
            "KS=$(kscreen-doctor -o 2>/dev/null | sed 's/\\x1b\\[[0-9;]*m//g'); " +
            "INT_NAME=$(printf '%s\\n' \"$KS\" | awk '/^Output:/{if($3 ~ /^(eDP|LVDS|DSI)/){print $3; exit}}'); " +
            "MODES=$(printf '%s\\n' \"$KS\" | awk '/^Output:/{cur=($3 ~ /^(eDP|LVDS|DSI)/)} cur && /Modes:/{sub(/^[^:]*:/,\"\"); print; exit}'); " +
            "EXT_LINE=$(printf '%s\\n' \"$KS\" | awk '/Output:/{out=$3} /connected/{if(out ~ /HDMI|DP-/ && out !~ /eDP/) {print out; exit}}'); " +
            "EXT_CONN=0; EXT_NAME='HDMI-1'; " +
            "if [ -n \"$EXT_LINE\" ]; then EXT_CONN=1; EXT_NAME=\"$EXT_LINE\"; " +
            "elif grep -q '^connected' /sys/class/drm/card*-HDMI*/status 2>/dev/null; then EXT_CONN=1; EXT_NAME='HDMI-1'; fi; " +
            "echo \"${BRI:-80}|$NL|$NT|$NM|$EXT_CONN|$EXT_NAME|$INT_NAME|$MODES\""
        ]
        running: false
        stdout: SplitParser {
            onRead: (data) => {
                if ((Date.now() - root.lastInputMs) <= 1800) return
                var parts = data.trim().split("|")
                var val = parseInt(parts[0])
                if (!isNaN(val) && val > 0) {
                    root.brightness = val
                    root.savedBrightness = val
                }
                if (parts.length >= 3) {
                    root.nightOn = (parts[1] === "true")
                    var k = parseInt(parts[2])
                    if (!isNaN(k) && k >= 2500) root.kelvin = k
                }
                if (parts.length >= 4) {
                    root.nightSchedule = (parts[3] === "Times" || parts[3] === "Automatic")
                }
                if (parts.length >= 6) {
                    root.extConnected = (parts[4] === "1")
                    if (parts[5] && parts[5].length > 0) root.extOutputName = parts[5]
                }
                if (parts.length >= 8)
                    root.applyInternalModes(parts[6], parts[7])
            }
        }
    }

    Timer {
        interval: 2500
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!brightReader.running)
                brightReader.running = true
        }
    }

    // Resolución y Hz actuales de la salida interna según kscreen-doctor
    // (modo marcado con *); sin detección se conserva el respaldo de
    // MINATO_DISPLAY_RESOLUTION y no se inventa ninguna cifra.
    function applyInternalModes(outputName, modesLine) {
        if (outputName && outputName.length > 0)
            root.internalOutputName = outputName
        var tokens = String(modesLine || "").trim().split(/\s+/)
        for (var i = 0; i < tokens.length; i++) {
            var m = tokens[i].match(/([0-9]+x[0-9]+)@([0-9]+(?:\.[0-9]+)?)(.*)$/)
            if (m && m[3].indexOf("*") >= 0) {
                root.displayResolution = m[1]
                var hz = Math.round(parseFloat(m[2]))
                root.refreshHzLabel = hz > 0 ? (hz + "Hz") : ""
                return
            }
        }
        if (root.configuredResolution.length > 0)
            root.displayResolution = root.configuredResolution
    }

    function applyExternalBrightness(clamped) {
        var effectiveExt = Math.max(2, Math.round(clamped * (1 - root.extraDim * 0.008)))
        var safeOut = root.extOutputName.replace(/[^A-Za-z0-9._-]/g, "")
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; PCT=\"$1\"; OUT=\"$2\"; " +
            "if command -v kscreen-doctor >/dev/null 2>&1; then " +
            "  kscreen-doctor \"output.$OUT.brightness.$PCT\" >/dev/null 2>&1 || kscreen-doctor \"output.HDMI-1.brightness.$PCT\" >/dev/null 2>&1 || kscreen-doctor \"output.HDMI-A-1.brightness.$PCT\" >/dev/null 2>&1 || true; " +
            "fi; " +
            "if command -v qdbus6 >/dev/null 2>&1; then " +
            "  for D in $(qdbus6 org.kde.ScreenBrightness 2>/dev/null | grep -E '/display[0-9]+' || true); do " +
            "    LBL=$(qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.Label 2>/dev/null || true); " +
            "    IS_INT=$(qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.IsInternal 2>/dev/null || echo true); " +
            "    if [ \"$IS_INT\" = \"false\" ] || printf '%s' \"$LBL\" | grep -qiE 'HDMI|DP'; then " +
            "      MAXD=$(qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.MaxBrightness 2>/dev/null || echo 100); " +
            "      VALD=$(( MAXD * PCT / 100 )); " +
            "      qdbus6 org.kde.ScreenBrightness \"$D\" org.kde.ScreenBrightness.Display.SetBrightness \"$VALD\" 0 >/dev/null 2>&1 || true; " +
            "    fi; " +
            "  done; " +
            "fi; " +
            "if command -v ddcutil >/dev/null 2>&1; then ddcutil setvcp 10 \"$PCT\" --noverify >/dev/null 2>&1 || true; fi",
            "_", String(effectiveExt), safeOut
        ])
    }

    function applyContrast(pct) {
        root.inputMarked()
        var c = Math.max(85, Math.min(115, Math.round(pct)))
        root.contrastPct = c
        var vcpContrast = Math.max(20, Math.min(100, Math.round(50 + (c - 100) * 2)))
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v ddcutil >/dev/null 2>&1; then ddcutil setvcp 12 \"$1\" --noverify >/dev/null 2>&1 || true; fi",
            "_", String(vcpContrast)
        ])
    }

    function applyHardwareBrightness(pct) {
        root.inputMarked()
        var clamped = Math.max(2, Math.min(100, Math.round(pct)))
        if (root.displayTarget === "hdmi") {
            root.extBrightness = clamped
            root.applyExternalBrightness(clamped)
            return
        }
        if (root.displayTarget === "sync") {
            root.brightness = clamped
            root.extBrightness = clamped
            root.applyExternalBrightness(clamped)
        } else {
            root.brightness = clamped
        }
        var effective = Math.max(2, Math.round(clamped * (1 - root.extraDim * 0.008)))
        Quickshell.execDetached([
            "sh", "-c",
            "export LC_ALL=C; PCT=\"$1\"; " +
            "if command -v qdbus6 >/dev/null 2>&1 && MAX=$(qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.brightnessMax 2>/dev/null) && [ -n \"$MAX\" ] && [ \"$MAX\" -gt 0 ] 2>/dev/null; then " +
            "  VAL=$(( MAX * PCT / 100 )); " +
            "  qdbus6 org.kde.Solid.PowerManagement /org/kde/Solid/PowerManagement/Actions/BrightnessControl org.kde.Solid.PowerManagement.Actions.BrightnessControl.setBrightness \"$VAL\" >/dev/null 2>&1 || true; " +
            "fi; " +
            "brightnessctl -c backlight set \"${PCT}%\" >/dev/null 2>&1 || brightnessctl set \"${PCT}%\" >/dev/null 2>&1 || true",
            "_", String(effective)
        ])
    }

    function applyNightLight(enabled, tempK, useSchedule) {
        root.inputMarked()
        root.nightOn = enabled
        root.kelvin = Math.max(2700, Math.min(6500, Math.round(tempK)))
        if (useSchedule !== undefined) root.nightSchedule = useSchedule
        var modeStr = root.nightSchedule ? "Times" : "Constant"
        Quickshell.execDetached([
            "sh", "-c",
            "kwriteconfig6 --file kwinrc --group NightColor --key Active \"$1\" && " +
            "kwriteconfig6 --file kwinrc --group NightColor --key Mode \"$2\" && " +
            "kwriteconfig6 --file kwinrc --group NightColor --key NightTemperature \"$3\" && " +
            "qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1 || true",
            "_", (enabled ? "true" : "false"), modeStr, String(root.kelvin)
        ])
    }

    function toggleRestMode() {
        root.restMode = !root.restMode
        if (root.restMode) {
            root.savedBrightness = root.brightness
            root.savedKelvin = root.kelvin
            root.savedNightOn = root.nightOn
            root.savedExtraDim = root.extraDim
            root.presetRequested("night")
            root.extraDim = 15
            root.applyHardwareBrightness(20)
            root.applyNightLight(true, 3500)
        } else {
            root.presetRequested("custom")
            root.extraDim = root.savedExtraDim
            root.applyHardwareBrightness(root.savedBrightness)
            root.applyNightLight(root.savedNightOn, root.savedKelvin)
        }
    }

    function applyPreset(name) {
        root.presetRequested(name)
        if (name === "study") {
            root.restMode = false
            root.extraDim = 0
            root.applyHardwareBrightness(88)
            root.applyNightLight(false, 6000)
        } else if (name === "reading") {
            root.restMode = false
            root.extraDim = 0
            root.applyHardwareBrightness(56)
            root.applyNightLight(true, 4100)
        } else if (name === "cinema") {
            root.restMode = false
            root.extraDim = 10
            root.applyHardwareBrightness(42)
            root.applyNightLight(false, 5200)
        } else if (name === "night") {
            root.restMode = true
            root.extraDim = 18
            root.applyHardwareBrightness(20)
            root.applyNightLight(true, 3200)
        }
    }

    function resetDisplay() {
        root.restMode = false
        root.presetRequested("custom")
        root.extraDim = 0
        root.contrastPct = 100
        root.nightSchedule = false
        root.applyHardwareBrightness(80)
        root.applyNightLight(false, 4200, false)
    }
}
