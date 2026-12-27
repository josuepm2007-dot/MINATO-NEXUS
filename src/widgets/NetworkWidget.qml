import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io

Item {
    id: root
    implicitWidth: 300
    implicitHeight: 300

    property var networks: []
    property string statusMsg: ""

    function splitNmcliLine(line) {
        var fields = []
        var cur = ""
        for (var i = 0; i < line.length; i++) {
            var ch = line[i]
            if (ch === "\\" && i + 1 < line.length) {
                cur += line[i + 1]
                i++
            } else if (ch === ":") {
                fields.push(cur)
                cur = ""
            } else {
                cur += ch
            }
        }
        fields.push(cur)
        return fields
    }

    Process {
        id: scanProcess
        command: ["nmcli", "-t", "-f", "SSID,SIGNAL", "device", "wifi", "list"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.trim().split('\n')
                var list = []
                var seen = {}
                for (var i = 0; i < lines.length; i++) {
                    var raw = lines[i].trim()
                    if (!raw) continue
                    var parts = root.splitNmcliLine(raw)
                    if (parts.length < 2) continue
                    var sig = parts[parts.length - 1]
                    var ssid = parts.slice(0, parts.length - 1).join(":")
                    if (ssid && ssid !== "--" && !seen[ssid]) {
                        seen[ssid] = true
                        list.push({ ssid: ssid, signal: sig })
                    }
                }
                root.networks = list
            }
        }
    }

    Column {
        anchors.fill: parent
        spacing: 10

        Row {
            width: parent.width
            spacing: 8
            Text { text: "Redes"; color: "#F4F7FB"; font.pixelSize: 14; font.bold: true }
            Text {
                width: Math.max(0, parent.width - 70)
                elide: Text.ElideRight
                text: root.statusMsg
                color: "#2E9BFF"
                font.pixelSize: 11
                visible: root.statusMsg.length > 0
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        ListView {
            width: parent.width
            height: parent.height - 30
            model: root.networks
            delegate: Rectangle {
                required property var modelData
                width: parent.width
                height: 40
                radius: 8
                color: "#30161C30"
                border.color: "#662E9BFF"

                Row {
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 10
                    Text { text: "📶"; font.pixelSize: 16; anchors.verticalCenter: parent.verticalCenter }
                    Text { width: Math.max(40, parent.width - 110); elide: Text.ElideRight; text: modelData.ssid; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                    Item { width: Math.max(10, parent.width - 140); height: 1 }
                    Text { text: modelData.signal + "%"; color: "#00E5FF"; font.pixelSize: 10; anchors.verticalCenter: parent.verticalCenter }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        if (!modelData.ssid) return
                        root.statusMsg = "Conectando…"
                        connectProcess.command = ["nmcli", "--wait", "20", "device", "wifi", "connect", modelData.ssid]
                        connectProcess.running = true
                    }
                }
            }
        }
    }

    Process {
        id: connectProcess
        running: false
        onExited: (exitCode) => {
            root.statusMsg = exitCode === 0 ? "Conectado" : "Error al conectar"
            scanProcess.running = true
        }
    }
}
