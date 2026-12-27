import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Item {
    id: root
    implicitWidth: 0
    implicitHeight: 200

    property real speakerVol: -1
    property real micVol: -1
    property real appVol: -1
    property string appSinkInputId: ""
    property string activePlayerName: ""
    property double lastInputMs: 0

    function parseVolRatio(s) {
        if (!s || s === "N/D") return -1
        var v = parseFloat(s)
        if (isNaN(v)) return -1
        return Math.max(0.0, Math.min(1.0, v))
    }

    Process {
        id: audioPoller
        command: [
            "sh", "-c",
            "export LC_ALL=C; " +
            "SPK=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\\.[0-9]+)?$/){printf \"%.2f\", $i; exit}}'); " +
            "MIC=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\\.[0-9]+)?$/){printf \"%.2f\", $i; exit}}'); " +
            "PL=''; " +
            "for p in $(playerctl -l 2>/dev/null); do " +
            "  st=$(playerctl -p \"$p\" status 2>/dev/null); " +
            "  if [ \"$st\" = \"Playing\" ]; then PL=\"$p\"; break; fi; " +
            "  [ -z \"$PL\" ] && PL=\"$p\"; " +
            "done; " +
            "APP=''; SID=''; " +
            "if [ -n \"$PL\" ]; then " +
            "  APP=$(playerctl -p \"$PL\" volume 2>/dev/null | awk '{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+(\\.[0-9]+)?$/){printf \"%.2f\", $i; exit}}'); " +
            "fi; " +
            "if [ -z \"$APP\" ] && command -v pactl >/dev/null 2>&1; then " +
            "  SID=$(pactl list short sink-inputs 2>/dev/null | head -n1 | awk '{print $1}'); " +
            "  if [ -n \"$SID\" ]; then " +
            "    APP=$(pactl list sink-inputs 2>/dev/null | awk -v id=\"$SID\" '$0 ~ \"Sink Input #\" id {f=1} f && /Volume:/ {for(i=1;i<=NF;i++) if($i ~ /%$/){gsub(\"%\",\"\",$i); printf \"%.2f\", $i/100; exit}}'); " +
            "  fi; " +
            "fi; " +
            "echo \"${SPK:-N/D}|${MIC:-N/D}|${APP:-N/D}|${SID}|${PL}\""
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if ((Date.now() - root.lastInputMs) <= 1200) return
                var parts = text.trim().split("|")
                if (parts.length < 3) return
                root.speakerVol = root.parseVolRatio(parts[0])
                root.micVol = root.parseVolRatio(parts[1])
                root.appVol = root.parseVolRatio(parts[2])
                root.appSinkInputId = parts.length >= 4 ? (parts[3] || "").trim() : ""
                root.activePlayerName = parts.length >= 5 ? (parts[4] || "").trim() : ""
            }
        }
    }

    Timer {
        interval: 2000
        running: root.visible
        repeat: true
        onTriggered: {
            if (!audioPoller.running)
                audioPoller.running = true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: "#302B4263"
        border.color: "#555C91C5"

        // Row centrado horizontal y verticalmente
        Row {
            anchors.centerIn: parent
            spacing: 15

            // Altavoces
            Column {
                spacing: 5
                Text { text: "🔊"; font.pixelSize: 16; anchors.horizontalCenter: parent.horizontalCenter }
                Text { text: "Speakers"; color: "#EAF3FF"; font.pixelSize: 10; anchors.horizontalCenter: parent.horizontalCenter }
                Item {
                    width: 20; height: 80; anchors.horizontalCenter: parent.horizontalCenter
                    readonly property real ratio: root.speakerVol >= 0 ? root.speakerVol : 0
                    Rectangle { width: 6; height: parent.height; radius: 3; color: "#39465F"; anchors.centerIn: parent }
                    Rectangle { width: 6; height: parent.height * parent.ratio; radius: 3; color: "#55BFFF"; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter }
                    Rectangle { width: 12; height: 12; radius: 6; color: "#EAF7FF"; border.color: "#55BFFF"; border.width: 2; x: (parent.width - width) / 2; y: (parent.height * (1 - parent.ratio)) - (height / 2) }
                    MouseArea {
                        anchors.fill: parent
                        onPressed: (mouse) => {
                            root.lastInputMs = Date.now()
                            var newVol = Math.max(0.0, Math.min(1.0, 1.0 - (mouse.y / height)))
                            root.speakerVol = newVol
                            Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", newVol.toFixed(2)])
                        }
                        onPositionChanged: (mouse) => {
                            if (pressed) {
                                root.lastInputMs = Date.now()
                                var newVol = Math.max(0.0, Math.min(1.0, 1.0 - (mouse.y / height)))
                                root.speakerVol = newVol
                                Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", newVol.toFixed(2)])
                            }
                        }
                    }
                }
                Text {
                    text: root.speakerVol >= 0 ? (Math.round(root.speakerVol * 100) + "%") : "N/D"
                    color: "#83CFFF"; font.pixelSize: 10; anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            // Micrófono
            Column {
                spacing: 5
                Text { text: "🎤"; font.pixelSize: 16; anchors.horizontalCenter: parent.horizontalCenter }
                Text { text: "Mic"; color: "#EAF3FF"; font.pixelSize: 10; anchors.horizontalCenter: parent.horizontalCenter }
                Item {
                    width: 20; height: 80; anchors.horizontalCenter: parent.horizontalCenter
                    readonly property real ratio: root.micVol >= 0 ? root.micVol : 0
                    Rectangle { width: 6; height: parent.height; radius: 3; color: "#39465F"; anchors.centerIn: parent }
                    Rectangle { width: 6; height: parent.height * parent.ratio; radius: 3; color: "#55BFFF"; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter }
                    Rectangle { width: 12; height: 12; radius: 6; color: "#EAF7FF"; border.color: "#55BFFF"; border.width: 2; x: (parent.width - width) / 2; y: (parent.height * (1 - parent.ratio)) - (height / 2) }
                    MouseArea {
                        anchors.fill: parent
                        onPressed: (mouse) => {
                            root.lastInputMs = Date.now()
                            var newVol = Math.max(0.0, Math.min(1.0, 1.0 - (mouse.y / height)))
                            root.micVol = newVol
                            Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", newVol.toFixed(2)])
                        }
                        onPositionChanged: (mouse) => {
                            if (pressed) {
                                root.lastInputMs = Date.now()
                                var newVol = Math.max(0.0, Math.min(1.0, 1.0 - (mouse.y / height)))
                                root.micVol = newVol
                                Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SOURCE@", newVol.toFixed(2)])
                            }
                        }
                    }
                }
                Text {
                    text: root.micVol >= 0 ? (Math.round(root.micVol * 100) + "%") : "N/D"
                    color: "#83CFFF"; font.pixelSize: 10; anchors.horizontalCenter: parent.horizontalCenter
                }
            }

            // Apps (solo MPRIS o sink-input real; nunca alias al sink maestro)
            Column {
                spacing: 5
                opacity: (root.activePlayerName.length > 0 || root.appSinkInputId.length > 0 || root.appVol >= 0) ? 1.0 : 0.45
                Text { text: "🌐"; font.pixelSize: 16; anchors.horizontalCenter: parent.horizontalCenter }
                Text { text: "Apps"; color: "#EAF3FF"; font.pixelSize: 10; anchors.horizontalCenter: parent.horizontalCenter }
                Item {
                    width: 20; height: 80; anchors.horizontalCenter: parent.horizontalCenter
                    readonly property real ratio: root.appVol >= 0 ? root.appVol : 0
                    Rectangle { width: 6; height: parent.height; radius: 3; color: "#39465F"; anchors.centerIn: parent }
                    Rectangle { width: 6; height: parent.height * parent.ratio; radius: 3; color: "#55BFFF"; anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter }
                    Rectangle { width: 12; height: 12; radius: 6; color: "#EAF7FF"; border.color: "#55BFFF"; border.width: 2; x: (parent.width - width) / 2; y: (parent.height * (1 - parent.ratio)) - (height / 2) }
                    MouseArea {
                        anchors.fill: parent
                        enabled: root.activePlayerName.length > 0 || root.appSinkInputId.length > 0
                        function applyAppVol(mouseY) {
                            root.lastInputMs = Date.now()
                            var newVol = Math.max(0.0, Math.min(1.0, 1.0 - (mouseY / height)))
                            root.appVol = newVol
                            if (root.activePlayerName.length > 0) {
                                Quickshell.execDetached(["playerctl", "-p", root.activePlayerName, "volume", newVol.toFixed(2)])
                            } else if (root.appSinkInputId.length > 0) {
                                Quickshell.execDetached(["pactl", "set-sink-input-volume", root.appSinkInputId, Math.round(newVol * 100) + "%"])
                            }
                        }
                        onPressed: (mouse) => applyAppVol(mouse.y)
                        onPositionChanged: (mouse) => { if (pressed) applyAppVol(mouse.y) }
                    }
                }
                Text {
                    text: root.appVol >= 0 ? (Math.round(root.appVol * 100) + "%") : "N/D"
                    color: "#83CFFF"; font.pixelSize: 10; anchors.horizontalCenter: parent.horizontalCenter
                }
            }
        }
    }
}
