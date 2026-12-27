import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../resources/themes"
import "../components"
import "../services"

Item {
    id: root

    // Estado visual de la pestaña; el estado/acciones de medios viven en media.

    property string visualizerMode: "bars"
    property string rightPane: "list"
    property bool lyricsOnCover: false
    property real animPhase: 0
    property double lastInputMs: 0

    readonly property var eqLabels: ["60Hz", "230Hz", "910Hz", "3.6k", "14k"]

    readonly property int activeLyricIdx: {
        if (!media.parsedLyrics || media.parsedLyrics.length === 0) return -1
        var best = 0
        var hasTimed = false
        for (var i = 0; i < media.parsedLyrics.length; i++) {
            var t = media.parsedLyrics[i].timeSec
            if (t >= 0) {
                hasTimed = true
                if (media.positionSec >= t) best = i
            }
        }
        if (!hasTimed) {
            var frac = media.durationSec > 0 ? Math.min(0.99, media.positionSec / media.durationSec) : 0
            return Math.min(media.parsedLyrics.length - 1, Math.floor(frac * media.parsedLyrics.length))
        }
        return best
    }

    function markInput() {
        root.lastInputMs = Date.now()
    }

    function playerDotColor(id) {
        if (id === "spotify") return Theme.accent
        if (id === "firefox") return "#BF6BFF"
        if (id === "elisa") return Theme.accent
        return Theme.accent
    }

    Timer {
        interval: 75
        running: root.visible && media.isPlaying
        repeat: true
        onTriggered: {
            root.animPhase = (root.animPhase + 0.24) % 62.8
            vizCanvas.requestPaint()
        }
    }

    function fmtTime(sec) {
        var s = Math.max(0, Math.floor(sec))
        var m = Math.floor(s / 60)
        var r = s % 60
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r
    }

    MediaService {
        id: media
        active: root.visible
        lastInputMs: root.lastInputMs
        onInputMarked: root.markInput()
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
                        model: media.availablePlayers
                        delegate: Rectangle {
                            required property string modelData
                            Layout.preferredWidth: 70
                            Layout.preferredHeight: 25
                            implicitWidth: 70
                            implicitHeight: 25
                            radius: 8
                            color: media.activePlayer === modelData ? "#30BF6BFF" : "#440F1424"
                            border.width: 1
                            border.color: media.activePlayer === modelData ? "#77BF6BFF" : "#302E9BFF"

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
                                    color: media.activePlayer === modelData ? "#F4F7FB" : "#C3CCDC"
                                    font.pixelSize: 11
                                    font.bold: media.activePlayer === modelData
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    media.activePlayer = modelData
                                    media.pollNow()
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
                            model: media.sleepRemainingSec > 0 ? [0] : [15, 30, 60]
                            delegate: Rectangle {
                                required property int modelData
                                width: media.sleepRemainingSec > 0 ? 60 : 34
                                height: 25
                                radius: 8
                                color: media.sleepRemainingSec > 0 ? "#28BF6BFF" : "#550F1424"
                                border.width: 1
                                border.color: media.sleepRemainingSec > 0 ? "#66BF6BFF" : "#382E9BFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: media.sleepRemainingSec > 0 ? root.fmtTime(media.sleepRemainingSec) + " ×" : modelData + "m"
                                    color: media.sleepRemainingSec > 0 ? "#BF6BFF" : "#C3CCDC"
                                    font.pixelSize: 10
                                    font.bold: media.sleepRemainingSec > 0
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: media.sleepRemainingSec = (modelData === 0 ? 0 : modelData * 60)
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
                            source: media.localCoverUrl.length > 0 ? media.localCoverUrl : media.coverUrl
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
                            text: (media.trackAlbum.length > 0 ? media.trackAlbum : "MPRIS AUDIO").toUpperCase()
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
                            visible: media.parsedLyrics.length > 0 && root.activeLyricIdx > 0
                            text: (media.parsedLyrics.length > 0 && root.activeLyricIdx > 0) ? media.parsedLyrics[root.activeLyricIdx - 1].text : ""
                            color: Qt.rgba(1, 1, 1, 0.48)
                            font.pixelSize: 10
                        }

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignHCenter
                            text: media.lyricsLoading
                                ? "Buscando letra…"
                                : (media.parsedLyrics.length > 0 && root.activeLyricIdx >= 0
                                    ? media.parsedLyrics[root.activeLyricIdx].text
                                    : "Letra no disponible para esta pista")
                            color: "#FFFFFF"
                            font.pixelSize: 13
                            font.bold: true
                        }

                        Text {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            horizontalAlignment: Text.AlignHCenter
                            visible: media.parsedLyrics.length > 0 && root.activeLyricIdx >= 0 && root.activeLyricIdx + 1 < media.parsedLyrics.length
                            text: (media.parsedLyrics.length > 0 && root.activeLyricIdx + 1 < media.parsedLyrics.length) ? media.parsedLyrics[root.activeLyricIdx + 1].text : ""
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
                                if (root.lyricsOnCover && media.parsedLyrics.length === 0 && !media.lyricsLoading) {
                                    media.fetchLyricsForCurrentTrack()
                                }
                            }
                        }
                    }

                    Rectangle {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 9
                        width: 26; height: 24; radius: 7
                        color: media.isFavorite ? Qt.rgba(0.75, 0.42, 1.00, 0.30) : Qt.rgba(0, 0, 0, 0.45)
                        border.width: 1
                        border.color: media.isFavorite ? "#BF6BFF" : Qt.rgba(1, 1, 1, 0.25)
                        Text { anchors.centerIn: parent; text: media.isFavorite ? "♥" : "♡"; color: media.isFavorite ? "#BF6BFF" : "#FFFFFF"; font.pixelSize: 12 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.toggleLikeKey(media.trackArtist + "||" + media.trackTitle) }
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
                                color: root.playerDotColor(media.detectedPlayer.indexOf("spotify") >= 0 ? "spotify" : (media.detectedPlayer.indexOf("firefox") >= 0 ? "firefox" : (media.detectedPlayer.indexOf("elisa") >= 0 ? "elisa" : media.activePlayer)))
                                Text { anchors.centerIn: parent; text: "♪"; color: "#090B14"; font.pixelSize: 9; font.bold: true }
                            }
                            Text {
                                text: {
                                    var src = media.activePlayer === "auto"
                                        ? (media.detectedPlayer.length > 0 ? media.detectedPlayer.split(".")[0] : "Auto")
                                        : media.activePlayer
                                    return (src.charAt(0).toUpperCase() + src.slice(1)) + " · " + (media.isPlaying ? "Reproduciendo" : "En pausa")
                                }
                                color: Theme.accent
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                visible: media.eqPreset !== "flat"
                                width: 72; height: 18; radius: 5
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.25)
                                border.width: 1; border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.55)
                                Text { anchors.centerIn: parent; text: "EQ " + media.eqPreset; color: "#C3CCDC"; font.pixelSize: 9; font.bold: true }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: media.trackTitle
                            color: "#FFFFFF"
                            font.pixelSize: 20
                            font.bold: true
                        }
                        Text {
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                            text: (media.trackAlbum && media.trackAlbum !== media.trackTitle) ? (media.trackArtist + " · " + media.trackAlbum) : media.trackArtist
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
                                        var amp = media.isPlaying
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
                                         ctx.fillStyle = media.isPlaying ? "#00E5FF" : "rgba(0,229,255,0.35)"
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
                                        var py = midY - (media.isPlaying ? Math.sin(root.animPhase + j * 0.35) * (height * 0.30) : Math.sin(j * 0.35) * 3)
                                        if (j === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
                                    }
                                    ctx.strokeStyle = "rgba(184,77,255,0.55)"
                                    ctx.lineWidth = 2
                                    ctx.stroke()

                                    ctx.beginPath()
                                    for (var k = 0; k <= steps; k++) {
                                        var kx = (k / steps) * width
                                        var ky = midY + (media.isPlaying ? Math.sin(root.animPhase + k * 0.38) * (height * 0.40) : Math.sin(k * 0.38) * 4)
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
                                    width: Math.max(5, parent.width * Math.min(1, media.positionSec / Math.max(1, media.durationSec)))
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
                                x: Math.max(0, Math.min(parent.width - 12, parent.width * Math.min(1, media.positionSec / Math.max(1, media.durationSec)) - 6))
                                color: "#FFFFFF"
                                border.width: 2; border.color: Theme.accent
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: (m) => media.seekTo((m.x / width) * media.durationSec)
                                onPositionChanged: (m) => { if (pressed) media.seekTo((m.x / width) * media.durationSec) }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { text: root.fmtTime(media.positionSec); color: "#C3CCDC"; font.pixelSize: 10 }
                            Item { Layout.fillWidth: true }
                            Text { text: media.durationSec > 0 ? root.fmtTime(media.durationSec) : "--:--"; color: "#C3CCDC"; font.pixelSize: 10 }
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
                                property bool active: media.shuffleOn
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
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.toggleShuffle() }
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
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.runMpris("previous") }
                        }

                        Rectangle {
                            width: 48; height: 48; radius: 24
                            color: "#38BF6BFF"
                            border.width: 1.5; border.color: "#AABF6BFF"
                            Canvas {
                                id: playPauseCanvas
                                anchors.centerIn: parent
                                width: 18; height: 18
                                property bool playing: media.isPlaying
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
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.runMpris("play-pause") }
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
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.runMpris("next") }
                        }

                        Rectangle {
                            width: 30; height: 30; radius: 15
                            color: "transparent"
                            Canvas {
                                anchors.centerIn: parent
                                width: 15; height: 15
                                property string mode: media.loopMode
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
                                visible: media.loopMode === "Track"
                                anchors.centerIn: parent
                                text: "1"
                                color: Theme.accent
                                font.pixelSize: 8
                                font.bold: true
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.cycleLoop() }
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
                            model: media.trackHistory.length > 0 ? media.trackHistory : [{ title: media.trackTitle, artist: media.trackArtist, album: "", cover: media.localCoverUrl.length > 0 ? media.localCoverUrl : media.coverUrl }]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property string itemKey: modelData.artist + "||" + modelData.title
                                readonly property bool isCur: modelData.title === media.trackTitle && modelData.artist === media.trackArtist
                                readonly property string thumbSource: (isCur && media.localCoverUrl.length > 0) ? media.localCoverUrl : (modelData.cover ? modelData.cover : (isCur ? media.coverUrl : ""))
                                readonly property bool liked: media.likedKeys.indexOf(itemKey) >= 0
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
                                            onClicked: media.toggleLikeKey(itemKey)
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
                            model: media.lyricsLoading
                                ? [{ timeSec: -1, text: "Buscando letra sincronizada…" }]
                                : (media.parsedLyrics.length > 0
                                    ? media.parsedLyrics
                                    : [{ timeSec: -1, text: "Sin letra encontrada para esta pista" }])
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool isCur: media.parsedLyrics.length > 0 && index === root.activeLyricIdx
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
                                        if (modelData.timeSec >= 0) media.seekTo(modelData.timeSec)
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
                                        color: media.eqPreset === modelData.id ? Theme.accent : "#660F1424"
                                        border.width: 1
                                        border.color: media.eqPreset === modelData.id ? Theme.accent : "#452E9BFF"
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            color: media.eqPreset === modelData.id ? "#FFFFFF" : "#C3CCDC"
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: media.applyEqPreset(modelData.id)
                                        }
                                    }
                                }
                            }

                            // 5 Vertical Gradient EQ Bands (Full-width equal columns centered symmetrically)
                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: media.eqStatusText
                                color: media.eqSupported ? Theme.success : Theme.warning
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
                                        readonly property int gainVal: media.eqBands[index] || 0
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
                                                    onPressed: (m) => media.setEqBand(index, 6 - (m.y / height) * 12)
                                                    onPositionChanged: (m) => { if (pressed) media.setEqBand(index, 6 - (m.y / height) * 12) }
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
                                text: "Sys " + (media.systemVolume >= 0 ? media.systemVolume + "%" : "N/D") +
                                      " · App " + (media.appVolume >= 0 ? media.appVolume + "%" : "N/D")
                                color: "#C3CCDC"; font.pixelSize: 10
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { Layout.preferredWidth: 50; text: "Sistema"; color: "#C3CCDC"; font.pixelSize: 10 }
                            Item {
                                Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                readonly property real sysRatio: media.systemVolume >= 0 ? (media.systemVolume / 100) : 0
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
                                    onPressed: (m) => media.setSystemVol((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) media.setSystemVol((m.x / width) * 100) }
                                }
                            }
                            Text {
                                Layout.preferredWidth: 30; horizontalAlignment: Text.AlignRight
                                text: media.systemVolume >= 0 ? (media.systemVolume + "%") : "N/D"
                                color: Theme.accentElectric; font.pixelSize: 10; font.bold: true
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text { Layout.preferredWidth: 50; elide: Text.ElideRight; text: media.activePlayer === "auto" ? "App" : media.activePlayer; color: "#C3CCDC"; font.pixelSize: 10 }
                            Item {
                                Layout.fillWidth: true; Layout.preferredHeight: 14; implicitHeight: 14
                                readonly property real appRatio: media.appVolume >= 0 ? (media.appVolume / 100) : 0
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
                                    onPressed: (m) => media.setPlayerVol((m.x / width) * 100)
                                    onPositionChanged: (m) => { if (pressed) media.setPlayerVol((m.x / width) * 100) }
                                }
                            }
                            Text {
                                Layout.preferredWidth: 30; horizontalAlignment: Text.AlignRight
                                text: media.appVolume >= 0 ? (media.appVolume + "%") : "N/D"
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
                            Text { text: "♥ " + media.likedKeys.length + "/" + Math.max(1, media.trackHistory.length); color: "#BF6BFF"; font.pixelSize: 10; font.bold: true }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 30; implicitHeight: 30; radius: 8
                                color: media.shuffleOn ? "#34BF6BFF" : "#660F1424"
                                border.width: 1; border.color: media.shuffleOn ? "#88BF6BFF" : "#402E9BFF"
                                Text { anchors.centerIn: parent; text: "Aleatorio"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.toggleShuffle() }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 30; implicitHeight: 30; radius: 8
                                color: media.loopMode === "Playlist" ? "#34BF6BFF" : "#660F1424"
                                border.width: 1; border.color: media.loopMode === "Playlist" ? "#88BF6BFF" : "#402E9BFF"
                                Text { anchors.centerIn: parent; text: "Lista"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.setLoop("Playlist") }
                            }
                            Rectangle {
                                Layout.fillWidth: true; Layout.preferredHeight: 30; implicitHeight: 30; radius: 8
                                color: media.loopMode === "Track" ? "#34BF6BFF" : "#660F1424"
                                border.width: 1; border.color: media.loopMode === "Track" ? "#88BF6BFF" : "#402E9BFF"
                                Text { anchors.centerIn: parent; text: "Pista"; color: "#FFFFFF"; font.pixelSize: 10; font.bold: true }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.setLoop("Track") }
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
                                text: media.sinkStatusMsg.length > 0
                                    ? media.sinkStatusMsg
                                    : (media.audioSink === "bluetooth" ? "Bluetooth" : (media.audioSink === "hdmi" ? "Salida HDMI" : "Altavoces"))
                                color: media.sinkStatusMsg.length > 0 ? "#FFCE3A" : "#FFFFFF"
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Rectangle {
                                width: 62; height: 20; radius: 6
                                color: "#660F1424"
                                border.width: 1; border.color: "#28FFFFFF"
                                Text { anchors.centerIn: parent; text: "Abrir ↗"; color: "#F4F7FB"; font.pixelSize: 10 }
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: media.openActiveApp() }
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
                                    color: media.audioSink === modelData.id ? "#30BF6BFF" : "#660F1424"
                                    border.width: 1
                                    border.color: media.audioSink === modelData.id ? "#77BF6BFF" : "#402E9BFF"
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: media.audioSink === modelData.id ? "#FFFFFF" : "#C3CCDC"
                                        font.pixelSize: 10
                                        font.bold: true
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: media.switchSink(modelData.id)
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
