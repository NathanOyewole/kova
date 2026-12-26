import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "theme"
import "core"
import "modules"
import "components"

FloatingWindow {
    id: win
    title: "KOVA // UI Preview"
    implicitWidth: 380
    implicitHeight: 760
    color: Tokens.bgBase

    // Small preview backdrop matching the desktop layer.
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0E0E12" }
            GradientStop { position: 0.55; color: "#09090B" }
            GradientStop { position: 1.0; color: "#060607" }
        }
    }

    Rectangle {
        width: parent.height * 0.8
        height: width
        radius: width / 2
        x: parent.width - width * 0.55
        y: -height * 0.5
        color: Tokens.accent
        opacity: 0.035
        antialiasing: true
    }

    Process {
        id: telemetryProc
        readonly property string home: Quickshell.env("HOME")
        command: ["/usr/libexec/kova/kova-telemetry", home || "/"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                try {
                    const s = JSON.parse(data)
                    KovaState.cpuUsage = s.cpu
                    KovaState.cpuTemp = s.cpuTemp
                    KovaState.memUsed = s.memUsed
                    KovaState.memTotal = s.memTotal
                    KovaState.diskUsed = s.diskUsed
                    KovaState.diskTotal = s.diskTotal
                    KovaState.netDown = s.netDown
                    KovaState.netUp = s.netUp
                    KovaState.uptime = s.uptime
                    KovaState.gitRepo = s.gitRepo
                    KovaState.gitBranch = s.gitBranch
                    KovaState.gitModified = s.gitModified
                    KovaState.gitAhead = s.gitAhead
                    KovaState.gitDirty = s.gitDirty
                } catch (e) {
                    console.warn("Telemetry parse error", e)
                }
            }
        }
    }

    Flickable {
        anchors {
            fill: parent
            margins: Tokens.spaceMd
        }
        contentWidth: width
        contentHeight: col.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        clip: false

        ColumnLayout {
            id: col
            width: parent.width
            spacing: 10

            ClockCalendar { Layout.fillWidth: true }
            QuickActions { Layout.fillWidth: true }
            Connectivity { Layout.fillWidth: true }
            Telemetry { Layout.fillWidth: true }
            GitWidget { Layout.fillWidth: true }
            Media { Layout.fillWidth: true }
        }
    }
}
