import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "../theme"

Rectangle {
    id: root

    implicitWidth: 320
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)
    color: Tokens.bgSurface
    radius: Tokens.radiusMd
    border.width: Tokens.borderWidth
    border.color: Tokens.borderSubtle

    readonly property var player: Mpris.players.values.length > 0 ? Mpris.players.values[0] : null
    readonly property bool isPlaying: player !== null && player.playbackState === MprisPlaybackState.Playing

    // Reusable minimalist control button
    component ControlBtn: Rectangle {
        property string label: ""
        signal clicked()

        width: 36
        height: 24
        radius: Tokens.radiusSm
        color: btnArea.containsMouse ? Tokens.bgElevated : "transparent"
        border.width: Tokens.borderWidth
        border.color: Tokens.borderSubtle

        Text {
            anchors.centerIn: parent
            text: label
            color: Tokens.textPrimary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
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

        // Header
        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "NOW PLAYING"
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.player ? "MPRIS / ACTIVE" : "IDLE"
                color: root.isPlaying ? Tokens.accent : Tokens.textSecondary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }

        // Album Art + Track Metadata
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceMd

            Rectangle {
                width: 44
                height: 44
                radius: Tokens.radiusSm
                color: Tokens.bgElevated
                border.width: Tokens.borderWidth
                border.color: Tokens.borderSubtle
                clip: true

                Image {
                    anchors.fill: parent
                    source: root.player ? root.player.trackArtUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }

                Text {
                    anchors.centerIn: parent
                    text: "♪"
                    color: Tokens.textMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textMd
                    visible: !root.player || root.player.trackArtUrl === ""
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Text {
                    Layout.fillWidth: true
                    text: root.player && root.player.trackTitle ? root.player.trackTitle : "No Active Track"
                    color: Tokens.textPrimary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.player && root.player.trackArtist ? root.player.trackArtist : "MPRIS Idle"
                    color: Tokens.textSecondary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    elide: Text.ElideRight
                }
            }
        }

        // Transport Controls
        RowLayout {
            Layout.fillWidth: true

            ControlBtn {
                label: "◀"
                onClicked: if (root.player && root.player.canGoPrevious) root.player.previous()
            }

            Item { Layout.fillWidth: true }

            ControlBtn {
                label: root.isPlaying ? "II" : "▶"
                onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying()
            }

            Item { Layout.fillWidth: true }

            ControlBtn {
                label: "▶▶"
                onClicked: if (root.player && root.player.canGoNext) root.player.next()
            }
        }
    }
}

