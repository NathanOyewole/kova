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
    property string badgeDraft: KovaState.lockBadgeText
    property string logoDraft: KovaState.lockLogoPath
    property string repoDraft: KovaState.packsDefaultRepo
    property var libraryPaths: []

    readonly property var themePresets: [
        { id: "mono-obsidian", label: "MONO" },
        { id: "catppuccin-mocha", label: "MOCHA" },
        { id: "tokyonight", label: "TOKYO" },
        { id: "kanagawa", label: "KANAGAWA" },
        { id: "purple-grid", label: "PURPLE" }
    ]

    readonly property var lockModes: [
        { id: "dimmed-wallpaper", label: "DIMMED" },
        { id: "wallpaper", label: "WALLPAPER" },
        { id: "solid", label: "SOLID" }
    ]

    function run(args) {
        commandProc.command = args
        commandProc.running = true
    }

    function refreshInfo() {
        infoProc.running = true
    }

    function applyState(key, value) {
        run(["kova-apply", "--set", key, String(value)])
    }

    function markWelcomeShown() {
        flick.contentY = 0
        if (welcomeMarkProc.running)
            return
        welcomeMarkProc.running = true
    }

    function setTheme(preset) {
        run(["kova-theme", "set", preset])
    }

    function extractAccent() {
        run(["kova-theme", "accent-from-wall"])
        KovaState.notify("THEME", "Extracting accent from wallpaper")
    }

    function clearAccent() {
        run(["kova-theme", "clear-accent"])
        KovaState.notify("THEME", "Accent override cleared")
    }

    function setLockMode(mode) {
        applyState("lock.mode", mode)
    }

    function setEco(on) {
        applyState("eco_mode", on ? "true" : "false")
    }

    function setWallpaperSource(source) {
        applyState("wallpaper.source", source)
    }

    function syncDraftsFromState() {
        badgeDraft = KovaState.lockBadgeText
        logoDraft = KovaState.lockLogoPath
        repoDraft = KovaState.packsDefaultRepo
        // Only refresh fields that are not being edited so typing is never
        // interrupted by an unrelated state revision.
        if (typeof badgeField !== "undefined" && !badgeField.active)
            badgeField.text = badgeDraft
        if (typeof logoField !== "undefined" && !logoField.active)
            logoField.text = logoDraft
        if (typeof repoField !== "undefined" && !repoField.active)
            repoField.text = repoDraft
    }

    function applyBadge() {
        applyState("lock.badge_text", badgeField.text)
    }

    function applyLogo() {
        var p = logoField.text.trim()
        if (p.indexOf("~/") === 0)
            p = (Quickshell.env("HOME") || "") + p.substring(1)
        applyState("lock.logo_path", p)
    }

    function clearLogo() {
        logoDraft = ""
        logoField.text = ""
        applyState("lock.logo_path", "")
    }

    function nextWallpaper() {
        run(["kova-wall", "random"])
    }

    function importWallpapers() {
        run(["kova-wall", "import"])
        KovaState.notify("WALLPAPER LIBRARY", "Importing from TermWall downloads")
    }

    function syncPack() {
        var repo = repoField.text.trim()
        if (repo.length > 0)
            run(["kova-wall", "sync", "--repo", repo])
        else
            run(["kova-wall", "sync"])
        KovaState.notify("WALLPAPER PACK", repo.length > 0 ? "Syncing sparse pack" : "Syncing saved pack")
    }

    function refreshLibrary() {
        if (libraryProc.running)
            return
        libraryPaths = []
        if (KovaState.eco || KovaState.ecoMode)
            return
        libraryProc.running = true
    }

    function setChannel(channel) {
        if (channel !== "stable" && channel !== "main-latest")
            return
        settings.channelText = channel
        run(["kova", "channel", channel])
        KovaState.notify("UPDATE CHANNEL", channel === "main-latest" ? "Rolling KOVA layer from main" : "Stable GitHub releases")
    }

    function setProfile(profile) {
        if (profile !== "auto" && profile !== "eco" && profile !== "balanced" && profile !== "performance")
            return
        if (profile === "auto") {
            KovaState.profileSource = "auto"
        } else {
            KovaState.profile = profile
            KovaState.profileSource = "override"
        }
        run(["kova", "profile", "set", profile])
        KovaState.notify("HARDWARE PROFILE", profile.toUpperCase() + " — sign out and back in to apply")
        refreshInfo()
    }

    function toggleSoftwareRender(on) {
        settings.softwareRender = on
        var target = softwareRenderProc.targetPath
        softwareRenderProc.command = on
            ? ["install", "-Dm644", "/dev/null", target]
            : ["rm", "-f", target]
        softwareRenderProc.running = true
        KovaState.notify("SOFTWARE RENDERING", on ? "Enabled for next session" : "Disabled for next session")
    }

    function toggleWallpaperSync(on) {
        settings.wallpaperSync = on
        KovaState.wallpaperSync = on
        run(["kova-wallpaper", "sync", on ? "on" : "off"])
        KovaState.notify("WALLPAPER PALETTE SYNC", on ? "Adaptive palette enabled" : "Adaptive palette disabled")
    }

    onVisibleChanged: {
        if (visible) {
            syncDraftsFromState()
            refreshInfo()
            refreshLibrary()
        }
    }

    Component.onCompleted: syncDraftsFromState()

    Process {
        id: commandProc
        onExited: refreshDelay.restart()
    }

    Process {
        id: welcomeMarkProc
        command: ["kova-welcome-check", "--mark-shown"]
        onExited: KovaState.welcomeEligible = false
    }

    Process {
        id: softwareRenderProc
        property string targetPath: (Quickshell.env("HOME") || "/tmp") + "/.config/kova/software-render"
        // command is set directly in toggleSoftwareRender with fixed argv args.
        command: ["rm", "-f", targetPath]
    }

    Timer {
        id: refreshDelay
        interval: 350
        repeat: false
        onTriggered: {
            settings.refreshLibrary()
            settings.refreshInfo()
        }
    }

    Process {
        id: libraryProc
        command: ["kova-wall", "list", "--paths", "--limit", "60"]
        stdout: SplitParser {
            onRead: data => {
                if (KovaState.eco || KovaState.ecoMode)
                    return
                const path = String(data).trim()
                if (path.length > 0)
                    settings.libraryPaths = settings.libraryPaths.concat([path])
            }
        }
    }

    Connections {
        target: KovaState
        function onStateRevisionChanged() {
            settings.syncDraftsFromState()
            if (settings.visible) {
                settings.refreshLibrary()
                settings.refreshInfo()
            }
        }
        function onWelcomeRevisionChanged() {
            settings.markWelcomeShown()
        }
    }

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
                id: flick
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

                    WelcomeSection {
                        Layout.fillWidth: true
                        themePresets: settings.themePresets
                        onThemeRequested: preset => settings.setTheme(preset)
                        onNextWallpaperRequested: settings.nextWallpaper()
                        onEcoRequested: checked => settings.setEco(checked)
                        onJumpToThemeLockRequested: flick.contentY = themeLockSection.y
                        onJumpToWallpapersRequested: flick.contentY = wallpaperSection.y
                        onDoctorRequested: {
                            settings.run(["kitty", "-c", "/usr/share/kova/compositor/kitty.conf",
                                          "-e", "sh", "-c", "kova-doctor; echo; exec zsh"])
                        }
                        onWelcomeCleared: {
                            KovaState.welcomeEligible = false
                            KovaState.notify("WELCOME", "Welcome preferences updated")
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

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
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceSm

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

                        KovaButton {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            text: "WELCOME"
                            onClicked: KovaState.requestWelcome()
                        }
                    }

                    // Theme, lockscreen, and wallpaper controls
                    ColumnLayout {
                        id: themeLockSection
                        Layout.fillWidth: true
                        spacing: Tokens.spaceSm

                        Text {
                            text: "THEME & LOCKSCREEN"
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: Tokens.textXs
                            font.bold: true
                            font.letterSpacing: 0.6
                        }

                        Text {
                            text: "Theme Preset"
                            color: Tokens.liveTextPrimary
                            font.family: Tokens.fontSans
                            font.pixelSize: Tokens.textSm
                            font.weight: Font.Medium
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            Repeater {
                                model: settings.themePresets
                                KovaButton {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    text: modelData.label
                                    accent: KovaState.theme === modelData.id
                                    onClicked: settings.setTheme(modelData.id)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            KovaButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                text: "EXTRACT ACCENT"
                                onClicked: settings.extractAccent()
                            }

                            KovaButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 32
                                text: "CLEAR ACCENT"
                                onClicked: settings.clearAccent()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    text: "Eco Mode"
                                    color: Tokens.liveTextPrimary
                                    font.family: Tokens.fontSans
                                    font.pixelSize: Tokens.textSm
                                    font.weight: Font.Medium
                                }

                                Text {
                                    text: "Skip lock blur pre-bake and large wallpaper analysis"
                                    color: Tokens.liveTextMuted
                                    font.family: Tokens.fontMono
                                    font.pixelSize: 9
                                }
                            }

                            KovaToggle {
                                checked: KovaState.ecoMode
                                onToggled: checked => settings.setEco(checked)
                            }
                        }

                        Text {
                            text: "Lockscreen Mode"
                            color: Tokens.liveTextPrimary
                            font.family: Tokens.fontSans
                            font.pixelSize: Tokens.textSm
                            font.weight: Font.Medium
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            Repeater {
                                model: settings.lockModes
                                KovaButton {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    text: modelData.label
                                    accent: KovaState.lockMode === modelData.id
                                    onClicked: settings.setLockMode(modelData.id)
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    text: "Show Clock & Date"
                                    color: Tokens.liveTextPrimary
                                    font.family: Tokens.fontSans
                                    font.pixelSize: Tokens.textSm
                                    font.weight: Font.Medium
                                }

                                Text {
                                    text: "Display the large clock and date on the lock screen"
                                    color: Tokens.liveTextMuted
                                    font.family: Tokens.fontMono
                                    font.pixelSize: 9
                                }
                            }

                            KovaToggle {
                                checked: KovaState.lockShowClock
                                onToggled: checked => settings.applyState("lock.show_clock", checked ? "true" : "false")
                            }
                        }

                        Text {
                            text: "Lockscreen Badge Text"
                            color: Tokens.liveTextPrimary
                            font.family: Tokens.fontSans
                            font.pixelSize: Tokens.textSm
                            font.weight: Font.Medium
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            KovaField {
                                id: badgeField
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                placeholderText: "KOVA"
                                onEdited: settings.badgeDraft = badgeField.text
                                onAccepted: settings.applyBadge()
                            }

                            KovaButton {
                                Layout.preferredWidth: 78
                                Layout.preferredHeight: 40
                                text: "APPLY"
                                onClicked: settings.applyBadge()
                            }
                        }

                        Text {
                            text: "Lockscreen Logo Path"
                            color: Tokens.liveTextPrimary
                            font.family: Tokens.fontSans
                            font.pixelSize: Tokens.textSm
                            font.weight: Font.Medium
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            KovaField {
                                id: logoField
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                placeholderText: "~/.config/kova/lock-logo.png"
                                onEdited: settings.logoDraft = logoField.text
                                onAccepted: settings.applyLogo()
                            }

                            KovaButton {
                                Layout.preferredWidth: 66
                                Layout.preferredHeight: 40
                                text: "APPLY"
                                onClicked: settings.applyLogo()
                            }

                            KovaButton {
                                Layout.preferredWidth: 66
                                Layout.preferredHeight: 40
                                text: "CLEAR"
                                onClicked: settings.clearLogo()
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Missing or corrupt logo files fall back to the badge text; unlock is never blocked."
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

                    // Wallpaper library
                    ColumnLayout {
                        id: wallpaperSection
                        Layout.fillWidth: true
                        spacing: Tokens.spaceSm

                        Text {
                            text: "WALLPAPERS"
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
                                Layout.preferredHeight: 34
                                text: "NEXT WALLPAPER"
                                accent: true
                                onClicked: settings.nextWallpaper()
                            }

                            KovaButton {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                text: "IMPORT TERMWALL"
                                onClicked: settings.importWallpapers()
                            }
                        }

                        Text {
                            text: "Wallpaper Source"
                            color: Tokens.liveTextPrimary
                            font.family: Tokens.fontSans
                            font.pixelSize: Tokens.textSm
                            font.weight: Font.Medium
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            Repeater {
                                model: [
                                    { id: "local", label: "LOCAL" },
                                    { id: "pack", label: "PACK" }
                                ]
                                KovaButton {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    text: modelData.label
                                    accent: KovaState.wallpaperSource === modelData.id
                                    onClicked: settings.setWallpaperSource(modelData.id)
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: !(KovaState.eco || KovaState.ecoMode) && settings.libraryPaths.length > 0
                            text: "LIBRARY // " + settings.libraryPaths.length + " shown"
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                        }

                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 78
                            visible: !(KovaState.eco || KovaState.ecoMode) && settings.libraryPaths.length > 0
                            orientation: ListView.Horizontal
                            spacing: Tokens.spaceSm
                            clip: true
                            model: settings.libraryPaths
                            boundsBehavior: Flickable.StopAtBounds

                            delegate: Rectangle {
                                required property string modelData
                                width: 128
                                height: 74
                                radius: 10
                                color: Tokens.controlFill
                                border.width: Tokens.borderWidth
                                border.color: KovaState.wallpaperPath === modelData
                                              ? Tokens.liveAccentGlow : Tokens.cardBorder
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    source: "file://" + modelData
                                    sourceSize.width: 252
                                    sourceSize.height: 144
                                    asynchronous: true
                                    cache: true
                                    fillMode: Image.PreserveAspectCrop
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: settings.run(["kova-wall", "set", modelData])
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: !(KovaState.eco || KovaState.ecoMode) && settings.libraryPaths.length === 0
                            text: "No local wallpapers indexed yet. Use NEXT WALLPAPER, IMPORT TERMWALL, or sync a pack."
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                        }

                        Text {
                            text: "External Wallpaper Pack (opt-in, sparse)"
                            color: Tokens.liveTextPrimary
                            font.family: Tokens.fontSans
                            font.pixelSize: Tokens.textSm
                            font.weight: Font.Medium
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            KovaField {
                                id: repoField
                                Layout.fillWidth: true
                                Layout.preferredHeight: 40
                                placeholderText: "https://github.com/user/wallpaper-pack"
                                onEdited: settings.repoDraft = repoField.text
                                onAccepted: settings.syncPack()
                            }

                            KovaButton {
                                Layout.preferredWidth: 108
                                Layout.preferredHeight: 40
                                text: "SYNC PACK"
                                onClicked: settings.syncPack()
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Packs are fetched shallow + blobless into ~/.local/share/kova/packs. Check the pack license before use."
                            color: Tokens.liveTextMuted
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                        }
                    }
                }
            }
        }
    }
}
