import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../theme"
import "../core"

WlSessionLock {
  id: sessionLock
  locked: KovaState.locked

  PamContent {
    id: pam
    config: "login"

    onCompleted: result => {
      if (result === PamResult.Success) {
        passInput.text = ""
        lockSurface.errorMsg = ""
        KovaState.locked = false
      } else {
        passInput.text = ""
        lockSurface.errorMsg = "AUTHENTICATION FAILED"
        shakeAnim.start()
      }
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

    // Deep Obsidian Backdrop
    Rectangle {
            anchors.fill: parent
            color: Tokens.bgBase

            // Subtle Corner Engineering Brackets & Top Status Strip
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
                        width: 8
                        height: 8
                        radius: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: Tokens.statusWarn
                    }
                    Text {
                        text: "KOVA // SESSION LOCKED"
                        color: Tokens.textSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: true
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

            // Centerpiece Clock & Auth Terminal
            ColumnLayout {
                id: centerStack
                anchors.centerIn: parent
                spacing: Tokens.spaceLg

                // Oversized Hero Clock
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(lockSurface.now, "HH:mm:ss")
                    color: Tokens.textPrimary
                    font.family: Tokens.fontMono
                    font.pixelSize: 72
                    font.bold: true
                }

                // Uppercase Date Readout
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(lockSurface.now, "dddd / MMMM dd, yyyy").toUpperCase()
                    color: Tokens.textSecondary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textSm
                }

                Item { height: Tokens.spaceMd }

                // Engineered Password Input Box
                Rectangle {
                    id: authBox
                    Layout.alignment: Qt.AlignHCenter
                    width: 300
                    height: 40
                    radius: Tokens.radiusMd
                    color: Tokens.bgSurface
                    border.width: Tokens.borderWidth
                    border.color: lockSurface.errorMsg !== "" ? Tokens.statusCrit : (passInput.activeFocus ? Tokens.accent : Tokens.borderSubtle)

                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: authBox; property: "x"; to: authBox.x - 8; duration: 45 }
                        NumberAnimation { target: authBox; property: "x"; to: authBox.x + 8; duration: 45 }
                        NumberAnimation { target: authBox; property: "x"; to: authBox.x - 4; duration: 45 }
                        NumberAnimation { target: authBox; property: "x"; to: authBox.x; duration: 45 }
                    }

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Tokens.spaceMd
                            rightMargin: Tokens.spaceMd
                        }
                        spacing: Tokens.spaceSm

                        Text {
                            text: ">"
                            color: Tokens.accent
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textSm
                            font.bold: true
                        }

                        TextInput {
                            id: passInput
                            Layout.fillWidth: true
                            color: Tokens.textPrimary
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textSm
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            focus: true
                            clip: true

                            Text {
                                anchors.fill: parent
                                text: pam.active ? "VERIFYING..." : "ENTER PASSWORD"
                                color: Tokens.textMuted
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                                verticalAlignment: Text.AlignVCenter
                                visible: passInput.text.length === 0
                            }

                            onTextChanged: {
                                if (lockSurface.errorMsg !== "") lockSurface.errorMsg = ""
                            }

                            Keys.onReturnPressed: {
                                if (!pam.active && text.length > 0) {
                                    pam.respond(text)
                                }
                            }
                        }
                    }

                    Component.onCompleted: {
                        passInput.forceActiveFocus()
                        pam.start()
                    }
                }

                // Error / Status Feedback Line
                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: lockSurface.errorMsg !== "" ? lockSurface.errorMsg : ("USER // " + Quickshell.env("USER").toUpperCase())
                    color: lockSurface.errorMsg !== "" ? Tokens.statusCrit : Tokens.textMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                }
            }

            // Bottom Hint Strip
            Text {
                anchors {
                    bottom: parent.bottom
                    horizontalCenter: parent.horizontalCenter
                    bottomMargin: Tokens.spaceXl
                }
                text: "TYPE PASSWORD + PRESS ENTER TO UNLOCK"
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }
    }
}
