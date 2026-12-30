import QtQuick
import Quickshell
import Quickshell.Io
import "modules"
import "core"
import "theme"

ShellRoot {
    // Desktop backdrop on the Wayland background layer.
    Background {}

    // Floating translucent top status strip.
    Bar {}

    // Pond-inspired floating command drawer.
    Drawer {}
    LockScreen {}

    // Overlay surfaces: toast/OSD, app launcher, settings.
    Osd {}
    Launcher {}
    Settings {}

    // Live C++ Telemetry Streamer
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
                    KovaState.uptime = s.uptime
                    KovaState.netDown = s.netDown
                    KovaState.netUp = s.netUp
                    KovaState.gitState = s.gitState || "unavailable"
                    KovaState.gitRepo = s.gitRepo || ""
                    KovaState.gitBranch = s.gitBranch || ""
                    KovaState.gitModified = s.gitModified || 0
                    KovaState.gitAhead = s.gitAhead || 0
                    KovaState.gitDirty = Boolean(s.gitDirty)
                    if (s.profile)
                        KovaState.profile = s.profile
                    if (s.profileReason)
                        KovaState.profileReason = s.profileReason
                    if (s.profileSource)
                        KovaState.profileSource = s.profileSource
                    if (s.compositor && s.compositor !== "unknown")
                        KovaState.compositor = s.compositor
                    if (s.battery !== undefined)
                        KovaState.battery = s.battery
                    KovaState.telemetryReady = true
                } catch (e) {
                    console.warn("Telemetry parse error", e)
                }
            }
        }
    }

    // Lightweight update check (silent when offline or unauthenticated).
    Process {
        id: updateProc
        command: ["/usr/local/bin/kova", "check-update"]
        stdout: SplitParser {
            onRead: data => {
                const clean = String(data).replace(/\x1b\[[0-9;]*m/g, "")
                if (clean.includes("AVAILABLE :")) {
                    const part = clean.split("AVAILABLE :")[1].trim()
                    const tokens = part.split(/\s+/)
                    KovaState.availableVersion = tokens[0] || ""
                    const open = part.indexOf("(")
                    const close = part.lastIndexOf(")")
                    if (open >= 0 && close > open)
                        KovaState.availableTag = part.substring(open + 1, close)
                } else if (clean.includes("update available")) {
                    const wasAvailable = KovaState.updateAvailable
                    KovaState.updateAvailable = true
                    if (!wasAvailable) {
                        KovaState.notify("KOVA UPDATE AVAILABLE",
                                         "Version " + KovaState.availableVersion +
                                         (KovaState.availableTag ? " (" + KovaState.availableTag + ")" : ""),
                                         "accent")
                    }
                } else if (clean.includes("up to date")) {
                    KovaState.updateAvailable = false
                }
            }
        }
    }

    function checkUpdates() {
        if (updateProc.running)
            return
        KovaState.updateAvailable = false
        updateProc.running = true
    }

    Timer {
        interval: 4000
        running: true
        repeat: false
        onTriggered: checkUpdates()
    }

    Timer {
        interval: 6 * 60 * 60 * 1000
        running: true
        repeat: true
        onTriggered: checkUpdates()
    }

    // Keybind IPC hook (trigger via: qs -p /usr/share/kova/shell ipc call kova <function>)
    IpcHandler {
        target: "kova"

        function toggleDrawer(): void {
            KovaState.launcherOpen = false
            KovaState.settingsOpen = false
            KovaState.drawerOpen = !KovaState.drawerOpen
        }

        function toggleLauncher(): void {
            KovaState.drawerOpen = false
            KovaState.settingsOpen = false
            KovaState.launcherOpen = !KovaState.launcherOpen
        }

        function toggleSettings(): void {
            KovaState.drawerOpen = false
            KovaState.launcherOpen = false
            KovaState.settingsOpen = !KovaState.settingsOpen
        }

        function lock(): void {
            KovaState.drawerOpen = false
            KovaState.launcherOpen = false
            KovaState.settingsOpen = false
            KovaState.locked = true
        }

        function unlock(): void {
            KovaState.locked = false
        }

        function checkUpdate(): void {
            checkUpdates()
            KovaState.notify("CHECKING UPDATES", "Querying Arch and KOVA update channels")
        }

        function notify(title: string, detail: string): void {
            KovaState.notify(title, detail)
        }

        // Wallpaper/Theme IPC — called by kova-wallpaper for live palette updates
        function updateWallpaper(wallpaperPath: string): void {
            KovaState.wallpaperPath = wallpaperPath
            themeFile.reload()
        }
    }

    // Restore the selected wallpaper across shell restarts.
    FileView {
        id: currentWallpaperFile
        path: Quickshell.env("HOME") + "/.local/state/kova/current-wallpaper"
        watchChanges: true
        preload: true

        onFileChanged: reload()
        onLoaded: {
            const wall = text().trim()
            if (wall.length > 0)
                KovaState.wallpaperPath = wall
        }
        onLoadFailed: {
            // No wallpaper state yet, use the default backdrop
        }
    }

    // Live theme.json watcher for adaptive wallpaper palette sync
    FileView {
        id: themeFile
        path: Quickshell.env("HOME") + "/.local/state/kova/theme.json"
        watchChanges: true
        preload: true

        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text())
                if (data.colors) {
                    Tokens.applyTheme(data.colors)
                }
            } catch (e) {
                // Invalid JSON, use default tokens
            }
        }
        onLoadFailed: {
            // File may not exist yet, that's ok
        }
    }
}
