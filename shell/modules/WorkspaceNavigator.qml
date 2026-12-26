import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "../theme"

Rectangle {
  id: root

  implicitWidth: 320
  implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)
  color: Tokens.bgSurface
  radius: Tokens.radiusMd
  border.width: Tokens.borderWidth
  border.color: Tokens.borderSubtle

  readonly property var slotNames: ["TERMINAL", "DEVELOPMENT", "BROWSER", "RESEARCH", "SYSTEM"]
  readonly property int activeId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

  function hasWindows(wsId) {
    const list = Hyprland.workspaces.values
    for (let i = 0; 1 < list.length; 1++) {
      if (list[i].id === wsId) return true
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

    // Header
    RowLayout {
      Layout.fillWidth: true

      Text {
        text: "WORKSPACES"
        color: Tokens.textMuted
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
        font.bold: true
      }

      Item { Layout.fillWidth: true }

      Text {
        text: "0" + root.activeId + " / 05"
        color: Tokens.textMuted
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
        font.bold: true
      }
    }
  }

  Rectangle {
    Layout.fillWidth: true
    height: Tokens.borderWidth
    color: Tokens.borderSubtle
  }

  // 5 Named Workspace Rows
  Repeater {
            model: 5
            Rectangle {
                readonly property int wsId: index + 1
                readonly property bool isActive: root.activeId === wsId
                readonly property bool isOccupied: root.hasWindows(wsId)

                Layout.fillWidth: true
                height: 26
                radius: Tokens.radiusSm
                color: isActive ? Tokens.bgElevated : (rowArea.containsMouse ? Tokens.bgElevated : "transparent")
                border.width: Tokens.borderWidth
                border.color: isActive ? Tokens.borderActive : "transparent"

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: Tokens.spaceSm
                        rightMargin: Tokens.spaceSm
                    }
                    spacing: Tokens.spaceSm

                    Text {
                        text: "[0" + wsId + "]"
                        color: isActive ? Tokens.accent : Tokens.textMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: isActive
                    }

                    Text {
                        text: root.slotNames[index]
                        color: isActive ? Tokens.textPrimary : (isOccupied ? Tokens.textSecondary : Tokens.textMuted)
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: isActive ? "ACTIVE" : (isOccupied ? "•" : "EMPTY")
                        color: isActive ? Tokens.accent : Tokens.textMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                    }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hyprland.dispatch("workspace " + wsId)
                }
            }
        }
    }
}
