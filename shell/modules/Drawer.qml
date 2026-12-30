import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../core"
import "../components"

PanelWindow {
    id: drawer

    anchors {
        top: true
        left: true
        bottom: true
    }

    margins {
        top: 54
        left: 10
        bottom: 10
    }

    implicitWidth: 378
    color: "transparent"
    visible: KovaState.drawerOpen
    BackgroundEffect.blurRegion: drawerBlur
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kova-drawer"
    WlrLayershell.keyboardFocus: KovaState.drawerOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Region {
        id: drawerBlur
        regions: [
            headerCard.blurRegion,
            clockCard.blurRegion,
            workspaceCard.blurRegion,
            quickCard.blurRegion,
            connectivityCard.blurRegion,
            telemetryCard.blurRegion,
            gitCard.blurRegion,
            mediaCard.blurRegion
        ]
    }

    Flickable {
        id: flick
        anchors.fill: parent
        contentWidth: width
        contentHeight: widgetStack.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: false
        opacity: KovaState.drawerOpen ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Tokens.animFast
                easing.type: Easing.OutCubic
            }
        }

        ColumnLayout {
            id: widgetStack
            width: parent.width
            spacing: 10

            KovaPanel {
                id: headerCard
                Layout.fillWidth: true
                implicitHeight: 52

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Tokens.spaceLg
                        rightMargin: 10
                    }
                    spacing: Tokens.spaceSm

                    Rectangle {
                        Layout.preferredWidth: 7
                        Layout.preferredHeight: 7
                        radius: 3.5
                        color: Tokens.liveAccent
                    }

                    ColumnLayout {
                        spacing: 0
                        Text {
                            text: "KOVA // COMMAND DRAWER"
                            color: Tokens.liveTextPrimary
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: true
                            font.letterSpacing: 0.5
                        }
                        Text {
                            text: "ARCH LINUX / ENGINEERED SESSION"
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                        }
                    }

                    Item { Layout.fillWidth: true }

                    KovaButton {
                        Layout.preferredWidth: 58
                        Layout.preferredHeight: 28
                        text: "LOCK"
                        onClicked: {
                            KovaState.drawerOpen = false
                            KovaState.locked = true
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        radius: 9
                        color: closeArea.containsMouse ? Tokens.controlHover : "transparent"
                        border.width: Tokens.borderWidth
                        border.color: closeArea.containsMouse ? Tokens.cardBorder : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            color: closeArea.containsMouse ? Tokens.liveTextPrimary : Tokens.liveTextSecondary
                            font.family: Tokens.fontSans
                            font.pixelSize: 18
                        }

                        MouseArea {
                            id: closeArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: KovaState.drawerOpen = false
                        }
                    }
                }
            }

            ClockCalendar {
                id: clockCard
                Layout.fillWidth: true
            }

            WorkspaceNavigator {
                id: workspaceCard
                Layout.fillWidth: true
            }

            QuickActions {
                id: quickCard
                Layout.fillWidth: true
            }

            Connectivity {
                id: connectivityCard
                Layout.fillWidth: true
            }

            Telemetry {
                id: telemetryCard
                Layout.fillWidth: true
            }

            GitWidget {
                id: gitCard
                Layout.fillWidth: true
            }

            Media {
                id: mediaCard
                Layout.fillWidth: true
            }
        }
    }
}
