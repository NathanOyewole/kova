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
    property bool authenticating: false
    property int failedAttempts: 0
    property Timer authWatchdog: null

    property PamContext pam: PamContext {
        id: pam
        config: "quickshell"

        onCompleted: result => {
            sessionLock.authenticating = false
            sessionLock.pendingResponse = ""
            if (sessionLock.authWatchdog) {
                sessionLock.authWatchdog.stop()
                sessionLock.authWatchdog = null
            }

            if (result === PamResult.Success) {
                if (lockSurface) {
                    lockSurface.clearPassField()
                    lockSurface.errorMsg = ""
                }
                sessionLock.failedAttempts = 0
                KovaState.locked = false
            } else {
                if (lockSurface) {
                    lockSurface.clearPassField()
                }
                sessionLock.failedAttempts++

                // Determine specific error message based on PAM result
                let errMsg = "AUTHENTICATION FAILED"
                if (result === PamResult.MaxTries) {
                    errMsg = "ACCOUNT LOCKED — TRY AGAIN LATER"
                } else if (result === PamResult.AuthErr) {
                    errMsg = sessionLock.failedAttempts >= 3
                        ? "TOO MANY FAILURES — WAIT A MOMENT"
                        : "WRONG PASSWORD"
                } else if (result === PamResult.UserUnknown) {
                    errMsg = "USER UNKNOWN"
                } else if (result === PamResult.AuthInfoUnavail) {
                    errMsg = "AUTH INFO UNAVAILABLE"
                } else if (result === PamResult.SystemErr) {
                    errMsg = "SYSTEM AUTH ERROR"
                } else if (result === PamResult.BufErr || result === PamResult.ConvErr) {
                    errMsg = "AUTH COMMUNICATION ERROR"
                } else if (result === PamResult.PermDenied) {
                    errMsg = "PERMISSION DENIED"
                } else if (result === PamResult.CredInsufficient) {
                    errMsg = "INSUFFICIENT CREDENTIALS"
                }

                if (lockSurface) {
                    lockSurface.errorMsg = errMsg
                    lockSurface.shakeAnim.restart()
                }

                // Debounce: restart PAM for next attempt after brief delay
                if (sessionLock.locked) {
                    Qt.callLater(() => {
                        if (sessionLock.locked && pam && !pam.active) {
                            pam.start()
                        }
                    })
                }
            }
        }

        onError: error => {
            console.warn("PAM error:", error)
            sessionLock.authenticating = false
            sessionLock.pendingResponse = ""
            if (lockSurface) {
                lockSurface.clearPassField()
                lockSurface.errorMsg = "AUTH ERROR: " + error
                lockSurface.shakeAnim.restart()
            }

            // Attempt recovery: restart PAM if still locked
            if (sessionLock.locked) {
                Qt.callLater(() => {
                    if (sessionLock.locked && pam && !pam.active) {
                        pam.start()
                    }
                })
            }
        }

        onResponseRequiredChanged: {
            if (pam && pam.responseRequired && sessionLock.pendingResponse.length > 0) {
                const response = sessionLock.pendingResponse
                sessionLock.pendingResponse = ""
                pam.respond(response)
            }
        }
    }

    onLockedChanged: {
        if (locked) {
            if (lockSurface) {
                lockSurface.clearPassField()
                lockSurface.errorMsg = ""
            }
            pendingResponse = ""
            failedAttempts = 0
            authenticating = false

            Qt.callLater(function() {
                if (!sessionLock.locked)
                    return
                // Force focus on password field when lock screen appears
                if (lockSurface) {
                    lockSurface.focusPassField()
                }
                if (pam && !pam.active)
                    pam.start()
            })
        } else {
            pendingResponse = ""
            authenticating = false
            failedAttempts = 0
            if (authWatchdog) {
                authWatchdog.stop()
                authWatchdog = null
            }
            if (pam && pam.active)
                pam.abort()
        }
    }

    // Start authentication watchdog (5s timeout)
    function startAuthWatchdog() {
        if (authWatchdog) {
            authWatchdog.stop()
            authWatchdog = null
        }
        authWatchdog = Qt.createQmlObject('import QtQuick; Timer { interval: 5000; running: true; repeat: false; onTriggered: { if (sessionLock.authenticating) { sessionLock.authenticating = false; if (lockSurface) { lockSurface.errorMsg = "AUTH TIMEOUT — TRY AGAIN"; lockSurface.shakeAnim.restart(); } if (pam && pam.active) pam.abort(); Qt.callLater(() => { if (sessionLock.locked && pam && !pam.active) pam.start(); }) } } }', sessionLock)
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

        function clearPassField() {
            if (passField) {
                passField.text = ""
            }
        }

        function focusPassField() {
            if (passField) {
                passField.focusEditor()
            }
        }

        function shakeAnim() {
            return shakeAnimInternal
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
                            id: shakeAnimInternal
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
                                placeholderText: (pam && pam.active && !pam.responseRequired)
                                                 ? "VERIFYING..." : "ENTER PASSWORD"
                                invalid: lockSurface.errorMsg !== ""
                                onEdited: if (lockSurface.errorMsg !== "") lockSurface.errorMsg = ""
                                onAccepted: {
                                    if (passField.text.length === 0)
                                        return

                                    // DEBOUNCE: Prevent rapid Enter submissions
                                    if (sessionLock.authenticating) {
                                        return
                                    }

                                    lockSurface.errorMsg = ""
                                    sessionLock.authenticating = true
                                    sessionLock.startAuthWatchdog()

                                    if (!pam || !pam.active) {
                                        sessionLock.pendingResponse = passField.text
                                        passField.text = ""
                                        if (pam) pam.start()
                                    } else if (pam && pam.responseRequired) {
                                        const response = passField.text
                                        passField.text = ""
                                        pam.respond(response)
                                    } else {
                                        sessionLock.pendingResponse = passField.text
                                        passField.text = ""
                                    }
                                }

                                // Force focus on any key press when field is visible
                                Keys.onPressed: {
                                    if (!passField.focus) {
                                        passField.focusEditor()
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
                if (pam && !pam.active)
                    pam.start()
            }
        }

        // Ensure focus on any key press anywhere on lock surface
        Keys.onPressed: {
            if (passField && !passField.focus) {
                passField.focusEditor()
            }
        }
    }
}