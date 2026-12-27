// OsdService — aviso flotante de volumen/brillo de MINATO (opt-in).
//
// CONVIVENCIA CON PLASMA: Plasma ya muestra su propio OSD al cambiar
// volumen/brillo con las teclas. Si MINATO mostrara el suyo a la vez,
// habría doble aviso. Por eso va APAGADO por defecto (bandera
// ~/.config/minato-nexus/osd-enabled, toggle "OSD de MINATO" en
// Ajustes): al activarlo conviene apagar el OSD de Plasma
// (Preferencias del sistema → Notificaciones → "Mostrar OSD" /
// en plasma-systemmonitor no; ver README) para quedarse solo con
// el de MINATO.
//
// Detección por sondeo ligero (350 ms) de wpctl/brightnessctl
// comparando con el valor anterior: no se muestra al arrancar (la
// primera lectura solo siembra) y los cambios desde los sliders del
// Centro de Control también lo disparan — es el mismo aviso que
// daría Plasma, así que no es doble aviso dentro de MINATO; si el
// Centro de Control está abierto el OSD queda detrás de su capa
// Overlay y apenas se nota. Decisión documentada en README.
//
// Instancia por consumidor: lo crea Essentials (siempre vivo).
// Sin UI: emite osdChanged(kind, percent, muted) y la vista pinta.
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    property bool active: false
    // Opt-in leído de la bandera; apagado por defecto.
    property bool enabled: false

    signal osdChanged(string kind, int percent, bool muted)

    property int lastVolume: -1
    property bool lastMuted: false
    property int lastBrightness: -1

    Process {
        id: reader
        command: ["sh", "-c",
            "V=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null); " +
            "VP=$(printf '%s' \"$V\" | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\\.[0-9]+)?$/){printf \"%d\", $i*100; exit}}'); " +
            "VM=0; case \"$V\" in *MUTED*) VM=1;; esac; " +
            "B=$(brightnessctl -c backlight -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "[ -z \"$B\" ] && B=$(brightnessctl -m 2>/dev/null | head -n1 | cut -d, -f4 | tr -d '%'); " +
            "echo \"${VP:-}|$VM|${B:-}\""]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                let p = this.text.trim().split("|")
                if (p.length < 3) return
                let vol = p[0] === "" ? -1 : parseInt(p[0])
                let muted = (p[1] === "1")
                let bri = p[2] === "" ? -1 : parseInt(p[2])
                // Primera lectura: sembrar sin avisar.
                if (root.lastVolume < 0 && root.lastBrightness < 0) {
                    root.lastVolume = vol
                    root.lastMuted = muted
                    root.lastBrightness = bri
                    return
                }
                if (vol >= 0 && (vol !== root.lastVolume || muted !== root.lastMuted)) {
                    root.lastVolume = vol
                    root.lastMuted = muted
                    if (root.enabled)
                        root.osdChanged("volume", Math.max(0, Math.min(150, vol)), muted)
                }
                if (bri >= 0 && root.lastBrightness >= 0 && bri !== root.lastBrightness) {
                    root.lastBrightness = bri
                    if (root.enabled)
                        root.osdChanged("brightness", Math.max(0, Math.min(100, bri)), false)
                } else if (bri >= 0 && root.lastBrightness < 0) {
                    root.lastBrightness = bri
                }
            }
        }
    }

    Timer {
        interval: 350
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!reader.running)
                reader.running = true
        }
    }

    Process {
        id: prefsPoller
        command: ["sh", "-c", "[ -f \"$HOME/.config/minato-nexus/osd-enabled\" ] && echo 1 || echo 0"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                root.enabled = (this.text.trim() === "1")
            }
        }
    }

    Timer {
        interval: 2500
        running: root.active
        repeat: true
        onTriggered: {
            if (!prefsPoller.running)
                prefsPoller.running = true
        }
    }
}
