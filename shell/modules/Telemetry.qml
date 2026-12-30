import QtQuick
import QtQuick.Layouts
import "../theme"
import "../core"
import "../components"

KovaPanel {
    id: root

    readonly property bool ready: KovaState.telemetryReady

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    component MetricRow: ColumnLayout {
        property string label: ""
        property string valueText: ""
        property real ratio: 0.0
        property bool high: false

        Layout.fillWidth: true
        spacing: 6

        RowLayout {
            Layout.fillWidth: true

            Text {
                text: label
                color: Tokens.liveTextSecondary
                font.family: Tokens.fontSans
                font.pixelSize: Tokens.textSm
                font.weight: Font.Medium
            }

            Item { Layout.fillWidth: true }

            Text {
                text: valueText
                color: high ? Tokens.statusWarn : Tokens.liveTextPrimary
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            radius: 3
            color: Tokens.sliderTrack

            Rectangle {
                height: parent.height
                width: Math.max(0, Math.min(1, ratio)) * parent.width
                radius: height / 2
                color: high || ratio > 0.8 ? Tokens.statusWarn : Tokens.liveAccent

                Behavior on width {
                    NumberAnimation {
                        duration: Tokens.animNormal
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Tokens.motionCurve
                    }
                }
            }
        }
    }

    component DataRow: RowLayout {
        property string keyText: ""
        property string valueText: ""

        Layout.fillWidth: true

        Text {
            text: keyText
            color: Tokens.liveTextMuted
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
        }

        Item { Layout.fillWidth: true }

        Text {
            text: valueText
            color: Tokens.liveTextPrimary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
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
                text: "SYSTEM / TELEMETRY"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item { Layout.fillWidth: true }

            Row {
                spacing: 5
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 6
                    radius: 3
                    color: root.ready ? Tokens.liveAccent : Tokens.liveTextMuted
                }
                Text {
                    text: root.ready ? "OPERATIONAL" : "WAITING"
                    color: root.ready ? Tokens.liveAccent : Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.bold: true
                }
            }
        }

        MetricRow {
            label: "CPU"
            valueText: root.ready
                       ? KovaState.cpuUsage + "%" +
                         (KovaState.cpuTemp >= 0 ? " · " + KovaState.cpuTemp + "°C" : "")
                       : "--"
            ratio: root.ready ? KovaState.cpuUsage / 100.0 : 0
            high: root.ready && KovaState.cpuUsage > 80
        }

        MetricRow {
            label: "MEMORY"
            valueText: root.ready
                       ? KovaState.memUsed.toFixed(1) + " / " + KovaState.memTotal.toFixed(1) + " GB"
                       : "--"
            ratio: root.ready ? KovaState.memUsed / Math.max(0.1, KovaState.memTotal) : 0
            high: root.ready && KovaState.memUsed / Math.max(0.1, KovaState.memTotal) > 0.8
        }

        MetricRow {
            label: "DISK"
            valueText: root.ready
                       ? KovaState.diskUsed.toFixed(0) + " / " + KovaState.diskTotal.toFixed(0) + " GB"
                       : "--"
            ratio: root.ready ? KovaState.diskUsed / Math.max(1, KovaState.diskTotal) : 0
            high: root.ready && KovaState.diskUsed / Math.max(1, KovaState.diskTotal) > 0.85
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        DataRow {
            keyText: "NETWORK"
            valueText: root.ready ? "↓ " + KovaState.netDown + "  ↑ " + KovaState.netUp : "--"
        }

        DataRow {
            keyText: "UPTIME"
            valueText: root.ready ? KovaState.uptime : "--"
        }
    }
}
