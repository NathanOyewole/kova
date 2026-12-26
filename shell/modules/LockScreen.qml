import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../theme"
import "../core"
import "../components"

WlSessionLock {
    id: sessionLock
    locked: KovaState.locked

    property PamContext pam: PamContext {
        id: pam
        config: "login"

        onCompleted: result => {
            if (result === PamResult.Success) {
                passField.text = ""
                lockSurface.errorMsg = ""
                KovaState.locked = false
            } else {
                passField.text = ""
                lockSurface.errorMsg = "AUTHENTICATION FAILED"
                shakeAnim.restart()
                pam.start()
            }
        }

        onError: error => {
            passField.text = ""
            lockSurface.errorMsg = "AUTH ERROR"
            shakeAnim.restart()
        }
    }

    WlSessionLockSurface {
        id: lockSurface

        property string errorMsg: ""
        property date now: new Date()

        Timer {
            interval: 1000
            running: KovaState.locked
            repeat: true
            onTriggered: lockSurface.now = new Date()
        }

        Rectangle {
            anchors.fill: parent
            color: Tokens.bgBase

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#0E0E12" }
                    GradientStop { position: 0.55; color: "#09090B" }
                    GradientStop { position: 1.0; color: "#060607" }
                }
            }

            // Ambient accent orb, echoing the desktop backdrop.
            Rectangle {
                width: lockSurface.height * 0.95
                height: width
                radius: width / 2
                x: lockSurface.width - width * 0.65
                y: -height * 0.45
                color: Tokens.accent
                opacity: 0.035
                antialiasing: true
            }

            // Faint engineered grid.
            Item {
                anchors.fill: parent
                opacity: 0.55
                Repeater {
                    model: 13
                    Rectangle {
                        x: parent.width * index / 12
                        width: 1
                        height: parent.height
                        color: Tokens.borderSubtle
                        opacity: 0.14
                    }
                }
                Repeater {
                    model: 9
                    Rectangle {
                        y: parent.height * index / 8
                        width: parent.width
                        height: 1
                        color: Tokens.borderSubtle
                        opacity: 0.11
                    }
                }
            }

            // Top status strip
            RowLayout {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: Tokens.spaceXl
                }

                Row {
                    spacing: Tokens.spaceSm
                    Rectangle {
                        width: 7
                        height: 7
                        radius: 3.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: Tokens.statusWarn
                    }
                    Text {
                        text: "KOVA // SESSION LOCKED"
                        color: Tokens.textSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: true
                        font.letterSpacing: 0.5
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "MEM " + KovaState.memUsed.toFixed(1) + "/" + KovaState.memTotal.toFixed(0) + "G  ·  CPU " + KovaState.cpuUsage + "%  ·  UP " + KovaState.uptime
                    color: Tokens.textMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                }
            }

            // Centerpiece clock + auth panel
            ColumnLayout {
                id: centerStack
                anchors.centerIn: parent
                spacing: Tokens.spaceMd

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(lockSurface.now, "HH:mm")
                    color: Tokens.textPrimary
                    font.family: Tokens.fontSans
                    font.pixelSize: 88
                    font.weight: Font.DemiBold
                    font.letterSpacing: -2
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(lockSurface.now, "dddd / MMMM dd, yyyy").toUpperCase()
                    color: Tokens.textSecondary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textSm
                    font.letterSpacing: 0.8
                }

                Item { Layout.preferredHeight: Tokens.spaceSm }

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 340
                    implicitHeight: authPanel.implicitHeight

                    KovaPanel {
                        id: authPanel
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width
                        implicitHeight: authCol.implicitHeight + (Tokens.spaceLg * 2)
                        radius: 20
                        transform: Translate { id: shakeTranslate; x: 0 }

                        SequentialAnimation {
                            id: shakeAnim
                            NumberAnimation { target: shakeTranslate; property: "x"; to: -8; duration: 45 }
                            NumberAnimation { target: shakeTranslate; property: "x"; to: 8; duration: 45 }
                            NumberAnimation { target: shakeTranslate; property: "x"; to: -4; duration: 45 }
                            NumberAnimation { target: shakeTranslate; property: "x"; to: 0; duration: 45 }
                        }

                        ColumnLayout {
                            id: authCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: Tokens.spaceLg
                            }
                            spacing: Tokens.spaceSm

                            RowLayout {
                                Layout.fillWidth: true

                                Text {
                                    text: "UNLOCK SESSION"
                                    color: Tokens.textMuted
                                    font.family: Tokens.fontMono
                                    font.pixelSize: Tokens.textXs
                                    font.bold: true
                                    font.letterSpacing: 0.5
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "USER // " + (Quickshell.env("USER") || "KOVA").toUpperCase()
                                    color: Tokens.textMuted
                                    font.family: Tokens.fontMono
                                    font.pixelSize: Tokens.textXs
                                }
                            }

                            KovaField {
                                id: passField
                                Layout.fillWidth: true
                                Layout.topMargin: Tokens.spaceXs
                                Layout.preferredHeight: 44
                                Layout.maximumWidth: 300
                                Layout.alignment: Qt.AlignHCenter
                                password: true
                                placeholderText: pam.active ? "VERIFYING..." : "ENTER PASSWORD"
                                invalid: lockSurface.errorMsg !== ""
                                onEdited: if (lockSurface.errorMsg !== "") lockSurface.errorMsg = ""
                                onAccepted: {
                                    if (!pam.active && passField.text.length > 0)
                                        pam.respond(passField.text)
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.topMargin: Tokens.spaceXs
                                text: lockSurface.errorMsg !== "" ? lockSurface.errorMsg : "TYPE PASSWORD + PRESS ENTER"
                                color: lockSurface.errorMsg !== "" ? Tokens.statusCrit : Tokens.textMuted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                            }
                        }
                    }
                }
            }

            // Bottom hint strip
            Text {
                anchors {
                    bottom: parent.bottom
                    horizontalCenter: parent.horizontalCenter
                    bottomMargin: Tokens.spaceXl
                }
                text: "KOVA LINUX // SECURE SESSION"
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.letterSpacing: 0.8
            }
        }

        Component.onCompleted: {
            passField.focusEditor()
            pam.start()
        }
    }
}
