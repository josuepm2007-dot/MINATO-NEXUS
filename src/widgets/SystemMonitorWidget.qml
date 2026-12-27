import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Item {
    id: root

    property int cpuPct: -1
    property int ramPct: -1
    property int tempC: -1
    property int gpuPct: -1

    function parseMetricInt(val) {
        if (val === undefined || val === null) return -1
        var s = String(val).trim()
        if (s === "" || s === "N/D" || s === "--") return -1
        var n = parseInt(s, 10)
        return isNaN(n) ? -1 : n
    }

    Process {
        id: monitorProcess
        command: [
            "bash",
            Qt.resolvedUrl("../../scripts/system/monitor.sh").toString().replace(/^file:\/\//, ""),
            "--extended"
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split("\n")
                for (var i = 0; i < lines.length; i++) {
                    var idx = lines[i].indexOf("=")
                    if (idx < 0) continue
                    var k = lines[i].slice(0, idx).trim()
                    var v = lines[i].slice(idx + 1).trim()
                    if (k === "cpu") root.cpuPct = root.parseMetricInt(v)
                    else if (k === "ram") root.ramPct = root.parseMetricInt(v)
                    else if (k === "temp") root.tempC = root.parseMetricInt(v)
                    else if (k === "gpu") root.gpuPct = root.parseMetricInt(v)
                }
            }
        }
    }

    Timer {
        interval: 2500
        running: true
        repeat: true
        onTriggered: {
            if (!monitorProcess.running)
                monitorProcess.running = true
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 18
        color: "#302B4263"
        border.color: "#555C91C5"

        Column {
            anchors.centerIn: parent
            spacing: 14

            Column {
                spacing: 2
                Text { text: "CPU"; color: "#EAF3FF"; font.pixelSize: 11; anchors.horizontalCenter: parent.horizontalCenter }
                Text {
                    text: root.cpuPct >= 0 ? (root.cpuPct + "%") : "N/D"
                    color: "#83CFFF"; font.pixelSize: 14; font.bold: true; anchors.horizontalCenter: parent.horizontalCenter
                }
                Rectangle {
                    width: 60; height: 4; radius: 2; color: "#39465F"; anchors.horizontalCenter: parent.horizontalCenter
                    Rectangle {
                        width: root.cpuPct >= 0 ? parent.width * Math.min(1, root.cpuPct / 100.0) : 0
                        height: parent.height; radius: 2; color: "#55BFFF"
                    }
                }
            }

            Column {
                spacing: 2
                Text { text: "RAM"; color: "#EAF3FF"; font.pixelSize: 11; anchors.horizontalCenter: parent.horizontalCenter }
                Text {
                    text: root.ramPct >= 0 ? (root.ramPct + "%") : "N/D"
                    color: "#83CFFF"; font.pixelSize: 14; font.bold: true; anchors.horizontalCenter: parent.horizontalCenter
                }
                Rectangle {
                    width: 60; height: 4; radius: 2; color: "#39465F"; anchors.horizontalCenter: parent.horizontalCenter
                    Rectangle {
                        width: root.ramPct >= 0 ? parent.width * Math.min(1, root.ramPct / 100.0) : 0
                        height: parent.height; radius: 2; color: "#55BFFF"
                    }
                }
            }

            Column {
                spacing: 2
                Text { text: "TEMP"; color: "#EAF3FF"; font.pixelSize: 11; anchors.horizontalCenter: parent.horizontalCenter }
                Text {
                    text: root.tempC >= 0 ? (root.tempC + "°C") : "N/D"
                    color: "#83CFFF"; font.pixelSize: 14; font.bold: true; anchors.horizontalCenter: parent.horizontalCenter
                }
                Rectangle {
                    width: 60; height: 4; radius: 2; color: "#39465F"; anchors.horizontalCenter: parent.horizontalCenter
                    Rectangle {
                        width: root.tempC >= 0 ? parent.width * Math.min(1, root.tempC / 100.0) : 0
                        height: parent.height; radius: 2; color: "#55BFFF"
                    }
                }
            }

            Column {
                spacing: 2
                Text { text: "GPU"; color: "#EAF3FF"; font.pixelSize: 11; anchors.horizontalCenter: parent.horizontalCenter }
                Text {
                    text: root.gpuPct >= 0 ? (root.gpuPct + "%") : "N/D"
                    color: "#83CFFF"; font.pixelSize: 14; font.bold: true; anchors.horizontalCenter: parent.horizontalCenter
                }
                Rectangle {
                    width: 60; height: 4; radius: 2; color: "#39465F"; anchors.horizontalCenter: parent.horizontalCenter
                    Rectangle {
                        width: root.gpuPct >= 0 ? parent.width * Math.min(1, root.gpuPct / 100.0) : 0
                        height: parent.height; radius: 2; color: "#55BFFF"
                    }
                }
            }
        }
    }
}
