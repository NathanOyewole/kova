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
    property string browserText: "helium"
    property bool softwareRender: false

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

    function setBrowser(browser) {
        settings.browserText = browser
        const desktop = browser === "firefox" ? "firefox.desktop" : "helium.desktop"
        run(["sh", "-c", "xdg-settings set default-web-browser " + desktop +
             " 2>/dev/null || true"])
        KovaState.notify("DEFAULT BROWSER", browser === "firefox" ? "Firefox" : "Helium")
    }

    function toggleSoftwareRender(on) {
        settings.softwareRender = on
        run(["sh", "-c",
             "mkdir -p \"$HOME/.config/kova\"; " +
             (on ? "printf '1\\n' > \"$HOME/.config/kova/software-render\""
                 : "rm -f \"$HOME/.config/kova/software-render\"")])
        KovaState.notify("SOFTWARE RENDERING", on ? "Enabled for next session" : "Disabled for next session")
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
            "printf 'BROWSER='; " +
            "xdg-settings get default-web-browser 2>/dev/null | sed 's/\\.desktop$//' | grep -i firefox >/dev/null && echo firefox || echo helium; " +
            "if [ -f \"$HOME/.config/kova/software-render\" ]; then echo 'SOFTWARE=1'; else echo 'SOFTWARE=0'; fi"]
        stdout: SplitParser {
            onRead: data => {
                const line = String(data)
                if (line.startsWith("VERSION="))
                    settings.versionText = line.slice(8).trim() || "dev"
                else if (line.startsWith("CHANNEL="))
                    settings.channelText = line.slice(8).trim() || "stable"
                else if (line.startsWith("BROWSER="))
                    settings.browserText = line.slice(8).trim() || "helium"
                else if (line.startsWith("SOFTWARE="))
                    settings.softwareRender = line.slice(9).trim() === "1"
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
                    color: Tokens.accent
                }

                ColumnLayout {
                    spacing: 0
                    Text {
                        text: "KOVA // SETTINGS"
                        color: Tokens.textPrimary
                        font.family: Tokens.fontMono
                        font.pixelSize: Tokens.textXs
                        font.bold: true
                        font.letterSpacing: 0.6
                    }
                    Text {
                        text: "VERSION " + settings.versionText + " · " + Compositor.name.toUpperCase() + " SESSION"
                        color: Tokens.textMuted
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
                            color: Tokens.textMuted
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

                            Text { text: "Profile"; color: Tokens.textMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: KovaState.telemetryReady
                                      ? KovaState.profile.toUpperCase() + "  ·  " + KovaState.profileReason
                                      : "DETECTING"
                                color: KovaState.telemetryReady ? Tokens.accent : Tokens.textSecondary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                                elide: Text.ElideRight
                            }

                            Text { text: "Compositor"; color: Tokens.textMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: Compositor.name.toUpperCase()
                                color: Tokens.textPrimary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                            }

                            Text { text: "Battery"; color: Tokens.textMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: !KovaState.telemetryReady
                                      ? "Waiting for telemetry"
                                      : KovaState.battery > 0 ? KovaState.battery + "%" : "No battery (desktop)"
                                color: Tokens.textPrimary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textXs
                            }

                            Text { text: "Memory"; color: Tokens.textMuted; font.family: Tokens.fontMono; font.pixelSize: Tokens.textXs }
                            Text {
                                Layout.fillWidth: true
                                text: KovaState.telemetryReady
                                      ? KovaState.memUsed.toFixed(1) + " / " + KovaState.memTotal.toFixed(1) + " GiB"
                                      : "Waiting for telemetry"
                                color: Tokens.textPrimary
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
                            color: Tokens.textMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: true
                            font.letterSpacing: 0.6
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Eco trims effects and polling; performance unlocks full effects. Auto detects from RAM, CPU, and virtualization."
                            color: Tokens.textSecondary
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
                            color: Tokens.textMuted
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

                    // Browser preference
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        Text {
                            text: "DEFAULT BROWSER"
                            color: Tokens.textMuted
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
                                text: "HELIUM (DEFAULT)"
                                accent: settings.browserText !== "firefox"
                                onClicked: settings.setBrowser("helium")
                            }

                            KovaButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 36
                                text: "FIREFOX (SECONDARY)"
                                accent: settings.browserText === "firefox"
                                onClicked: settings.setBrowser("firefox")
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
                                color: Tokens.textPrimary
                                font.family: Tokens.fontSans
                                font.pixelSize: Tokens.textSm
                                font.weight: Font.Medium
                            }

                            Text {
                                text: "Force Mesa llvmpipe on next login (VirtualBox safe mode)"
                                color: Tokens.textMuted
                                font.family: Tokens.fontMono
                                font.pixelSize: 9
                            }
                        }

                        KovaToggle {
                            checked: settings.softwareRender
                            onToggled: checked => settings.toggleSoftwareRender(checked)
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
