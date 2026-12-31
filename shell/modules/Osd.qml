import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../core"
import "../components"

PanelWindow {
    id: osd

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: 88
    color: "transparent"
    visible: KovaState.osdVisible
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kova-osd"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    readonly property color toneColor: {
        if (KovaState.osdTone === "warn")
            return Tokens.statusWarn;
        if (KovaState.osdTone === "crit")
            return Tokens.statusCrit;
        return Tokens.liveAccent;
    }

    Timer {
        id: hideTimer
        interval: 2800
        repeat: false
        onTriggered: KovaState.osdVisible = false
    }

    Connections {
        target: KovaState
        function onOsdSerialChanged() {
            hideTimer.restart();
        }
    }

    KovaPanel {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 56
        width: 360
        implicitHeight: 54

        RowLayout {
            anchors {
                fill: parent
                leftMargin: Tokens.spaceLg
                rightMargin: Tokens.spaceLg
            }
            spacing: Tokens.spaceSm

            Rectangle {
                Layout.preferredWidth: 7
                Layout.preferredHeight: 7
                radius: 3.5
                color: osd.toneColor
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: KovaState.osdTitle
                    color: Tokens.liveTextPrimary
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: KovaState.osdDetail.length > 0
                    text: KovaState.osdDetail
                    color: Tokens.liveTextSecondary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    elide: Text.ElideRight
                }
            }
        }
    }
}
