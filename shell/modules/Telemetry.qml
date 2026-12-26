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
      valueText: State.cpuUsage + "% " + State.cpuTemp + "°C"
      ratio: State.cpuUsage / 100.0
    }

    MetricRow {
      label: "MEM"
      valueText: State.memUsed.toFixed(1) + " / " + State.memTotal.toFixed(1) + "GB"
      ratio: State.memUsed / State.memTotal
    }

    MetricRow {
      label: "DISK"
      valueText: State.memUsed.toFixed(0) + " / " + State.memTotal.toFixed(0) + "GB"
      ratio: State.diskUsed / State.diskTotal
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
        text: "↓ " + State.netDown + "  ↑ " + State.netUp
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
        text: State.uptime
        color: Tokens.textPrimary
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
      }
    }
  }
}
