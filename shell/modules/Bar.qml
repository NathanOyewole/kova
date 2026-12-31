import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../core"
import "../components"

PanelWindow {
    id: root
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: 52
    exclusiveZone: 52
    color: "transparent"

    // Three floating island panels — anchored to screen edges with 10px margins
    Row {
        anchors {
            fill: parent
            topMargin: 6
            leftMargin: 10
            rightMargin: 10
        }
        spacing: 12

        // LEFT ISLAND: KOVA brand + workspace pills
        Rectangle {
            id: leftIsland
            height: 34
            radius: 14
            color: Tokens.controlFill
            border.width: Tokens.borderWidth
            border.color: Tokens.cardBorder

            // Dynamic width: let RowLayout compute implicitWidth from content
            Layout.minimumWidth: brandRow.implicitWidth + launcherButton.implicitWidth + wsPills.implicitWidth + Tokens.spaceMd * 4 + Tokens.spaceSm * 2

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 10
                    rightMargin: 10
                }
                spacing: Tokens.spaceSm

                // KOVA brand button
                Rectangle {
                    id: brandButton
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: brandRow.implicitWidth + Tokens.spaceMd
                    radius: 12
                    color: brandArea.containsMouse ? Tokens.controlHover : KovaState.drawerOpen ? Tokens.controlFill : "transparent"
                    border.width: Tokens.borderWidth
                    border.color: KovaState.drawerOpen ? Tokens.liveAccentGlow : "transparent"

                    Behavior on color {
                        ColorAnimation {
                            duration: Tokens.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on border.color {
                        ColorAnimation {
                            duration: Tokens.animFast
                            easing.type: Easing.OutCubic
                        }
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
                    color: launcherArea.containsMouse || KovaState.launcherOpen ? Tokens.controlHover : "transparent"
                    border.width: Tokens.borderWidth
                    border.color: KovaState.launcherOpen ? Tokens.liveAccentGlow : "transparent"
                    Behavior on color {
                        ColorAnimation {
                            duration: Tokens.animFast
                            easing.type: Easing.OutCubic
                        }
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
                            KovaState.drawerOpen = false;
                            KovaState.settingsOpen = false;
                            KovaState.launcherOpen = !KovaState.launcherOpen;
                        }
                    }
                }

                // Workspace pills [01]..[05]
                Row {
                    id: wsPills
                    spacing: 2
                    Repeater {
                        model: 5
                        Rectangle {
                            id: wsPill
                            readonly property int wsId: index + 1
                            readonly property bool isActive: Compositor.activeWorkspace === wsId
                            width: 30
                            height: 24
                            radius: 10
                            color: isActive ? Tokens.controlHover : wsArea.containsMouse ? Tokens.controlFill : "transparent"
                            border.width: Tokens.borderWidth
                            border.color: isActive ? Tokens.liveAccentGlow : "transparent"
                            Behavior on color {
                                ColorAnimation {
                                    duration: Tokens.animFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Tokens.animFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "0" + wsPill.wsId
                                color: wsPill.isActive ? Tokens.liveAccent : wsArea.containsMouse ? Tokens.liveTextSecondary : Tokens.liveTextMuted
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
            }
        }

        // CENTER ISLAND: Precision Clock
        Rectangle {
            id: centerIsland
            implicitWidth: clockRow.implicitWidth + Tokens.spaceMd * 2
            height: 34
            radius: 14
            color: Tokens.controlFill
            border.width: Tokens.borderWidth
            border.color: Tokens.cardBorder

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 8
                    rightMargin: 8
                }
                spacing: Tokens.spaceSm

                // Clock (center)
                Row {
                    id: clockRow
                    anchors.centerIn: parent
                    spacing: Tokens.spaceSm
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
            }
        }

        // RIGHT ISLAND: SYS + telemetry
        Rectangle {
            id: rightIsland
            implicitWidth: rightLayout.implicitWidth + 16
            height: 34
            radius: 14
            color: Tokens.controlFill
            border.width: Tokens.borderWidth
            border.color: Tokens.cardBorder

            RowLayout {
                id: rightLayout
                anchors {
                    fill: parent
                    leftMargin: 8
                    rightMargin: 8
                }
                spacing: Tokens.spaceSm

                // Battery (only if present)
                Row {
                    id: batteryRow
                    spacing: 4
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

                // Subtle welcome nudge chip — auto-hides once opened, completed, or dismissed
                Rectangle {
                    id: welcomeChip
                    visible: KovaState.welcomeEligible && !KovaState.locked
                    Layout.preferredWidth: 46
                    Layout.preferredHeight: 24
                    radius: 10
                    color: welcomeArea.containsMouse ? Tokens.controlHover : Tokens.liveAccentSoft
                    border.width: Tokens.borderWidth
                    border.color: Tokens.liveAccentGlow
                    Text {
                        anchors.centerIn: parent
                        text: "HELLO"
                        color: Tokens.liveAccent
                        font.family: Tokens.fontMono
                        font.pixelSize: 9
                        font.bold: true
                    }
                    MouseArea {
                        id: welcomeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: KovaState.requestWelcome()
                    }
                }

                // Update indicator dot — ONLY green dot for ACTIVE/ALERT state
                Rectangle {
                    id: updateDot
                    Layout.preferredWidth: 6
                    Layout.preferredHeight: 6
                    radius: 3
                    visible: KovaState.updateAvailable
                    color: Tokens.liveAccent
                }

                // Settings button ("SYS") — NO green dot by default
                Rectangle {
                    id: settingsButton
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 24
                    radius: 10
                    color: settingsArea.containsMouse || KovaState.settingsOpen ? Tokens.controlHover : "transparent"
                    border.width: Tokens.borderWidth
                    border.color: KovaState.settingsOpen ? Tokens.liveAccentGlow : "transparent"
                    Behavior on color {
                        ColorAnimation {
                            duration: Tokens.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on border.color {
                        ColorAnimation {
                            duration: Tokens.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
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
                            KovaState.drawerOpen = false;
                            KovaState.launcherOpen = false;
                            KovaState.settingsOpen = !KovaState.settingsOpen;
                        }
                    }
                }

                // Power / Session menu trigger (overlay surface lives in PowerMenu.qml)
                Rectangle {
                    id: powerButton
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 24
                    radius: 10
                    color: powerArea.containsMouse || KovaState.powerMenuOpen ? Tokens.controlHover : "transparent"
                    border.width: Tokens.borderWidth
                    border.color: KovaState.powerMenuOpen ? Tokens.liveAccentGlow : "transparent"
                    Behavior on color {
                        ColorAnimation {
                            duration: Tokens.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
                    Behavior on border.color {
                        ColorAnimation {
                            duration: Tokens.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: "⏻"
                        color: KovaState.powerMenuOpen ? Tokens.liveAccent : Tokens.liveTextSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: 12
                        font.bold: true
                    }
                    MouseArea {
                        id: powerArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            KovaState.drawerOpen = false;
                            KovaState.launcherOpen = false;
                            KovaState.settingsOpen = false;
                            KovaState.powerMenuOpen = !KovaState.powerMenuOpen;
                        }
                    }
                }

                // Memory bar + text — constrained width, elided
                Row {
                    id: memRow
                    spacing: 4
                    Layout.maximumWidth: 120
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
                        text: KovaState.telemetryReady ? "MEM " + KovaState.memUsed.toFixed(1) + "/" + KovaState.memTotal.toFixed(0) + "G" : "MEM --"
                        color: highMem ? Tokens.statusWarn : Tokens.liveTextSecondary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        elide: Text.ElideRight
                    }
                }

                // CPU bar + text — constrained width
                Row {
                    id: cpuRow
                    spacing: 4
                    Layout.maximumWidth: 100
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
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
