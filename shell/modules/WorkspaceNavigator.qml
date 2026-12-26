import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "../theme"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    readonly property var slotNames: ["TERMINAL", "DEVELOPMENT", "BROWSER", "RESEARCH", "SYSTEM"]
    readonly property int activeId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    function hasWindows(wsId) {
        const list = Hyprland.workspaces.values
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === wsId)
                return true
        }
        return false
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
                color: Tokens.textMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item { Layout.fillWidth: true }

            Text {
                text: "0" + root.activeId + " / 05"
                color: Tokens.textMuted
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
                readonly property int wsId: index + 1
                readonly property bool isActive: root.activeId === wsId
                readonly property bool isOccupied: root.hasWindows(wsId)

                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: 10
                color: isActive ? Tokens.accentSoft
                                : rowArea.containsMouse ? Tokens.controlFill
                                : "transparent"
                border.width: Tokens.borderWidth
                border.color: isActive ? Tokens.accentGlow : "transparent"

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
                        color: row.isActive ? Tokens.accent : Tokens.textMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: row.isActive
                    }

                    Text {
                        text: root.slotNames[index]
                        color: row.isActive ? Tokens.textPrimary
                                            : row.isOccupied ? Tokens.textSecondary
                                            : Tokens.textMuted
                        font.family: Tokens.fontSans
                        font.pixelSize: Tokens.textSm
                        font.weight: row.isActive ? Font.Medium : Font.Normal
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: row.isActive ? "ACTIVE" : (row.isOccupied ? "OPEN" : "EMPTY")
                        color: row.isActive ? Tokens.accent
                                            : row.isOccupied ? Tokens.textSecondary
                                            : Tokens.textMuted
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
                    onClicked: Hyprland.dispatch("workspace " + row.wsId)
                }
            }
        }
    }
}
