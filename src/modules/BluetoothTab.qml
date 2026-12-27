import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../../resources/themes"
import "../components"
import "../services"

Item {
    id: root

    // Estado visual de la pestaña; el estado/acciones de sistema viven en bt.
    property string expandedMac: ""
    property string searchTerm: ""
    property var filteredAvailable: []
    property double lastInputMs: 0

    function markInput() {
        root.lastInputMs = Date.now()
    }

    function applyFilter() {
        var q = (root.searchTerm || "").trim().toLowerCase()
        if (!q) {
            root.filteredAvailable = bt.availableDevices
            return
        }
        var out = []
        for (var i = 0; i < bt.availableDevices.length; i++) {
            var d = bt.availableDevices[i]
            if (d.name.toLowerCase().indexOf(q) >= 0 || d.mac.toLowerCase().indexOf(q) >= 0) {
                out.push(d)
            }
        }
        root.filteredAvailable = out
    }

    BluetoothService {
        id: bt
        active: root.visible
        lastInputMs: root.lastInputMs
        onInputMarked: root.markInput()
    }

    // El parseo del servicio actualiza availableDevices; el filtro es de la
    // pestaña (searchTerm), así que se reaplica aquí sin duplicar estado.
    Connections {
        target: bt
        function onAvailableDevicesChanged() { root.applyFilter() }
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        clip: true
        color: "transparent"
        border.width: 0

        Image {
            anchors.fill: parent
            source: Theme.bgBluetooth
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

        RowLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 11

            // LEFT PANEL: Power Ring + Title + Discoverable + Active Primary + Actions
            GlassPanel {
                Layout.preferredWidth: 274
                Layout.minimumWidth: 274
                Layout.maximumWidth: 274
                Layout.fillHeight: true
                cornerRadius: 18
                surfaceOpacity: Theme.glassCardOpacity
                borderAccent: Theme.accentBlue
                borderOpacity: 0.38

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 13
                    spacing: 8

                    // Power Ring + Status Header
                    // OJO: un ColumnLayout anidado NO se estira a todo el
                    // ancho con Layout.fillWidth (queda con su ancho de
                    // contenido, 174px = la píldora, pegado a la izquierda;
                    // comprobado con runtime Qt y en el Plasma de Josué).
                    // Por eso se centra el bloque entero con AlignHCenter:
                    // anillo, título, estado y píldora ya se centran dentro
                    // de él, así que todo queda en el centro de la tarjeta.
                    // fillHeight:false porque un layout anidado lo trae en
                    // true por defecto y competiría con el espaciador.
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 5

                        Rectangle {
                            // Centrado dentro del bloque de cabecera (que a su
                            // vez va centrado en la tarjeta, ver arriba).
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: false
                            Layout.preferredWidth: 84
                            Layout.preferredHeight: 84
                            width: 84; height: 84; radius: 42
                            color: bt.powered ? "#8C0F1424" : "#800F1424"
                            border.width: 1
                            border.color: bt.powered ? "#44FFFFFF" : "#452E9BFF"

                            Canvas {
                                anchors.fill: parent
                                visible: bt.powered
                                Component.onCompleted: requestPaint()
                                onPaint: {
                                    var ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.lineWidth = 3.8
                                    ctx.lineCap = "round"
                                    var grad = ctx.createLinearGradient(0, 0, width, height)
                                    grad.addColorStop(0, "#BF6BFF")
                                    grad.addColorStop(1, "#BF6BFF")
                                    ctx.beginPath()
                                    ctx.arc(width / 2, height / 2, 37, -Math.PI * 0.72, Math.PI * 0.35)
                                    ctx.strokeStyle = grad
                                    ctx.stroke()
                                }
                            }

                            BtDeviceIcon {
                                anchors.centerIn: parent
                                kind: "bluetooth"
                                iconSize: 34
                                iconColor: bt.powered ? Theme.accentBlue : "#8B96AC"
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bt.togglePower()
                            }
                        }

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: "Bluetooth"
                            color: "#F4F7FB"
                            font.pixelSize: 20
                            font.bold: true
                        }

                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6
                            Rectangle {
                                width: 8; height: 8; radius: 4
                                anchors.verticalCenter: parent.verticalCenter
                                color: bt.powered ? "#2EE6A8" : "#BF6BFF"
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: bt.powered
                                    ? (bt.connectedCount > 0 ? (bt.connectedCount + " conectado" + (bt.connectedCount > 1 ? "s" : "")) : "Activado")
                                    : "Desactivado"
                                color: bt.powered ? "#2EE6A8" : "#C3CCDC"
                                font.pixelSize: 12
                                font.bold: true
                            }
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.fillWidth: false
                            Layout.preferredWidth: 174
                            Layout.preferredHeight: 28
                            Layout.topMargin: 2
                            width: 174; height: 28; radius: 14
                            opacity: bt.powered ? 1.0 : 0.45
                            color: (bt.discoverable && bt.powered) ? "#24BF6BFF" : "#660F1424"
                            border.width: 1
                            border.color: (bt.discoverable && bt.powered) ? "#77BF6BFF" : "#4D2E9BFF"
                            Text {
                                anchors.centerIn: parent
                                text: (bt.discoverable && bt.powered) ? "Equipo visible (2m)" : "Hacer equipo visible"
                                color: (bt.discoverable && bt.powered) ? "#BF6BFF" : "#C3CCDC"
                                font.pixelSize: 11
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: bt.powered ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: bt.toggleDiscoverable()
                            }
                        }
                    }

                    // Active Primary Device Card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 68
                        implicitHeight: 68
                        radius: 14
                        color: "#7A0F1424"
                        border.width: 1
                        border.color: bt.primaryMac.length > 0 ? "#66BF6BFF" : "#402E9BFF"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 11
                            anchors.rightMargin: 11
                            spacing: 10

                            Rectangle {
                                width: 34; height: 34; radius: 10
                                color: bt.primaryMac.length > 0 ? "#24BF6BFF" : "#22BF6BFF"
                                border.width: 1
                                border.color: bt.primaryMac.length > 0 ? "#55BF6BFF" : "#33FFFFFF"
                                BtDeviceIcon {
                                    anchors.centerIn: parent
                                    kind: bt.primaryMac.length > 0 ? bt.primaryKind : "headphones"
                                    iconSize: 18
                                    iconColor: bt.primaryMac.length > 0 ? Theme.accentBlue : "#C3CCDC"
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: "Principal activo:"
                                    color: "#C3CCDC"
                                    font.pixelSize: 10
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: bt.primaryName
                                    color: "#F4F7FB"
                                    font.pixelSize: 13
                                    font.bold: true
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: bt.primaryMac.length > 0 ? "Conectado · Multipunto" : "Multipunto listo"
                                    color: bt.primaryMac.length > 0 ? Theme.accent : "#8B96AC"
                                    font.pixelSize: 10
                                }
                            }

                            // Battery indicator when reported
                            Column {
                                visible: bt.primaryBattery >= 0 && bt.primaryMac.length > 0
                                spacing: 2
                                Layout.alignment: Qt.AlignVCenter
                                Rectangle {
                                    width: 30; height: 13; radius: 3
                                    color: "transparent"
                                    border.width: 1; border.color: "#2EE6A8"
                                    Rectangle {
                                        anchors.left: parent.left
                                        anchors.top: parent.top
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 2
                                        width: Math.max(2, (parent.width - 4) * Math.max(0, Math.min(100, bt.primaryBattery)) / 100.0)
                                        radius: 1
                                        color: "#2EE6A8"
                                    }
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: bt.primaryBattery + "%"
                                    color: "#F4F7FB"
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                        }
                    }

                    Item { Layout.fillHeight: true }

                    // Primary Action Button
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        implicitHeight: 36
                        radius: 11
                        border.width: 1
                        border.color: "#38FFFFFF"
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "#BF6BFF" }
                            GradientStop { position: 1.0; color: "#00E5FF" }
                        }
                        Text {
                            anchors.centerIn: parent
                            text: bt.primaryMac.length > 0
                                ? ("Desconectar " + bt.primaryName.split(" ")[0])
                                : (bt.powered ? "Apagar Bluetooth" : "Encender Bluetooth")
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (bt.primaryMac.length > 0) bt.disconnectDevice(bt.primaryMac)
                                else bt.togglePower()
                            }
                        }
                    }

                    // Scan Button
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        implicitHeight: 36
                        radius: 11
                        opacity: bt.powered ? 1.0 : 0.48
                        color: "#770F1424"
                        border.width: 1
                        border.color: "#4D2E9BFF"
                        Text {
                            anchors.centerIn: parent
                            text: bt.scanning ? "Buscando…" : "Buscar dispositivos"
                            color: "#F4F7FB"
                            font.pixelSize: 12
                            font.bold: true
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: bt.powered ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: bt.startScan()
                        }
                    }

                    Text {
                        visible: bt.statusMsg.length > 0
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: bt.statusMsg
                        color: Theme.accent
                        font.pixelSize: 10
                    }
                }
            }

            // RIGHT COLUMN: Dispositivos emparejados + Disponibles
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 10

                // Top Card: Dispositivos emparejados
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    cornerRadius: 18
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 7

                            IconImage { source: Quickshell.iconPath("emblem-symbolic-link"); implicitSize: 15 }
                            Text {
                                text: "Dispositivos emparejados"
                                color: "#F4F7FB"
                                font.pixelSize: 13
                                font.bold: true
                            }
                            Rectangle {
                                width: pairedBadgeTxt.implicitWidth + 12
                                height: 19
                                radius: 6
                                color: Qt.rgba(1, 1, 1, 0.10)
                                border.width: 1
                                border.color: Qt.rgba(0.18, 0.61, 1.00, 0.45)
                                Text {
                                    id: pairedBadgeTxt
                                    anchors.centerIn: parent
                                    text: bt.connectedCount + "/" + bt.pairedDevices.length
                                    color: Theme.accentElectric
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                            }
                            Item { Layout.fillWidth: true }
                            Rectangle {
                                width: 82; height: 22; radius: 7
                                color: manageMa.containsMouse ? Qt.rgba(0.75, 0.42, 1.00, 0.16) : "transparent"
                                Text {
                                    anchors.centerIn: parent
                                    text: "Gestionar ›"
                                    color: Theme.accentBlue
                                    font.pixelSize: 11
                                    font.bold: true
                                }
                                MouseArea {
                                    id: manageMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: bt.openBtSettings()
                                }
                            }
                        }

                        // Empty state when no paired devices
                        Item {
                            visible: bt.pairedDevices.length === 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Text {
                                anchors.centerIn: parent
                                text: "No hay dispositivos emparejados"
                                color: "#C3CCDC"
                                font.pixelSize: 12
                            }
                        }

                        ListView {
                            visible: bt.pairedDevices.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 6
                            model: bt.pairedDevices
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool expanded: root.expandedMac === modelData.mac
                                readonly property bool isConn: bt.powered && modelData.connected
                                width: ListView.view ? ListView.view.width : 0
                                height: expanded ? 104 : 52
                                radius: 13
                                color: isConn ? "#24BF6BFF" : "#660F1424"
                                border.width: 1
                                border.color: isConn ? "#66BF6BFF" : "#382E9BFF"

                                ColumnLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8

                                        // Device-specific identifying icon!
                                        BtDeviceIcon {
                                            kind: modelData.kind || "bluetooth"
                                            iconSize: 20
                                            iconColor: isConn ? Theme.accent : "#C3CCDC"
                                            Layout.alignment: Qt.AlignVCenter
                                        }

                                        Rectangle {
                                            width: 7; height: 7; radius: 4
                                            Layout.alignment: Qt.AlignVCenter
                                            color: isConn ? "#2EE6A8" : "#BF6BFF"
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 5
                                                Text {
                                                    Layout.maximumWidth: 260
                                                    elide: Text.ElideRight
                                                    text: modelData.name
                                                    color: "#F4F7FB"
                                                    font.pixelSize: 12
                                                    font.bold: true
                                                }
                                                Rectangle {
                                                    visible: modelData.trusted
                                                    width: 16; height: 16; radius: 5
                                                    color: Qt.rgba(0.18, 0.90, 0.66, 0.16)
                                                    border.width: 1; border.color: Qt.rgba(0.18, 0.90, 0.66, 0.55)
                                                    Text { anchors.centerIn: parent; text: "✓"; color: "#2EE6A8"; font.pixelSize: 9; font.bold: true }
                                                }
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                elide: Text.ElideRight
                                                text: (isConn ? "Conectado" : "Emparejado") +
                                                      (modelData.battery >= 0 ? " · " + modelData.battery + "%" : "") +
                                                      (modelData.trusted ? " · Confiable" : "")
                                                color: isConn ? "#BF6BFF" : "#C3CCDC"
                                                font.pixelSize: 10
                                            }
                                        }

                                        // Connect / Disconnect circular button
                                        Rectangle {
                                            width: 30; height: 30; radius: 15
                                            Layout.alignment: Qt.AlignVCenter
                                            opacity: bt.powered ? 1.0 : 0.45
                                            color: isConn ? "#28BF6BFF" : "#770F1424"
                                            border.width: 1
                                            border.color: isConn ? "#77BF6BFF" : "#4D2E9BFF"
                                            Canvas {
                                                anchors.centerIn: parent
                                                width: 13; height: 13
                                                property bool conn: isConn
                                                onConnChanged: requestPaint()
                                                Component.onCompleted: requestPaint()
                                                onPaint: {
                                                    var ctx = getContext("2d")
                                                    ctx.clearRect(0, 0, width, height)
                                                    ctx.fillStyle = conn ? "#BF6BFF" : "#F4F7FB"
                                                    if (conn) {
                                                        // Pause/Disconnect bars or check
                                                        ctx.fillRect(3, 2, 2.5, 9)
                                                        ctx.fillRect(7.5, 2, 2.5, 9)
                                                    } else {
                                                        ctx.beginPath()
                                                        ctx.moveTo(3, 1.5); ctx.lineTo(11, 6.5); ctx.lineTo(3, 11.5); ctx.closePath()
                                                        ctx.fill()
                                                    }
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: bt.powered ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: {
                                                    if (!bt.powered) return
                                                    if (isConn) bt.disconnectDevice(modelData.mac)
                                                    else bt.connectDevice(modelData.mac)
                                                }
                                            }
                                        }

                                        // Options gear circular button
                                        Rectangle {
                                            width: 30; height: 30; radius: 15
                                            Layout.alignment: Qt.AlignVCenter
                                            color: expanded ? "#28BF6BFF" : "#770F1424"
                                            border.width: 1
                                            border.color: expanded ? "#77BF6BFF" : "#4D2E9BFF"
                                            IconImage {
                                                anchors.centerIn: parent
                                                source: Quickshell.iconPath("preferences-system")
                                                implicitSize: 14
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.expandedMac = (root.expandedMac === modelData.mac ? "" : modelData.mac)
                                            }
                                        }
                                    }

                                    // Expanded Options Row
                                    RowLayout {
                                        visible: expanded
                                        Layout.fillWidth: true
                                        spacing: 6
                                        Text { Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight; text: modelData.mac; color: "#8B96AC"; font.pixelSize: 10 }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            width: 60; height: 24; radius: 7
                                            color: Theme.bgDeep; border.width: 1; border.color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "A2DP HD"; color: Theme.accent; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bt.setAudioProfile(modelData.mac, "a2dp") }
                                        }
                                        Rectangle {
                                            width: 58; height: 24; radius: 7
                                            color: Theme.bgDeep; border.width: 1; border.color: Theme.accent
                                            Text { anchors.centerIn: parent; text: "HFP Mic"; color: Theme.textPrimary; font.pixelSize: 10 }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bt.setAudioProfile(modelData.mac, "hfp") }
                                        }
                                        Rectangle {
                                            width: 64; height: 24; radius: 7
                                            color: Theme.bgDeep; border.width: 1; border.color: Theme.success
                                            Text { anchors.centerIn: parent; text: modelData.trusted ? "Confiable" : "Confiar"; color: Theme.success; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bt.toggleTrust(modelData.mac, modelData.trusted) }
                                        }
                                        Rectangle {
                                            width: 54; height: 24; radius: 7
                                            color: Qt.rgba(Theme.danger.r, Theme.danger.g, Theme.danger.b, 0.25)
                                            border.width: 1; border.color: Theme.danger
                                            Text { anchors.centerIn: parent; text: "Olvidar"; color: "#FF4D7E"; font.pixelSize: 10; font.bold: true }
                                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { root.expandedMac = ""; bt.forgetDevice(modelData.mac) } }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Bottom Card: Disponibles (with search filter + Actualizar button)
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.minimumHeight: 176
                    Layout.preferredHeight: 176
                    Layout.maximumHeight: 176
                    cornerRadius: 18
                    surfaceOpacity: Theme.glassCardOpacity
                    borderAccent: Theme.accentBlue
                    borderOpacity: 0.38

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 11
                        spacing: 7

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 7

                            IconImage { source: Quickshell.iconPath("network-wireless"); implicitSize: 14 }
                            Text {
                                text: "Disponibles"
                                color: "#F4F7FB"
                                font.pixelSize: 13
                                font.bold: true
                            }

                            // Filter input
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 24
                                implicitHeight: 24
                                radius: 7
                                color: Qt.rgba(0.035, 0.043, 0.078, 0.88)
                                border.width: 1
                                border.color: filterInput.activeFocus ? Theme.accent : Qt.rgba(1, 1, 1, 0.16)

                                TextInput {
                                    id: filterInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: "#FFFFFF"
                                    font.pixelSize: 11
                                    text: root.searchTerm
                                    onTextChanged: {
                                        root.searchTerm = text
                                        root.applyFilter()
                                    }
                                }
                                Text {
                                    visible: root.searchTerm.length === 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.left: parent.left
                                    anchors.leftMargin: 8
                                    text: "Filtrar…"
                                    color: "#8B96AC"
                                    font.pixelSize: 11
                                }
                            }

                            Rectangle {
                                width: 82; height: 24; radius: 7
                                opacity: bt.powered ? 1.0 : 0.45
                                color: refreshBtMa.containsMouse ? Qt.rgba(0.75, 0.42, 1.00, 0.16) : "#660F1424"
                                border.width: 1; border.color: Qt.rgba(0.75, 0.42, 1.00, 0.55)
                                Text {
                                    anchors.centerIn: parent
                                    text: bt.scanning ? "Buscando…" : "↻ Actualizar"
                                    color: Theme.accentBlue
                                    font.pixelSize: 10
                                    font.bold: true
                                }
                                MouseArea {
                                    id: refreshBtMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: bt.powered ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: bt.startScan()
                                }
                            }
                        }

                        // Empty state when disabled or no matches
                        Item {
                            visible: !bt.powered || root.filteredAvailable.length === 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Text {
                                anchors.centerIn: parent
                                text: !bt.powered
                                    ? "Activa el Bluetooth para buscar"
                                    : (bt.scanning ? "Buscando dispositivos cercanos…" : "Sin dispositivos disponibles · Pulsa Actualizar")
                                color: "#C3CCDC"
                                font.pixelSize: 12
                            }
                        }

                        ListView {
                            visible: bt.powered && root.filteredAvailable.length > 0
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            spacing: 5
                            model: root.filteredAvailable
                            delegate: Rectangle {
                                required property var modelData
                                width: ListView.view ? ListView.view.width : 0
                                height: 42
                                radius: 12
                                color: "#660F1424"
                                border.width: 1
                                border.color: "#382E9BFF"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    BtDeviceIcon {
                                        kind: modelData.kind || "bluetooth"
                                        iconSize: 18
                                        iconColor: "#C3CCDC"
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.name
                                            color: "#F4F7FB"
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: (modelData.rssi && modelData.rssi.length > 0 ? (modelData.rssi + " dBm · ") : "") + modelData.mac
                                            color: "#8B96AC"
                                            font.pixelSize: 10
                                        }
                                    }

                                    Rectangle {
                                        width: 78; height: 27; radius: 9
                                        border.width: 1; border.color: "#38FFFFFF"
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "#BF6BFF" }
                                            GradientStop { position: 1.0; color: "#00E5FF" }
                                        }
                                        Text { anchors.centerIn: parent; text: "Conectar"; color: "#FFFFFF"; font.pixelSize: 11; font.bold: true }
                                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: bt.connectDevice(modelData.mac) }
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
