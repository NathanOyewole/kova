import QtQuick
import Quickshell
import Quickshell.Io
import "modules"
import "core"
import "theme"

pragma ComponentBehavior: Bound

ShellRoot {
    // Desktop backdrop on the Wayland background layer.
    Background {}

    // Top floating island bar (reserves 52px exclusive zone).
    Bar {}

    // Pond-inspired floating command drawer.
    Drawer {}
    LockScreen {}

    // Overlay surfaces: toast/OSD, app launcher, settings.
    Osd {}
    Launcher {}
    Settings {}
    PowerMenu {}

    // Live C++ Telemetry Streamer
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
                    KovaState.uptime = s.uptime;
                    KovaState.netDown = s.netDown;
                    KovaState.netUp = s.netUp;
                    KovaState.gitState = s.gitState || "unavailable";
                    KovaState.gitRepo = s.gitRepo || "";
                    KovaState.gitBranch = s.gitBranch || "";
                    KovaState.gitModified = s.gitModified || 0;
                    KovaState.gitAhead = s.gitAhead || 0;
                    KovaState.gitDirty = Boolean(s.gitDirty);
                    if (s.profile)
                        KovaState.profile = s.profile;
                    if (s.profileReason)
                        KovaState.profileReason = s.profileReason;
                    if (s.profileSource)
                        KovaState.profileSource = s.profileSource;
                    if (s.compositor && s.compositor !== "unknown")
                        KovaState.compositor = s.compositor;
                    if (s.battery !== undefined)
                        KovaState.battery = s.battery;
                    KovaState.telemetryReady = true;
                } catch (e) {
                    console.warn("Telemetry parse error", e);
                }
            }
        }
    }

    // Apply persisted KOVA state (theme, wallpaper, lock pre-bake) on startup.
    Process {
        id: initialApplyProc
        command: ["kova-apply"]
        running: true
    }

    // Quiet welcome check at startup (no polling loop; refreshed on demand).
    Process {
        id: welcomeCheckProc
        command: ["kova-welcome-check"]
        stdout: SplitParser {
            onRead: data => {
                const line = String(data).trim();
                if (line.length > 0)
                    KovaState.welcomeEligible = (line === "SHOW");
            }
        }
        running: true
    }

    // Lightweight update check (silent when offline or unauthenticated).
    Process {
        id: updateProc
        command: ["/usr/local/bin/kova", "check-update"]
        stdout: SplitParser {
            onRead: data => {
                const clean = String(data).replace(/\x1b\[[0-9;]*m/g, "");
                if (clean.includes("AVAILABLE :")) {
                    const part = clean.split("AVAILABLE :")[1].trim();
                    const tokens = part.split(/\s+/);
                    KovaState.availableVersion = tokens[0] || "";
                    const open = part.indexOf("(");
                    const close = part.lastIndexOf(")");
                    if (open >= 0 && close > open)
                        KovaState.availableTag = part.substring(open + 1, close);
                } else if (clean.includes("update available")) {
                    const wasAvailable = KovaState.updateAvailable;
                    KovaState.updateAvailable = true;
                    if (!wasAvailable) {
                        KovaState.notify("KOVA UPDATE AVAILABLE", "Version " + KovaState.availableVersion + (KovaState.availableTag ? " (" + KovaState.availableTag + ")" : ""), "accent");
                    }
                } else if (clean.includes("up to date")) {
                    KovaState.updateAvailable = false;
                }
            }
        }
    }

    function checkUpdates() {
        if (updateProc.running)
            return;
        KovaState.updateAvailable = false;
        updateProc.running = true;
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
            KovaState.launcherOpen = false;
            KovaState.settingsOpen = false;
            KovaState.drawerOpen = !KovaState.drawerOpen;
        }

        function toggleLauncher(): void {
            KovaState.drawerOpen = false;
            KovaState.settingsOpen = false;
            KovaState.launcherOpen = !KovaState.launcherOpen;
        }

        function toggleSettings(): void {
            KovaState.drawerOpen = false;
            KovaState.launcherOpen = false;
            KovaState.settingsOpen = !KovaState.settingsOpen;
        }

        function openWelcome(): void {
            KovaState.requestWelcome();
        }

        function lock(): void {
            KovaState.drawerOpen = false;
            KovaState.launcherOpen = false;
            KovaState.settingsOpen = false;
            KovaState.locked = true;
        }

        function unlock(): void {
            if (Quickshell.env("KOVA_ALLOW_IPC_UNLOCK") === "1") {
                KovaState.locked = false;
            } else {
                KovaState.notify("UNLOCK BLOCKED", "Use PAM or set KOVA_ALLOW_IPC_UNLOCK=1");
            }
        }

        function checkUpdate(): void {
            checkUpdates();
            KovaState.notify("CHECKING UPDATES", "Querying Arch and KOVA update channels");
        }

        function notify(title: string, detail: string): void {
            KovaState.notify(title, detail);
        }

        function ping(): void {
        }

        function refreshState(): void {
            stateFile.reload();
            currentWallpaperFile.reload();
            themeFile.reload();
            KovaState.lockBgRevision += 1;
            KovaState.stateRevision += 1;
            if (!welcomeCheckProc.running)
                welcomeCheckProc.running = true;
        }

        // Wallpaper/Theme IPC — called by kova-wallpaper for live palette updates
        function updateWallpaper(wallpaperPath: string): void {
            KovaState.wallpaperPath = wallpaperPath;
            themeFile.reload();
        }
    }

    // Persistent state.json (schema v1) — source of truth for theme, wallpaper,
    // lock branding, packs, and eco mode. kova-apply writes changes atomically.
    FileView {
        id: stateFile
        path: Quickshell.env("HOME") + "/.config/kova/state.json"
        watchChanges: true
        preload: true

        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (data.version !== 1)
                    return;
                KovaState.theme = String(data.theme || "mono-obsidian");
                KovaState.accentOverride = data.accent_override ? String(data.accent_override) : "";
                KovaState.ecoMode = Boolean(data.eco_mode);
                const wall = data.wallpaper || {};
                KovaState.wallpaperPath = String(wall.path || "");
                KovaState.wallpaperMode = String(wall.mode || "fill");
                KovaState.wallpaperSource = String(wall.source || "local");
                const lock = data.lock || {};
                KovaState.lockMode = String(lock.mode || "dimmed-wallpaper");
                KovaState.lockLogoPath = String(lock.logo_path || "");
                KovaState.lockBadgeText = String(lock.badge_text || "KOVA");
                KovaState.lockShowClock = lock.show_clock !== false;
                const packs = data.packs || {};
                KovaState.packsDefaultRepo = String(packs.default_repo || "");
                KovaState.packsBranch = String(packs.branch || "main");
                KovaState.packsSparseDirs = Array.isArray(packs.sparse_dirs) ? packs.sparse_dirs : ["dark"];
                KovaState.stateRevision += 1;
                KovaState.lockBgRevision += 1;
                themeFile.reload();
            } catch (e) {
                console.warn("state.json parse error", e);
            }
        }
        onLoadFailed: {
            // No state yet; defaults remain active until kova-apply initializes it.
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
            const wall = text().trim();
            if (wall.length > 0)
                KovaState.wallpaperPath = wall;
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
                const data = JSON.parse(text());
                if (data.colors) {
                    Tokens.applyTheme(data.colors);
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
