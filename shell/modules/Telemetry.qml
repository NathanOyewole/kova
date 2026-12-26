import QtQuick
import QtQuick.Layouts
import "../theme"
import "../core"

Rectangle {
  id: root

  implicitWidth: 320
  implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)
  color: Tokens.bgSurface
  radius: Tokens.radiusMd
  border.width: Tokens.borderWidth
  border.color: Tokens.borderSubtle

  // the Reusable internal metric row with thin progress bar
  component MetricRow: ColumnLayout {
    property string label: ""
    property string valueText: ""
    property real ratio: 0.0

    Layout.fillWidth: true
    spacing: Tokens.spaceXs

    RowLayout {
      Layout.fillWidth: true

      Text {
        text: label
        color: Tokens.textSecondary
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
      }

      Item { Layout.fillWidth: true}

      Text {
        text: valueText
        color: Tokens.textPrimary
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
      }
    }

    // Thin 3px progress track
    Rectangle {
      Layout.fillWidth: true
      height: 3
      radius: 1
      color: Tokens.bgElevated

      Rectangle {
        height: parent.height
        width: Math.max(0, Math.min(1, ratio)) * parent.width
        radius: 1
        color: ratio > 0.8 ? Tokens.statusWarn : Tokens.accent

        Behavior on width {
          NumberAnimation { duration: Tokens.animNormal }
        }
      }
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
        text: "SYSTEM / TELEMETRY"
        color: Tokens.textMuted
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
        font.bold: true
      }

      Item { Layout.fillWidth: true }

      Text {
        text: "OPERATIONAL"
        color: Tokens.accent
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
      }
    }

    MetricRow {
      label: "CPU"
      valueText: KovaState.cpuUsage + "% " + KovaState.cpuTemp + "°C"
      ratio: KovaState.cpuUsage / 100.0
    }

    MetricRow {
      label: "MEM"
      valueText: KovaState.memUsed.toFixed(1) + " / " + KovaState.memTotal.toFixed(1) + "GB"
      ratio: KovaState.memUsed / KovaState.memTotal
    }


    MetricRow {
            label: "DISK"
            valueText: KovaState.diskUsed.toFixed(0) + " / " + KovaState.diskTotal.toFixed(0) + "GB"
            ratio: KovaState.diskUsed / KovaState.diskTotal
    }

     // Network & Uptime footer
    Rectangle {
      Layout.fillWidth: true
      height: Tokens.borderWidth
      color: Tokens.borderSubtle
    }

    RowLayout {
      Layout.fillWidth: true

      Text {
        text: "NET"
        color: Tokens.textSecondary
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
      }

      Item { Layout.fillWidth: true }

      Text {
        text: "↓ " + KovaState.netDown + "  ↑ " + KovaState.netUp
                color: Tokens.textPrimary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
      }
    }

    RowLayout {
      Layout.fillWidth: true

      Text {
        text: "UPTIME"
        color: Tokens.textSecondary
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
      }

      Item { Layout.fillWidth: true }

      Text {
        text: KovaState.uptime
        color: Tokens.textPrimary
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
      }
    }
  }
}
