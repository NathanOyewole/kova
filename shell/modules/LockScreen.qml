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

    property string pendingResponse: ""
    property PamContext pam: PamContext {
        id: pam
        config: "quickshell"

        onCompleted: result => {
            sessionLock.pendingResponse = ""
            if (result === PamResult.Success) {
                passField.text = ""
                lockSurface.errorMsg = ""
                KovaState.locked = false
            } else {
                passField.text = ""
                const wasPending = sessionLock.pendingResponse
                lockSurface.errorMsg = result === PamResult.MaxTries
                                     ? "TOO MANY ATTEMPTS" : "AUTHENTICATION FAILED"
                shakeAnim.restart()
                // Preserve queued password for retry attempt
                if (sessionLock.locked && wasPending.length > 0) {
                    sessionLock.pendingResponse = wasPending
                } else if (sessionLock.locked) {
                    pam.start()
                }
            }
        }

        onError: error => {
            console.warn("PAM error:", error)
            sessionLock.pendingResponse = ""
            passField.text = ""
            lockSurface.errorMsg = "AUTH ERROR"
            shakeAnim.restart()
            // Attempt recovery: restart PAM if still locked
            if (sessionLock.locked) {
                Qt.callLater(() => {
                    if (sessionLock.locked && !pam.active) {
                        pam.start()
                    }
                })
            }
        }

        onResponseRequiredChanged: {
            if (pam.responseRequired && sessionLock.pendingResponse.length > 0) {
                const response = sessionLock.pendingResponse
                sessionLock.pendingResponse = ""
                pam.respond(response)
            }
        }
    }

    onLockedChanged: {
        if (locked) {
            passField.text = ""
            lockSurface.errorMsg = ""
            pendingResponse = ""
            Qt.callLater(function() {
                if (!sessionLock.locked)
                    return
                passField.focusEditor()
                if (!pam.active)
                    pam.start()
            })
        } else {
            pendingResponse = ""
            if (pam.active)
                pam.abort()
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
            color: Tokens.liveBgBase

            BrandBackdrop {}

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
                        color: Tokens.liveTextSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: true
                        font.letterSpacing: 0.5
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: KovaState.telemetryReady
                          ? "MEM " + KovaState.memUsed.toFixed(1) + "/" + KovaState.memTotal.toFixed(0) + "G  ·  CPU " + KovaState.cpuUsage + "%  ·  UP " + KovaState.uptime
                          : "TELEMETRY WAITING"
                    color: Tokens.liveTextMuted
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
                    color: Tokens.liveTextPrimary
                    font.family: Tokens.fontSans
                    font.pixelSize: 88
                    font.weight: Font.DemiBold
                    font.letterSpacing: -2
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(lockSurface.now, "dddd / MMMM dd, yyyy").toUpperCase()
                    color: Tokens.liveTextSecondary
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
                                    color: Tokens.liveTextMuted
                                    font.family: Tokens.fontMono
                                    font.pixelSize: Tokens.textXs
                                    font.bold: true
                                    font.letterSpacing: 0.5
                                }

                                Item { Layout.fillWidth: true }

                                Text {
                                    text: "USER // " + (Quickshell.env("USER") || "KOVA").toUpperCase()
                                    color: Tokens.liveTextMuted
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
                                placeholderText: (pam.active && !pam.responseRequired)
                                                 ? "VERIFYING..." : "ENTER PASSWORD"
                                invalid: lockSurface.errorMsg !== ""
                                onEdited: if (lockSurface.errorMsg !== "") lockSurface.errorMsg = ""
                                onAccepted: {
                                    if (passField.text.length === 0)
                                        return
                                    lockSurface.errorMsg = ""
                                    if (!pam.active) {
                                        sessionLock.pendingResponse = passField.text
                                        passField.text = ""
                                        pam.start()
                                    } else if (pam.responseRequired) {
                                        const response = passField.text
                                        passField.text = ""
                                        pam.respond(response)
                                    } else {
                                        sessionLock.pendingResponse = passField.text
                                        passField.text = ""
                                    }
                                }
                            }

                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.topMargin: Tokens.spaceXs
                                text: lockSurface.errorMsg !== "" ? lockSurface.errorMsg : "TYPE PASSWORD + PRESS ENTER"
                                color: lockSurface.errorMsg !== "" ? Tokens.statusCrit : Tokens.liveTextMuted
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
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.letterSpacing: 0.8
            }
        }

        Component.onCompleted: {
            if (KovaState.locked) {
                passField.focusEditor()
                if (!pam.active)
                    pam.start()
            }
        }
    }
}
