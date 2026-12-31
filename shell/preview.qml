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
    color: Tokens.liveBgBase

    // Preview shares the shipped desktop backdrop.
    BrandBackdrop {}

    Process {
        id: telemetryProc
        readonly property string home: Quickshell.env("HOME")
        command: ["/usr/libexec/kova/kova-telemetry", home || "/"]
        running: true

        stdout: SplitParser {
            onRead: data => {
                try {
                    const s = JSON.parse(data);
                    KovaState.cpuUsage = s.cpu;
                    KovaState.cpuTemp = s.cpuTemp;
                    KovaState.memUsed = s.memUsed;
                    KovaState.memTotal = s.memTotal;
                    KovaState.diskUsed = s.diskUsed;
                    KovaState.diskTotal = s.diskTotal;
                    KovaState.netDown = s.netDown;
                    KovaState.netUp = s.netUp;
                    KovaState.uptime = s.uptime;
                    KovaState.gitState = s.gitState || "unavailable";
                    KovaState.gitRepo = s.gitRepo || "";
                    KovaState.gitBranch = s.gitBranch || "";
                    KovaState.gitModified = s.gitModified || 0;
                    KovaState.gitAhead = s.gitAhead || 0;
                    KovaState.gitDirty = Boolean(s.gitDirty);
                    KovaState.telemetryReady = true;
                } catch (e) {
                    console.warn("Telemetry parse error", e);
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

            ClockCalendar {
                Layout.fillWidth: true
            }
            QuickActions {
                Layout.fillWidth: true
            }
            Connectivity {
                Layout.fillWidth: true
            }
            Telemetry {
                Layout.fillWidth: true
            }
            GitWidget {
                Layout.fillWidth: true
            }
            Media {
                Layout.fillWidth: true
            }
        }
    }
}
