import QtQuick
import QtQuick.Controls
import "../services"

Item {
    id: root
    implicitHeight: 40

    property bool menuOpen: false

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: "#30161C30"
        border.color: "#662E9BFF"

        // Texto de marca a la derecha (fijo)
        Text {
            text: "MINATO • CONTROL CENTER"
            color: "#8B96AC"
            font.pixelSize: 10
            font.letterSpacing: 1
            anchors.right: parent.right
            anchors.rightMargin: 15
            anchors.verticalCenter: parent.verticalCenter
        }

        // Botones CENTRADOS
        Row {
            anchors.centerIn: parent
            spacing: 40

            // Reposo
            Item {
                width: 90
                height: 30
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: "🌙"; font.pixelSize: 16; color: "#BF6BFF"; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Reposo"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: session.suspend()
                }
            }

            // Reiniciar
            Item {
                width: 90
                height: 30
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: "⟳"; font.pixelSize: 16; color: "#BF6BFF"; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Reiniciar"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: session.reboot()
                }
            }

            // Apagar
            Item {
                width: 90
                height: 30
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: "⏻"; font.pixelSize: 16; color: "#BF6BFF"; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: 1 }
                    Text { text: "Apagar"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: session.poweroff()
                }
            }

            // Menú Sesión
            Item {
                width: 90
                height: 30
                Row {
                    anchors.centerIn: parent
                    spacing: 8
                    Text { text: "➜"; font.pixelSize: 16; color: "#BF6BFF"; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "Sesión"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "▾"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.menuOpen = !root.menuOpen
                }

                // Menú desplegable
                Rectangle {
                    visible: root.menuOpen
                    width: 160
                    height: 110
                    radius: 12
                    color: "#EE090B14"
                    border.color: "#662E9BFF"
                    anchors.bottom: parent.top
                    anchors.bottomMargin: 10
                    anchors.horizontalCenter: parent.horizontalCenter

                    Column {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 4

                        // Bloquear
                        Item {
                            width: parent.width
                            height: 30
                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                Text { text: "🔒"; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Bloquear"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.menuOpen = false
                                    session.lock()
                                }
                            }
                        }

                        // Cerrar sesión
                        Item {
                            width: parent.width
                            height: 30
                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                Text { text: "➜"; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Cerrar sesión"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.menuOpen = false
                                    session.logout()
                                }
                            }
                        }

                        // Cambiar usuario
                        Item {
                            width: parent.width
                            height: 30
                            Row {
                                anchors.centerIn: parent
                                spacing: 8
                                Text { text: "👤"; font.pixelSize: 14; anchors.verticalCenter: parent.verticalCenter }
                                Text { text: "Cambiar usuario"; color: "#F4F7FB"; font.pixelSize: 12; anchors.verticalCenter: parent.verticalCenter }
                            }
                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    root.menuOpen = false
                                    session.switchUser()
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Acciones de sesión en SessionService (mismos comandos literales
    // que tenía esta barra; sin lectura de preferencias).
    SessionService {
        id: session
    }
}
