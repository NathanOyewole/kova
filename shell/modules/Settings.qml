import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../core"
import "../components"

PanelWindow {
    id: settings

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    color: "#66000000"
    visible: KovaState.settingsOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kova-settings"
    WlrLayershell.keyboardFocus: KovaState.settingsOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    property string versionText: "..."
    property string channelText: "stable"
    property bool softwareRender: false
    property bool wallpaperSync: true

    function run(args) {
        commandProc.command = args
        commandProc.running = true
    }

    function refreshInfo() {
        infoProc.running = true
    }

    function setChannel(channel) {
        settings.channelText = channel
        run(["sh", "-c", "kova channel " + channel])
        KovaState.notify("UPDATE CHANNEL", channel === "main-latest" ? "Rolling KOVA layer from main" : "Stable GitHub releases")
    }

    function setProfile(profile) {
        if (profile === "auto") {
            KovaState.profileSource = "auto"
        } else {
            KovaState.profile = profile
            KovaState.profileSource = "override"
        }
        run(["sh", "-c", "kova profile set " + profile])
        KovaState.notify("HARDWARE PROFILE", profile.toUpperCase() + " — sign out and back in to apply")
        refreshInfo()
    }

    function toggleSoftwareRender(on) {
        settings.softwareRender = on
        run(["sh", "-c",
             "mkdir -p \"$HOME/.config/kova\"; " +
             (on ? "printf '1\\n' > \"$HOME/.config/kova/software-render\""
                 : "rm -f \"$HOME/.config/kova/software-render\"")])
        KovaState.notify("SOFTWARE RENDERING", on ? "Enabled for next session" : "Disabled for next session")
    }

    function toggleWallpaperSync(on) {
        settings.wallpaperSync = on
        KovaState.wallpaperSync = on
        run(["kova-wallpaper", "sync", on ? "on" : "off"])
        KovaState.notify("WALLPAPER PALETTE SYNC", on ? "Adaptive palette enabled" : "Adaptive palette disabled")
    }

    onVisibleChanged: {
        if (visible)
            refreshInfo()
    }

    Process { id: commandProc }

    Process {
        id: infoProc
        command: ["sh", "-c",
            "printf 'VERSION='; cat /usr/share/kova/version 2>/dev/null | tr -d '[:space:]'; echo; " +
            "printf 'CHANNEL='; " +
            "if [ -f \"$HOME/.config/kova/update.conf\" ] && grep -q '^release_tag=main-latest' \"$HOME/.config/kova/update.conf\"; then " +
            "  echo main-latest; " +
            "elif [ -f /etc/kova/update.conf ] && grep -Eq '^[[:space:]]*release_tag=main-latest' /etc/kova/update.conf; then " +
            "  echo main-latest; else echo stable; fi; " +
            "if [ -f \"$HOME/.config/kova/software-render\" ]; then echo 'SOFTWARE=1'; else echo 'SOFTWARE=0'; fi; " +
            "if [ -f \"$HOME/.local/state/kova/wallpaper-sync\" ] && [ \"$(cat \"$HOME/.local/state/kova/wallpaper-sync\" 2>/dev/null)\" = \"0\" ]; then echo 'WALLSYNC=0'; else echo 'WALLSYNC=1'; fi"]
        stdout: SplitParser {
            onRead: data => {
                const line = String(data)
                if (line.startsWith("VERSION="))
                    settings.versionText = line.slice(8).trim() || "dev"
                else if (line.startsWith("CHANNEL="))
                    settings.channelText = line.slice(8).trim() || "stable"
                else if (line.startsWith("SOFTWARE="))
                    settings.softwareRender = line.slice(9).trim() === "1"
                else if (line.startsWith("WALLSYNC=")) {
                    settings.wallpaperSync = line.slice(9).trim() === "1"
                    KovaState.wallpaperSync = settings.wallpaperSync
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: KovaState.settingsOpen = false
    }

    KovaPanel {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(48, (parent.height - height) / 2)
        width: 600
        height: Math.min(parent.height - 90, 650)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => mouse.accepted = true
        }

        ColumnLayout {
            anchors {
                fill: parent
                margins: Tokens.spaceLg
            }
            spacing: Tokens.spaceSm

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                Rectangle {
                    Layout.preferredWidth: 7
                    Layout.preferredHeight: 7
                    radius: 3.5
                    color: Tokens.liveAccent
                }

                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "KOVA // SETTINGS"
                        color: Tokens.liveTextPrimary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: true
                        font.letterSpacing: 0.6
                    }
                    Text {
                        text: "VERSION " + settings.versionText + " · " + Compositor.name.toUpperCase() + " SESSION"
                        color: Tokens.liveTextMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: 9
                    }
                }

                Item { Layout.fillWidth: true }

                KovaButton {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 28
                    text: "×"
                    onClicked: KovaState.settingsOpen = false
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.borderWidth
                color: Tokens.cardBorder
            }

            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: bodyCol.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                ColumnLayout {
                    id: bodyCol
                    width: parent.width
                    spacing: Tokens.spaceMd

                    // System summary
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        Text {
                            text: "SYSTEM"
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: true
                            font.letterSpacing: 0.6
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: Tokens.spaceXs
                            columnSpacing: Tokens.spaceLg

                            Text { text: "Profile"; color: Tokens.liveTextMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: KovaState.telemetryReady
                                      ? KovaState.profile.toUpperCase() + "  ·  " + KovaState.profileReason
                                      : "DETECTING"
                                color: KovaState.telemetryReady ? Tokens.liveAccent : Tokens.liveTextSecondary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                                elide: Text.ElideRight
                            }

                            Text { text: "Compositor"; color: Tokens.liveTextMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: Compositor.name.toUpperCase()
                                color: Tokens.liveTextPrimary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                            }

                            Text { text: "Battery"; color: Tokens.liveTextMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: !KovaState.telemetryReady
                                      ? "Waiting for telemetry"
                                      : KovaState.battery > 0 ? KovaState.battery + "%" : "No battery (desktop)"
                                color: Tokens.liveTextPrimary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                            }

                            Text { text: "Memory"; color: Tokens.liveTextMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: KovaState.telemetryReady
                                      ? KovaState.memUsed.toFixed(1) + " / " + KovaState.memTotal.toFixed(1) + " GiB"
                                      : "Waiting for telemetry"
                                color: Tokens.liveTextPrimary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

                    // Adaptive profile
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        Text {
                            text: "ADAPTIVE HARDWARE PROFILE"
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: true
                            font.letterSpacing: 0.6
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Eco trims effects and polling; performance unlocks full effects. Auto detects from RAM, CPU, and virtualization."
                            color: Tokens.liveTextSecondary
                            font.family: Tokens.fontSans
                            font.pixelSize: Tokens.textSm
                            wrapMode: Text.WordWrap
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm
                            Repeater {
                                model: ["eco", "balanced", "performance", "auto"]
                                KovaButton {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    text: modelData.toUpperCase()
                                    accent: KovaState.profile === modelData && KovaState.profileSource !== "auto"
                                    onClicked: settings.setProfile(modelData)
                                }
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

                    // Update channel
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        Text {
                            text: "UPDATE CHANNEL"
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: true
                            font.letterSpacing: 0.6
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            KovaButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                text: "STABLE RELEASES"
                                accent: settings.channelText !== "main-latest"
                                onClicked: settings.setChannel("stable")
                            }

                            KovaButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                text: "MAIN ROLLING"
                                accent: settings.channelText === "main-latest"
                                onClicked: settings.setChannel("main-latest")
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

                    // Session / rendering
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                text: "Software Rendering"
                                color: Tokens.liveTextPrimary
                                font.family: Tokens.fontSans
                                font.pixelSize: Tokens.textSm
                                font.weight: Font.Medium
                            }

                            Text {
                                text: "Force Mesa llvmpipe on next login (VirtualBox safe mode)"
                                color: Tokens.liveTextMuted
                                font.family: Tokens.fontMono
                                font.pixelSize: 9
                            }
                        }

                        KovaToggle {
                            checked: settings.softwareRender
                            onToggled: checked => settings.toggleSoftwareRender(checked)
                        }
                    }

                    // Adaptive wallpaper palette sync
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                text: "Adaptive Wallpaper Palette"
                                color: Tokens.liveTextPrimary
                                font.family: Tokens.fontSans
                                font.pixelSize: Tokens.textSm
                                font.weight: Font.Medium
                            }

                            Text {
                                text: "Regenerate KOVA, Kitty, and compositor colors from the wallpaper"
                                color: Tokens.liveTextMuted
                                font.family: Tokens.fontMono
                                font.pixelSize: 9
                            }
                        }

                        KovaToggle {
                            checked: settings.wallpaperSync
                            onToggled: checked => settings.toggleWallpaperSync(checked)
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

                    // Maintenance shortcuts
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceSm

                        KovaButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            text: "CHECK UPDATES"
                            accent: true
                            onClicked: {
                                KovaState.settingsOpen = false
                                settings.run(["qs", "-p", "/usr/share/kova/shell", "ipc", "call", "kova", "checkUpdate"])
                            }
                        }

                        KovaButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            text: "DIAGNOSTICS"
                            onClicked: {
                                KovaState.settingsOpen = false
                                settings.run(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf",
                                              "-e", "sh", "-c", "kova report; echo; kova doctor; exec zsh"])
                            }
                        }

                        KovaButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            text: "CLEAN CACHE"
                            danger: true
                            onClicked: {
                                KovaState.settingsOpen = false
                                settings.run(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf",
                                              "-e", "kova", "clean"])
                            }
                        }
                    }
                }
            }
        }
    }
}
