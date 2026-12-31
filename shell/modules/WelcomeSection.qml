import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../core"
import "../theme"
import "../components"

// Compact "Get Started" section rendered inside the existing Settings drawer.
// It intentionally does not create a new overlay layer or duplicate the full
// theme/wallpaper controls below; quick actions delegate to Settings via signals.
ColumnLayout {
    id: welcome

    property var themePresets: []
    property var bundles: []
    property var selectedIds: []
    property string previewText: ""
    property string statusText: ""
    property bool loadingBundles: true
    property bool catalogAvailable: false

    signal themeRequested(string preset)
    signal nextWallpaperRequested()
    signal ecoRequested(bool checked)
    signal jumpToThemeLockRequested()
    signal jumpToWallpapersRequested()
    signal doctorRequested()
    signal welcomeCleared()

    spacing: Tokens.spaceSm

    function isSelected(id) {
        return selectedIds.indexOf(id) >= 0
    }

    function setSelected(id, enabled) {
        const next = []
        for (let i = 0; i < selectedIds.length; i++) {
            if (selectedIds[i] !== id)
                next.push(selectedIds[i])
        }
        if (enabled)
            next.push(id)
        selectedIds = next
    }

    function appendOutput(line) {
        const text = String(line)
        if (text.length === 0)
            return
        previewText = previewText.length > 0 ? previewText + "\n" + text : text
    }

    function refreshBundles() {
        if (listProc.running)
            return
        loadingBundles = true
        listProc.running = true
    }

    function previewBundle(id) {
        if (previewProc.running)
            return
        previewText = ""
        statusText = ""
        previewProc.command = ["kova-pkg", "preview", id]
        previewProc.running = true
    }

    function dryRunSelected() {
        if (dryRunProc.running || selectedIds.length === 0)
            return
        previewText = ""
        statusText = "Dry run plan (no privilege escalation or network access)"
        const args = ["kova-pkg", "install", "--dry-run"]
        for (let i = 0; i < selectedIds.length; i++)
            args.push(selectedIds[i])
        dryRunProc.command = args
        dryRunProc.running = true
    }

    function installSelected() {
        if (installProc.running || selectedIds.length === 0)
            return
        const args = ["kitty", "-c", "/usr/share/kova/compositor/kitty.conf",
                      "-e", "kova-pkg", "install"]
        for (let i = 0; i < selectedIds.length; i++)
            args.push(selectedIds[i])
        installProc.command = args
        installProc.running = true
        statusText = "Opened installer terminal for: " + selectedIds.join(", ")
    }

    function completeWelcome() {
        if (actionProc.running)
            return
        statusText = "Marking setup complete..."
        actionProc.command = ["kova-welcome-check", "--complete"]
        actionProc.running = true
    }

    function dismissWelcome() {
        if (actionProc.running)
            return
        statusText = "Saving welcome preference..."
        actionProc.command = ["kova-welcome-check", "--dismiss"]
        actionProc.running = true
    }

    Component.onCompleted: refreshBundles()

    Connections {
        target: KovaState
        function onStateRevisionChanged() {
            // User bundle manifests may have changed; refresh the catalog when open.
            if (!listProc.running)
                welcome.refreshBundles()
        }
    }

    Process {
        id: listProc
        command: ["kova-pkg", "list", "--json"]
        stdout: SplitParser {
            onRead: data => {
                const line = String(data).trim()
                if (line.length === 0)
                    return
                try {
                    const payload = JSON.parse(line)
                    welcome.bundles = Array.isArray(payload.bundles) ? payload.bundles : []
                    welcome.catalogAvailable = true
                } catch (e) {
                    welcome.bundles = []
                    welcome.catalogAvailable = false
                }
            }
        }
        onExited: welcome.loadingBundles = false
    }

    Process {
        id: previewProc
        stdout: SplitParser { onRead: data => welcome.appendOutput(data) }
        stderr: SplitParser { onRead: data => welcome.appendOutput(data) }
        onExited: {
            if (welcome.previewText.length === 0)
                welcome.previewText = "Preview unavailable."
        }
    }

    Process {
        id: dryRunProc
        stdout: SplitParser { onRead: data => welcome.appendOutput(data) }
        stderr: SplitParser { onRead: data => welcome.appendOutput(data) }
        onExited: {
            if (welcome.previewText.length === 0)
                welcome.previewText = "Dry run produced no output."
        }
    }

    Process {
        id: installProc
        onExited: welcome.statusText = "Installer terminal closed. Run Doctor if verification is needed."
    }

    Process {
        id: actionProc
        onExited: {
            welcome.statusText = "Welcome preference saved."
            welcome.welcomeCleared()
        }
    }

    Text {
        text: "GET STARTED"
        color: Tokens.liveTextMuted
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
        font.bold: true
        font.letterSpacing: 0.6
    }

    Text {
        Layout.fillWidth: true
        text: "Install starter bundles, switch your look in a few clicks, and keep the important keybinds close."
        color: Tokens.liveTextSecondary
        font.family: Tokens.fontSans
        font.pixelSize: Tokens.textSm
        wrapMode: Text.WordWrap
    }

    // --- Starter bundles -------------------------------------------------
    Text {
        text: "STARTER BUNDLES"
        color: Tokens.liveTextMuted
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
        font.bold: true
        font.letterSpacing: 0.6
    }

    Text {
        Layout.fillWidth: true
        visible: !welcome.catalogAvailable && !welcome.loadingBundles
        text: "Bundle catalog unavailable (kova-pkg not found or manifests invalid)."
        color: Tokens.liveTextMuted
        font.family: Tokens.fontMono
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

    Repeater {
        model: welcome.bundles
        Rectangle {
            required property var modelData
            Layout.fillWidth: true
            implicitHeight: bundleRow.implicitHeight + 14
            radius: 10
            color: Tokens.controlFill
            border.width: Tokens.borderWidth
            border.color: welcome.isSelected(modelData.id) ? Tokens.liveAccentGlow : Tokens.cardBorder

            RowLayout {
                id: bundleRow
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    margins: 7
                }
                spacing: Tokens.spaceSm

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        text: modelData.name
                        color: Tokens.liveTextPrimary
                        font.family: Tokens.fontSans
                        font.pixelSize: Tokens.textSm
                        font.weight: Font.Medium
                    }

                    Text {
                        Layout.fillWidth: true
                        text: modelData.summary || ""
                        color: Tokens.liveTextMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: 9
                        elide: Text.ElideRight
                    }

                    Text {
                        text: "pacman " + ((modelData.pacman || []).length) +
                              "  ·  flatpak " + ((modelData.flatpak || []).length) +
                              "  ·  aur " + ((modelData.aur_optional || []).length)
                        color: Tokens.liveTextMuted
                        font.family: Tokens.fontMono
                        font.pixelSize: 9
                    }
                }

                KovaButton {
                    Layout.preferredWidth: 68
                    Layout.preferredHeight: 28
                    text: "PREVIEW"
                    onClicked: welcome.previewBundle(modelData.id)
                }

                KovaToggle {
                    checked: welcome.isSelected(modelData.id)
                    onToggled: checked => welcome.setSelected(modelData.id, checked)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spaceSm

        KovaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            text: "DRY RUN SELECTED"
            interactive: welcome.selectedIds.length > 0
            onClicked: welcome.dryRunSelected()
        }

        KovaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            text: "INSTALL SELECTED"
            accent: true
            interactive: welcome.selectedIds.length > 0
            onClicked: welcome.installSelected()
        }
    }

    Rectangle {
        Layout.fillWidth: true
        visible: welcome.previewText.length > 0 || welcome.statusText.length > 0
        implicitHeight: welcomeOutput.implicitHeight + 16
        radius: 10
        color: Tokens.controlFill
        border.width: Tokens.borderWidth
        border.color: Tokens.cardBorder

        ColumnLayout {
            id: welcomeOutput
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: 8
            }
            spacing: 4

            Text {
                Layout.fillWidth: true
                visible: welcome.statusText.length > 0
                text: welcome.statusText
                color: Tokens.liveAccent
                font.family: Tokens.fontMono
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }

            Text {
                Layout.fillWidth: true
                visible: welcome.previewText.length > 0
                text: welcome.previewText
                color: Tokens.liveTextSecondary
                font.family: Tokens.fontMono
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }
        }
    }

    Text {
        Layout.fillWidth: true
        text: "Install opens a visible terminal so package prompts stay honest. Optional AUR packages stay skipped unless requested there."
        color: Tokens.liveTextMuted
        font.family: Tokens.fontMono
        font.pixelSize: 9
        wrapMode: Text.WordWrap
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

    // --- 60-second rice ------------------------------------------------
    Text {
        text: "60-SECOND RICE"
        color: Tokens.liveTextMuted
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
        font.bold: true
        font.letterSpacing: 0.6
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spaceXs

        Repeater {
            model: welcome.themePresets
            KovaButton {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                text: modelData.label
                accent: KovaState.theme === modelData.id
                onClicked: welcome.themeRequested(modelData.id)
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spaceSm

        KovaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            text: "NEXT WALLPAPER"
            accent: true
            onClicked: welcome.nextWallpaperRequested()
        }

        KovaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            text: "WALLPAPERS"
            onClicked: welcome.jumpToWallpapersRequested()
        }

        KovaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            text: "LOCK CONTROLS"
            onClicked: welcome.jumpToThemeLockRequested()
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
                text: "Lighter lock background and fewer shell effects"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: 9
            }
        }

        KovaToggle {
            checked: KovaState.ecoMode
            onToggled: checked => welcome.ecoRequested(checked)
        }
    }

    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: Tokens.borderWidth; color: Tokens.cardBorder }

    // --- Know your machine ---------------------------------------------
    Text {
        text: "KNOW YOUR MACHINE"
        color: Tokens.liveTextMuted
        font.family: Tokens.fontMono
        font.pixelSize: Tokens.textXs
        font.bold: true
        font.letterSpacing: 0.6
    }

    Text {
        Layout.fillWidth: true
        text: "SUPER+Space Drawer  ·  SUPER+D Launcher  ·  SUPER+Enter Terminal\n" +
              "SUPER+, Settings  ·  SUPER+Esc Lock  ·  ALT+W TermWall  ·  ALT+Shift+W Next Wall"
        color: Tokens.liveTextSecondary
        font.family: Tokens.fontMono
        font.pixelSize: 9
        lineHeight: 1.35
        wrapMode: Text.WordWrap
    }

    KovaButton {
        Layout.fillWidth: true
        Layout.preferredHeight: 32
        text: "RUN DOCTOR"
        onClicked: welcome.doctorRequested()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Tokens.spaceSm

        KovaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            text: "MARK SETUP COMPLETE"
            accent: true
            onClicked: welcome.completeWelcome()
        }

        KovaButton {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            text: "DON'T SHOW AGAIN"
            danger: true
            onClicked: welcome.dismissWelcome()
        }
    }
}
