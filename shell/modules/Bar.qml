import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../theme"
import "../core"
import "../components"

PanelWindow {
    id: bar

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 52
    color: "transparent"
    BackgroundEffect.blurRegion: barCard.blurRegion

    readonly property int activeWs: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    KovaPanel {
        id: barCard
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: 8
            leftMargin: 10
            rightMargin: 10
        }
        height: 34
        radius: Tokens.radiusLg

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 6
                rightMargin: 6
            }
            spacing: Tokens.spaceSm

            // LEFT: Brand & Drawer Trigger
            Rectangle {
                id: brandButton
                Layout.preferredHeight: 24
                Layout.preferredWidth: brandRow.implicitWidth + Tokens.spaceMd
                radius: 12
                color: brandArea.containsMouse ? Tokens.controlHover
                                               : KovaState.drawerOpen ? Tokens.controlFill
                                               : "transparent"
                border.width: Tokens.borderWidth
                border.color: KovaState.drawerOpen ? Tokens.accentGlow : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                }
                Behavior on border.color {
                    ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                }

                Row {
                    id: brandRow
                    anchors.centerIn: parent
                    spacing: Tokens.spaceSm

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 3.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: Tokens.accent
                    }

                    Text {
                        text: "KOVA"
                        color: Tokens.textPrimary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: true
                        font.letterSpacing: 0.8
                    }
                }

                MouseArea {
                    id: brandArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: KovaState.drawerOpen = !KovaState.drawerOpen
                }
            }

            // Live workspace pills [01]..[05]
            Row {
                spacing: 2

                Repeater {
                    model: 5
                    Rectangle {
                        id: wsPill
                        readonly property int wsId: index + 1
                        readonly property bool isActive: bar.activeWs === wsId

                        width: 30
                        height: 24
                        radius: 10
                        color: isActive ? Tokens.controlHover
                                        : wsArea.containsMouse ? Tokens.controlFill
                                        : "transparent"
                        border.width: Tokens.borderWidth
                        border.color: isActive ? Tokens.accentGlow : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "0" + wsPill.wsId
                            color: wsPill.isActive ? Tokens.accent
                                                   : wsArea.containsMouse ? Tokens.textSecondary
                                                   : Tokens.textMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: wsPill.isActive
                        }

                        MouseArea {
                            id: wsArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("workspace " + wsPill.wsId)
                        }
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // CENTER: Precision Clock
            Row {
                spacing: Tokens.spaceSm
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 5
                    height: 5
                    radius: 2.5
                    color: Tokens.accent
                    opacity: 0.75
                }
                Text {
                    id: clockText
                    color: Tokens.textPrimary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textSm
                    font.weight: Font.Medium
                    text: Qt.formatTime(new Date(), "HH:mm:ss")

                    Timer {
                        interval: 1000
                        running: true
                        repeat: true
                        onTriggered: clockText.text = Qt.formatTime(new Date(), "HH:mm:ss")
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // RIGHT: Compact telemetry strip
            Row {
                spacing: Tokens.spaceMd

                Row {
                    spacing: 5
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4
                        height: 12
                        radius: 2
                        color: Tokens.sliderTrack
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(2, parent.height * Math.min(1, KovaState.memTotal > 0 ? KovaState.memUsed / KovaState.memTotal : 0))
                            radius: 2
                            color: (KovaState.memUsed / Math.max(1, KovaState.memTotal)) > 0.8 ? Tokens.statusWarn : Tokens.accent
                        }
                    }

                    Text {
                        readonly property bool highMem: (KovaState.memUsed / Math.max(1, KovaState.memTotal)) > 0.8
                        text: "MEM " + KovaState.memUsed.toFixed(1) + "/" + KovaState.memTotal.toFixed(0) + "G"
                        color: highMem ? Tokens.statusWarn : Tokens.textSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                    }
                }

                Row {
                    spacing: 5
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 4
                        height: 12
                        radius: 2
                        color: Tokens.sliderTrack
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(2, parent.height * Math.min(1, KovaState.cpuUsage / 100))
                            radius: 2
                            color: Tokens.accent
                        }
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
    }
}
