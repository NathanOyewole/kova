import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../theme"
import "../core"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    property bool wifiOn: true
    property bool btOn: false
    property bool muted: false
    property bool nightLight: false
    property bool perfMode: false

    Process {
        id: cmdRunner
    }

    function runCmd(args) {
        cmdRunner.command = args
        cmdRunner.running = true
    }

    component ToggleRow: Rectangle {
        id: row
        property string label: ""
        property string detail: ""
        property bool checked: false
        property bool warning: false
        signal toggled(bool checked)

        Layout.fillWidth: true
        implicitHeight: 42
        radius: Tokens.radiusMd
        color: rowArea.containsMouse ? Tokens.controlFill : "transparent"

        Behavior on color {
            ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 10
                rightMargin: 8
            }
            spacing: Tokens.spaceSm

            Rectangle {
                Layout.preferredWidth: 6
                Layout.preferredHeight: 6
                radius: 3
                color: row.checked ? (row.warning ? Tokens.statusWarn : Tokens.accent)
                                   : Tokens.textMuted
            }

            ColumnLayout {
                spacing: 0

                Text {
                    text: row.label
                    color: row.checked ? Tokens.textPrimary : Tokens.textSecondary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    font.weight: Font.Medium
                }

                Text {
                    text: row.detail
                    color: Tokens.textMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                }
            }

            Item { Layout.fillWidth: true }

            KovaToggle {
                checked: row.checked
                onToggled: checked => row.toggled(checked)
            }
        }

        MouseArea {
            id: rowArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            onClicked: row.toggled(!row.checked)
            z: -1
        }
    }

    ColumnLayout {
        id: contentCol
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: Tokens.spaceLg
        }
        spacing: Tokens.spaceXs

        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spaceXs

            Text {
                text: "QUICK ACTIONS"
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.perfMode ? "PERFORMANCE" : "BALANCED"
                color: root.perfMode ? Tokens.statusWarn : Tokens.accent
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spaceXs
            Layout.bottomMargin: Tokens.spaceXs
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        ToggleRow {
            label: "Wi-Fi"
            detail: root.wifiOn ? "RADIO ON" : "RADIO OFF"
            checked: root.wifiOn
            onToggled: checked => {
                root.wifiOn = checked
                root.runCmd(["nmcli", "radio", "wifi", checked ? "on" : "off"])
            }
        }

        ToggleRow {
            label: "Bluetooth"
            detail: root.btOn ? "ADAPTER ON" : "ADAPTER OFF"
            checked: root.btOn
            onToggled: checked => {
                root.btOn = checked
                root.runCmd(["bluetoothctl", "power", checked ? "on" : "off"])
            }
        }

        ToggleRow {
            label: "Audio Output"
            detail: root.muted ? "MUTED" : "LIVE"
            checked: !root.muted
            onToggled: checked => {
                root.muted = !checked
                root.runCmd(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", checked ? "0" : "1"])
            }
        }

        ToggleRow {
            label: "Night Shift"
            detail: root.nightLight ? "WARM 4000K" : "NEUTRAL 6500K"
            checked: root.nightLight
            onToggled: checked => {
                root.nightLight = checked
                if (checked)
                    root.runCmd(["hyprsunset", "-t", "4000"])
                else
                    root.runCmd(["pkill", "hyprsunset"])
            }
        }

        ToggleRow {
            label: "Power Profile"
            detail: root.perfMode ? "PERFORMANCE" : "POWER SAVER"
            checked: root.perfMode
            warning: true
            onToggled: checked => {
                root.perfMode = checked
                root.runCmd(["powerprofilesctl", "set", checked ? "performance" : "power-saver"])
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spaceSm
            Layout.bottomMargin: Tokens.spaceSm
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: Tokens.spaceSm
            columnSpacing: Tokens.spaceSm

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "TERMINAL"
                onClicked: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf"])
                }
            }

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "INSTALL"
                accent: true
                onClicked: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf", "-e", "/usr/local/bin/kova-install"])
                }
            }

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "UPDATE"
                accent: true
                onClicked: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf", "-e", "/usr/local/bin/kova", "update"])
                }
            }

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "LOCK"
                danger: true
                onClicked: {
                    KovaState.drawerOpen = false
                    KovaState.locked = true
                }
            }
        }
    }
}
