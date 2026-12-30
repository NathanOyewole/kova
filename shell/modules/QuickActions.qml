import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../theme"
import "../core"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    property bool muted: false
    property bool nightLight: false
    property bool perfMode: false
    property string powerProfile: "balanced"
    property bool audioAvailable: true
    property bool powerAvailable: true
    property bool nightAvailable: true

    Process {
        id: cmdRunner
    }

    function runCmd(args) {
        cmdRunner.command = args
        cmdRunner.running = true
    }

    function refreshState() {
        if (stateProc.running)
            return
        stateProc.running = true
        refreshTimer.restart()
    }

    function setMuted(mute) {
        root.muted = mute
        root.runCmd(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", mute ? "1" : "0"])
        refreshTimer.restart()
    }

    function toggleNightLight(on) {
        root.nightLight = on
        if (on) {
            if (Compositor.isHyprland) {
                root.runCmd(["hyprsunset", "-t", "4000"])
            } else {
                root.runCmd(["sh", "-c",
                    "pkill -x hyprsunset 2>/dev/null || true; " +
                    "if command -v wlsunset >/dev/null 2>&1; then " +
                    "setsid -f wlsunset -T 4000 -t 4000 >/dev/null 2>&1; fi"])
            }
        } else {
            root.runCmd(["sh", "-c",
                "pkill -x hyprsunset 2>/dev/null || true; pkill -x wlsunset 2>/dev/null || true"])
        }
        refreshTimer.restart()
    }

    function setPerformance(on) {
        root.perfMode = on
        root.powerProfile = on ? "performance" : "power-saver"
        root.runCmd(["powerprofilesctl", "set", on ? "performance" : "power-saver"])
        refreshTimer.restart()
    }

    Process {
        id: stateProc
        command: ["sh", "-c",
            "if command -v wpctl >/dev/null 2>&1; then " +
            "  echo \"AUDIO=1\"; " +
            "  wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null | " +
            "    awk '{print \"MUTE=\" (($3 == \"[MUTED]\") ? 1 : 0)}'; " +
            "else echo \"AUDIO=0\"; echo \"MUTE=0\"; fi; " +
            "if command -v powerprofilesctl >/dev/null 2>&1; then " +
            "  echo \"POWER=1\"; echo \"PROFILE=$(powerprofilesctl get 2>/dev/null || echo balanced)\"; " +
            "else echo \"POWER=0\"; echo \"PROFILE=balanced\"; fi; " +
            "if command -v hyprsunset >/dev/null 2>&1 || command -v wlsunset >/dev/null 2>&1; then " +
            "  echo \"NIGHT=1\"; " +
            "else echo \"NIGHT=0\"; fi; " +
            "if pgrep -x hyprsunset >/dev/null 2>&1 || pgrep -x wlsunset >/dev/null 2>&1; then " +
            "  echo \"NIGHT_ON=1\"; else echo \"NIGHT_ON=0\"; fi"]
        stdout: SplitParser {
            onRead: data => {
                const line = String(data)
                if (line.startsWith("MUTE="))
                    root.muted = line.slice(5).trim() === "1"
                else if (line.startsWith("AUDIO="))
                    root.audioAvailable = line.slice(6).trim() === "1"
                else if (line.startsWith("POWER="))
                    root.powerAvailable = line.slice(6).trim() === "1"
                else if (line.startsWith("PROFILE=")) {
                    root.powerProfile = line.slice(8).trim() || "balanced"
                    root.perfMode = root.powerProfile === "performance"
                } else if (line.startsWith("NIGHT_ON="))
                    root.nightLight = line.slice(9).trim() === "1"
                else if (line.startsWith("NIGHT="))
                    root.nightAvailable = line.slice(6).trim() === "1"
            }
        }
    }

    Timer {
        id: refreshTimer
        interval: 600
        repeat: false
        onTriggered: root.refreshState()
    }

    Timer {
        interval: 4000
        running: KovaState.drawerOpen
        repeat: true
        onTriggered: root.refreshState()
    }

    Component.onCompleted: refreshState()

    component ToggleRow: Rectangle {
        id: row
        property string label: ""
        property string detail: ""
        property bool checked: false
        property bool warning: false
        property bool enabled: true
        signal toggled(bool checked)

        Layout.fillWidth: true
        implicitHeight: 42
        radius: Tokens.radiusMd
        color: rowArea.containsMouse && enabled ? Tokens.controlFill : "transparent"
        opacity: enabled ? 1 : 0.5

        Behavior on color {
            ColorAnimation { duration: Tokens.animFast; easing.type: Easing.OutCubic }
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 10
                rightMargin: 8
            }
            spacing: Tokens.spaceSm

            Rectangle {
                Layout.preferredWidth: 6
                Layout.preferredHeight: 6
                radius: 3
                color: row.checked ? (row.warning ? Tokens.statusWarn : Tokens.liveAccent)
                                   : Tokens.liveTextMuted
            }

            ColumnLayout {
                spacing: 0

                Text {
                    text: row.label
                    color: row.checked ? Tokens.liveTextPrimary : Tokens.liveTextSecondary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    font.weight: Font.Medium
                }

                Text {
                    text: row.detail
                    color: Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                }
            }

            Item { Layout.fillWidth: true }

            KovaToggle {
                checked: row.checked
                enabled: row.enabled
                onToggled: checked => row.toggled(checked)
            }
        }

        MouseArea {
            id: rowArea
            anchors.fill: parent
            enabled: row.enabled
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            onClicked: row.toggled(!row.checked)
            z: -1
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
        spacing: Tokens.spaceXs

        RowLayout {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spaceXs

            Text {
                text: "QUICK ACTIONS"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
                font.letterSpacing: 0.6
            }

            Item { Layout.fillWidth: true }

            Text {
                text: root.powerProfile.toUpperCase()
                color: root.perfMode ? Tokens.statusWarn : Tokens.liveAccent
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spaceXs
            Layout.bottomMargin: Tokens.spaceXs
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        ToggleRow {
            label: "Audio Output"
            detail: !root.audioAvailable ? "NO AUDIO DEVICE"
                    : root.muted ? "MUTED" : "LIVE"
            checked: !root.muted
            enabled: root.audioAvailable
            onToggled: checked => root.setMuted(!checked)
        }

        ToggleRow {
            label: "Night Shift"
            detail: !root.nightAvailable ? "UNAVAILABLE"
                    : root.nightLight ? "WARM 4000K" : "NEUTRAL 6500K"
            checked: root.nightLight
            enabled: root.nightAvailable
            onToggled: checked => root.toggleNightLight(checked)
        }

        ToggleRow {
            label: "Power Profile"
            detail: !root.powerAvailable ? "POWER-PROFILES-DAEMON OFF"
                    : root.powerProfile.toUpperCase()
            checked: root.perfMode
            warning: root.perfMode
            enabled: root.powerAvailable
            onToggled: checked => root.setPerformance(checked)
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spaceSm
            Layout.bottomMargin: Tokens.spaceSm
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        GridLayout {
            Layout.fillWidth: true
            columns: 2
            rowSpacing: Tokens.spaceSm
            columnSpacing: Tokens.spaceSm

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "TERMINAL"
                onClicked: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf"])
                }
            }

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "INSTALL"
                accent: true
                onClicked: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf", "-e", "/usr/local/bin/kova-install"])
                }
            }

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "UPDATE"
                accent: true
                onClicked: {
                    KovaState.drawerOpen = false
                    root.runCmd(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf", "-e", "/usr/local/bin/kova", "update"])
                }
            }

            KovaButton {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                text: "LOCK"
                danger: true
                onClicked: {
                    KovaState.drawerOpen = false
                    KovaState.locked = true
                }
            }
        }
    }
}
