import QtQuick
import QtQuick.Layouts
import "../theme"
import "../core"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    readonly property var slotNames: ["TERMINAL", "DEVELOPMENT", "BROWSER", "RESEARCH", "SYSTEM"]
    readonly property int activeId: Compositor.activeWorkspace

    function hasWindows(wsId) {
        return Compositor.occupiedWorkspaces[wsId] === true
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

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: "WORKSPACES"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "0" + root.activeId + " / 05"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        Repeater {
            model: 5

            Rectangle {
                id: row
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isActive: root.activeId === wsId
                readonly property bool isOccupied: root.hasWindows(wsId)

                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 10
                color: isActive ? Tokens.liveAccentSoft
                                : rowArea.containsMouse ? Tokens.controlFill
                                : "transparent"
                border.width: Tokens.borderWidth
                border.color: isActive ? Tokens.liveAccentGlow : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                }
                Behavior on border.color {
                    ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Tokens.spaceMd
                        rightMargin: Tokens.spaceMd
                    }
                    spacing: Tokens.spaceSm

                    Text {
                        text: "[0" + row.wsId + "]"
                        color: row.isActive ? Tokens.liveAccent : Tokens.liveTextMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: row.isActive
                    }

                    Text {
                        text: root.slotNames[index]
                        color: row.isActive ? Tokens.liveTextPrimary
                                            : row.isOccupied ? Tokens.liveTextSecondary
                                            : Tokens.liveTextMuted
                        font.family: Tokens.fontSans
                        font.pixelSize: Tokens.textSm
                        font.weight: row.isActive ? Font.Medium : Font.Normal
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: row.isActive ? "ACTIVE" : (row.isOccupied ? "OPEN" : "EMPTY")
                        color: row.isActive ? Tokens.liveAccent
                                            : row.isOccupied ? Tokens.liveTextSecondary
                                            : Tokens.liveTextMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: row.isActive
                    }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Compositor.switchWorkspace(row.wsId)
                }
            }
        }
    }
}
