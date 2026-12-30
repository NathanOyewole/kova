import QtQuick
import QtQuick.Layouts
import Quickshell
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
    // Reserve the full bar height above tiled/maximized windows.
    exclusiveZone: 52
    exclusionMode: ExclusionMode.Normal
    color: "transparent"
    BackgroundEffect.blurRegion: barCard.blurRegion

    readonly property int activeWs: Compositor.activeWorkspace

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
                border.color: KovaState.drawerOpen ? Tokens.liveAccentGlow : "transparent"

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
                        color: Tokens.liveAccent
                    }

                    Text {
                        text: "KOVA"
                        color: Tokens.liveTextPrimary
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

            // Launcher trigger
            Rectangle {
                id: launcherButton
                Layout.preferredHeight: 24
                Layout.preferredWidth: 42
                radius: 10
                color: launcherArea.containsMouse || KovaState.launcherOpen
                       ? Tokens.controlHover : "transparent"
                border.width: Tokens.borderWidth
                border.color: KovaState.launcherOpen ? Tokens.liveAccentGlow : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                }

                Text {
                    anchors.centerIn: parent
                    text: "APPS"
                    color: KovaState.launcherOpen ? Tokens.liveAccent : Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                    font.bold: true
                }

                MouseArea {
                    id: launcherArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        KovaState.drawerOpen = false
                        KovaState.settingsOpen = false
                        KovaState.launcherOpen = !KovaState.launcherOpen
                    }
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
                        border.color: isActive ? Tokens.liveAccentGlow : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "0" + wsPill.wsId
                            color: wsPill.isActive ? Tokens.liveAccent
                                                   : wsArea.containsMouse ? Tokens.liveTextSecondary
                                                   : Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: wsPill.isActive
                        }

                        MouseArea {
                            id: wsArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Compositor.switchWorkspace(wsPill.wsId)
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
                    color: Tokens.liveAccent
                    opacity: 0.75
                }
                Text {
                    id: clockText
                    color: Tokens.liveTextPrimary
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
                    visible: KovaState.battery > 0

                    Text {
                        text: KovaState.battery <= 15 ? "!" : "▮"
                        color: KovaState.battery <= 15 ? Tokens.statusCrit : Tokens.liveAccent
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                    }

                    Text {
                        text: KovaState.battery + "%"
                        color: KovaState.battery <= 15 ? Tokens.statusCrit : Tokens.liveTextSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                    }
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    visible: KovaState.updateAvailable
                    color: Tokens.liveAccent
                }

                Rectangle {
                    id: settingsButton
                    Layout.alignment: Qt.AlignVCenter
                    width: 34
                    height: 24
                    radius: 10
                    color: settingsArea.containsMouse || KovaState.settingsOpen
                           ? Tokens.controlHover : "transparent"
                    border.width: Tokens.borderWidth
                    border.color: KovaState.settingsOpen ? Tokens.liveAccentGlow : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "SYS"
                        color: KovaState.settingsOpen ? Tokens.liveAccent : Tokens.liveTextMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: 9
                        font.bold: true
                    }

                    MouseArea {
                        id: settingsArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            KovaState.drawerOpen = false
                            KovaState.launcherOpen = false
                            KovaState.settingsOpen = !KovaState.settingsOpen
                        }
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
                            height: Math.max(2, parent.height * (KovaState.telemetryReady && KovaState.memTotal > 0 ? Math.min(1, KovaState.memUsed / KovaState.memTotal) : 0))
                            radius: 2
                            color: KovaState.telemetryReady && (KovaState.memUsed / Math.max(1, KovaState.memTotal)) > 0.8 ? Tokens.statusWarn : Tokens.liveAccent
                        }
                    }

                    Text {
                        readonly property bool highMem: KovaState.telemetryReady && (KovaState.memUsed / Math.max(1, KovaState.memTotal)) > 0.8
                        text: KovaState.telemetryReady
                              ? "MEM " + KovaState.memUsed.toFixed(1) + "/" + KovaState.memTotal.toFixed(0) + "G"
                              : "MEM --"
                        color: highMem ? Tokens.statusWarn : Tokens.liveTextSecondary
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
                            height: Math.max(2, parent.height * (KovaState.telemetryReady ? Math.min(1, KovaState.cpuUsage / 100) : 0))
                            radius: 2
                            color: Tokens.liveAccent
                        }
                    }

                    Text {
                        text: KovaState.telemetryReady ? "CPU " + KovaState.cpuUsage + "%" : "CPU --"
                        color: Tokens.liveTextSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                    }
                }
            }
        }
    }
}
