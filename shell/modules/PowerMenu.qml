import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../core"
import "../components"

// Session / power overlay. Lives on the overlay layer (not inside the 52px
// Bar surface) so the menu is never clipped, and asks for confirmation before
// destructive actions.
PanelWindow {
    id: root

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    color: "#66000000"
    visible: KovaState.powerMenuOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kova-power"
    WlrLayershell.keyboardFocus: KovaState.powerMenuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    property string pendingAction: ""
    property string pendingLabel: ""

    function closeMenu() {
        pendingAction = ""
        pendingLabel = ""
        KovaState.powerMenuOpen = false
    }

    function runAction(arg) {
        sessionProc.command = ["kova-session", arg]
        sessionProc.running = true
        closeMenu()
    }

    function requestAction(arg, label) {
        if (arg === "lock") {
            runAction(arg)
            return
        }
        pendingAction = arg
        pendingLabel = label
    }

    onVisibleChanged: {
        if (visible) {
            // Ask the compositor for keyboard focus so Escape works without a click.
            root.requestActivate()
        } else {
            pendingAction = ""
            pendingLabel = ""
        }
    }

    Process {
        id: sessionProc
        command: ["kova-session", "lock"]
        running: false
    }

    Shortcut {
        sequence: "Escape"
        enabled: KovaState.powerMenuOpen
        onActivated: root.closeMenu()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.closeMenu()
    }

    KovaPanel {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: 340
        implicitHeight: content.implicitHeight + (Tokens.spaceLg * 2)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => mouse.accepted = true
        }

        ColumnLayout {
            id: content
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Tokens.spaceLg
            }
            spacing: Tokens.spaceSm

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                Rectangle {
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    radius: 3.5
                    color: root.pendingAction !== "" ? Tokens.statusWarn : Tokens.liveAccent
                }

                Text {
                    Layout.fillWidth: true
                    text: root.pendingAction !== ""
                          ? ("CONFIRM " + root.pendingLabel + "?")
                          : "KOVA // SESSION"
                    color: Tokens.liveTextPrimary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.bold: true
                    font.letterSpacing: 0.6
                }

                KovaButton {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 26
                    text: "×"
                    onClicked: root.closeMenu()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.borderWidth
                color: Tokens.cardBorder
            }

            // Action menu
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.pendingAction === ""
                spacing: Tokens.spaceSm

                KovaButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    text: "LOCK"
                    glyph: "◈"
                    accent: true
                    onClicked: root.requestAction("lock", "LOCK")
                }
                KovaButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    text: "LOGOUT"
                    glyph: "⇥"
                    onClicked: root.requestAction("logout", "LOGOUT")
                }
                KovaButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    text: "SUSPEND"
                    glyph: "☾"
                    onClicked: root.requestAction("suspend", "SUSPEND")
                }
                KovaButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    text: "REBOOT"
                    glyph: "↻"
                    danger: true
                    onClicked: root.requestAction("reboot", "REBOOT")
                }
                KovaButton {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    text: "POWER OFF"
                    glyph: "⏻"
                    danger: true
                    onClicked: root.requestAction("poweroff", "POWER OFF")
                }
            }

            // Confirmation step for destructive actions
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.pendingAction !== ""
                spacing: Tokens.spaceSm

                Text {
                    Layout.fillWidth: true
                    text: root.pendingAction === "logout"
                          ? "End the current desktop session?"
                          : root.pendingAction === "suspend"
                            ? "Suspend the system to RAM?"
                            : root.pendingAction === "reboot"
                              ? "Reboot the system now?"
                              : "Power off the system now?"
                    color: Tokens.liveTextSecondary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    wrapMode: Text.WordWrap
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceSm

                    KovaButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        text: "CANCEL"
                        onClicked: {
                            root.pendingAction = ""
                            root.pendingLabel = ""
                        }
                    }

                    KovaButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        text: "CONFIRM"
                        danger: true
                        accent: false
                        onClicked: root.runAction(root.pendingAction)
                    }
                }
            }
        }
    }
}
