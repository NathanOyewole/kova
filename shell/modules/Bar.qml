import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "../theme"
import "../core"

PanelWindow {
    id: bar

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 30
    color: Tokens.bgBase

    readonly property int activeWs: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    // Subtle bottom hairline border
    Rectangle {
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }
        height: Tokens.borderWidth
        color: Tokens.borderSubtle
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Tokens.spaceMd
            rightMargin: Tokens.spaceMd
        }
        spacing: Tokens.spaceSm

        // LEFT: Brand & Drawer Trigger
        Rectangle {
            Layout.preferredHeight: 20
            Layout.preferredWidth: brandRow.implicitWidth + Tokens.spaceMd
            radius: Tokens.radiusSm
            color: KovaState.drawerOpen ? Tokens.bgElevated : "transparent"
            border.width: Tokens.borderWidth
            border.color: KovaState.drawerOpen ? Tokens.borderActive : "transparent"

            Row {
                id: brandRow
                anchors.centerIn: parent
                spacing: Tokens.spaceSm

                Rectangle {
                    width: 6
                    height: 6
                    radius: 3
                    anchors.verticalCenter: parent.verticalCenter
                    color: Tokens.accent
                }

                Text {
                    text: "KOVA"
                    color: Tokens.textPrimary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.bold: true
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: KovaState.drawerOpen = !KovaState.drawerOpen
            }
        }

        // Live Workspace Pills [01]..[05]
        Row {
            spacing: 2

            Repeater {
                model: 5
                Rectangle {
                    readonly property int wsId: index + 1
                    readonly property bool isActive: bar.activeWs === wsId

                    width: 28
                    height: 20
                    radius: Tokens.radiusSm
                    color: isActive ? Tokens.bgElevated : "transparent"
                    border.width: Tokens.borderWidth
                    border.color: isActive ? Tokens.borderActive : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "0" + wsId
                        color: isActive ? Tokens.accent : Tokens.textMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: isActive
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hyprland.dispatch("workspace " + wsId)
                    }
                }
            }
        }

        Item { Layout.fillWidth: true }

        // CENTER: Precision Clock
        Text {
            id: clockText
            color: Tokens.textPrimary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textSm
            text: Qt.formatTime(new Date(), "HH:mm:ss")

            Timer {
                interval: 1000
                running: true
                repeat: true
                onTriggered: clockText.text = Qt.formatTime(new Date(), "HH:mm:ss")
            }
        }

        Item { Layout.fillWidth: true }

        // RIGHT: 8GB RAM & CPU Telemetry Strip
        Row {
            spacing: Tokens.spaceMd

            Text {
                readonly property bool highMem: (KovaState.memUsed / KovaState.memTotal) > 0.8
                text: "MEM " + KovaState.memUsed.toFixed(1) + "/" + KovaState.memTotal.toFixed(0) + "G"
                color: highMem ? Tokens.statusWarn : Tokens.textSecondary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }

            Text {
                text: "CPU " + KovaState.cpuUsage + "%"
                color: Tokens.textSecondary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }
    }
}

