import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "../theme"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property bool isPlaying: player !== null && player.playbackState === MprisPlaybackState.Playing

    component ControlBtn: Rectangle {
        property string label: ""
        signal clicked

        width: 40
        height: 34
        radius: 10
        color: btnArea.containsMouse ? Tokens.controlHover : Tokens.controlFill
        border.width: Tokens.borderWidth
        border.color: btnArea.containsMouse ? Tokens.panelBorder : Tokens.cardBorder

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
            text: label
            color: Tokens.liveTextPrimary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
            font.bold: true
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: parent.clicked()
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
        spacing: Tokens.spaceMd

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "NOW PLAYING"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item {
                Layout.fillWidth: true
            }

            Text {
                text: root.player ? "MPRIS / ACTIVE" : "IDLE"
                color: root.isPlaying ? Tokens.liveAccent : Tokens.liveTextSecondary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceMd

            Rectangle {
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                radius: Tokens.radiusMd
                color: Tokens.liveBgElevated
                border.width: Tokens.borderWidth
                border.color: Tokens.cardBorder
                clip: true

                Image {
                    anchors.fill: parent
                    source: root.player ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    text: "◉"
                    color: Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textLg
                    visible: !root.player || root.player.trackArtUrl === ""
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: root.player && root.player.trackTitle ? root.player.trackTitle : "No Active Track"
                    color: Tokens.liveTextPrimary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.player && root.player.trackArtist ? root.player.trackArtist : "MPRIS Idle"
                    color: Tokens.liveTextSecondary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    elide: Text.ElideRight
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            ControlBtn {
                label: "◀◀"
                onClicked: if (root.player && root.player.canGoPrevious)
                    root.player.previous()
            }

            Item {
                Layout.fillWidth: true
            }

            ControlBtn {
                label: root.isPlaying ? "II" : "▶"
                onClicked: if (root.player && root.player.canTogglePlaying)
                    root.player.togglePlaying()
            }

            Item {
                Layout.fillWidth: true
            }

            ControlBtn {
                label: "▶▶"
                onClicked: if (root.player && root.player.canGoNext)
                    root.player.next()
            }
        }
    }
}
