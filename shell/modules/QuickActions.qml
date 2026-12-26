import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../theme"
import "../core"

Rectangle {
    id: root

    implicitWidth: 320
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)
    color: Tokens.bgSurface
    radius: Tokens.radiusMd
    border.width: Tokens.borderWidth
    border.color: Tokens.borderSubtle

    // Toggle States
    property bool wifiOn: true
    property bool btOn: false
    property bool muted: false
    property bool nightLight: false
    property bool perfMode: false

    // Helper runner for system toggles
    Process {
        id: cmdRunner
    }

    function runCmd(args) {
        cmdRunner.command = args
        cmdRunner.running = true
    }

    // Compact Engineered Toggle Tile
    component ActionTile: Rectangle {
        property string code: ""
        property string label: ""
        property bool active: false
        property bool danger: false
        signal triggered()

        Layout.fillWidth: true
        height: 34
        radius: Tokens.radiusSm
        color: active ? Tokens.bgElevated : (tileArea.containsMouse ? Tokens.bgElevated : "transparent")
        border.width: Tokens.borderWidth
        border.color: active ? (danger ? Tokens.statusWarn : Tokens.accent) : Tokens.borderSubtle

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Tokens.spaceSm
                rightMargin: Tokens.spaceSm
            }
            spacing: Tokens.spaceSm

            Rectangle {
                width: 6
                height: 6
                radius: 3
                color: active ? (danger ? Tokens.statusWarn : Tokens.accent) : Tokens.textMuted
            }

            Text {
                text: label
                color: active ? Tokens.textPrimary : Tokens.textSecondary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: active
            }

            Item { Layout.fillWidth: true }

            Text {
                text: code
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }

        MouseArea {
            id: tileArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.triggered()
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
        spacing: Tokens.spaceSm

        // Header
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "QUICK ACTIONS"
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
            }

            Item { Layout.fillWidth: true }

            Text {
                text: perfMode ? "PERF" : "BALANCED"
                color: perfMode ? Tokens.statusWarn : Tokens.textSecondary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: Tokens.borderWidth
            color: Tokens.borderSubtle
        }

        // 2-Column Precision Control Grid
        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: Tokens.spaceSm
            columnSpacing: Tokens.spaceSm

            ActionTile {
                label: "WI-FI"
                code: root.wifiOn ? "ON" : "OFF"
                active: root.wifiOn
                onTriggered: {
                    root.wifiOn = !root.wifiOn
                    root.runCmd(["nmcli", "radio", "wifi", root.wifiOn ? "on" : "off"])
                }
            }

            ActionTile {
                label: "BLUETOOTH"
                code: root.btOn ? "ON" : "OFF"
                active: root.btOn
                onTriggered: {
                    root.btOn = !root.btOn
                    root.runCmd(["bluetoothctl", "power", root.btOn ? "on" : "off"])
                }
            }

            ActionTile {
                label: "AUDIO"
                code: root.muted ? "MUTE" : "LIVE"
                active: !root.muted
                onTriggered: {
                    root.muted = !root.muted
                    root.runCmd(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
                }
            }

            ActionTile {
                label: "NIGHTSHIFT"
                code: root.nightLight ? "4000K" : "6500K"
                active: root.nightLight
                onTriggered: {
                    root.nightLight = !root.nightLight
                    if (root.nightLight) root.runCmd(["hyprsunset", "-t", "4000"])
                    else root.runCmd(["pkill", "hyprsunset"])
                }
            }

            ActionTile {
                label: "PROFILE"
                code: root.perfMode ? "MAX" : "ECO"
                active: root.perfMode
                danger: true
                onTriggered: {
                    root.perfMode = !root.perfMode
                    root.runCmd(["powerprofilesctl", "set", root.perfMode ? "performance" : "power-saver"])
                }
            }

            ActionTile {
                label: "TERMINAL"
                code: "KITTY"
                active: false
                onTriggered: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf"])
                }
            }

            ActionTile {
                label: "INSTALL"
                code: "DISK"
                active: true
                danger: true
                onTriggered: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf", "-e", "/usr/local/bin/kova-install"])
                }
            }

            ActionTile {
                label: "LOCK"
                code: "SYS"
                active: true
                danger: true
                onTriggered: {
                    KovaState.drawerOpen = false
                    KovaState.locked = true
                }
            }
        }
    }
}
