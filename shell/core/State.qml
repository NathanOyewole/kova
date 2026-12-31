pragma Singleton
import QtQuick

QtObject {
    // the UI State
    property bool drawerOpen: false
    property bool locked: false
    property bool launcherOpen: false
    property bool settingsOpen: false
    property string settingsTab: "appearance"
    property bool powerMenuOpen: false

    // System telemetry (populated by kova-telemetry; neutral until first sample)
    property bool telemetryReady: false
    property int cpuUsage: 0
    property int cpuTemp: -1
    property real memUsed: 0
    property real memTotal: 0
    property real diskUsed: 0
    property real diskTotal: 0
    property string netDown: "--"
    property string netUp: "--"
    property string uptime: "--"

    // Network state (populated by Quickshell.Networking; safe fallbacks for headless)
    readonly property bool wiredConnected: Networking.wiredConnected
    readonly property bool wifiHardware: Networking.wifiHardwareEnabled
    property string gitState: "waiting"
    property string gitRepo: ""
    property string gitBranch: ""
    property int gitModified: 0
    property int gitAhead: 0
    property bool gitDirty: false
    readonly property bool gitReady: telemetryReady && gitState === "ready"

    // Media State
    property bool mediaPlaying: false
    property string mediaTitle: "No Active Track"
    property string mediaArtist: "MPRIS Idle"

    // Wallpaper and adaptive palette sync
    property string wallpaperPath: ""
    property string wallpaperMode: "fill"
    property string wallpaperSource: "local"
    property bool wallpaperSync: true

    // Persistent KOVA state (~/.config/kova/state.json, schema v1)
    property string theme: "mono-obsidian"
    property string accentOverride: ""
    property bool ecoMode: false
    property string lockMode: "dimmed-wallpaper"
    property string lockLogoPath: ""
    property string lockBadgeText: "KOVA"
    property bool lockShowClock: true
    property string packsDefaultRepo: ""
    property string packsBranch: "main"
    property var packsSparseDirs: ["dark"]
    property int lockBgRevision: 0
    property int stateRevision: 0

    // Adaptive hardware profile
    property string profile: "balanced"
    property string profileReason: "detecting"
    property string profileSource: "auto"
    property string compositor: "unknown"
    property int battery: 0
    readonly property bool eco: profile === "eco"
    readonly property bool performance: profile === "performance"

    // Welcome hub nudge state (gate lives in ~/.local/state/kova/welcome.state.json)
    property bool welcomeEligible: false
    property int welcomeRevision: 0

    // Update notification state
    property bool updateAvailable: false
    property string availableVersion: ""
    property string availableTag: ""

    // Transient OSD / toast message
    property bool osdVisible: false
    property string osdTitle: ""
    property string osdDetail: ""
    property string osdTone: "accent"
    property int osdSerial: 0

    function notify(title, detail, tone) {
        osdTitle = String(title || "");
        osdDetail = String(detail || "");
        osdTone = String(tone || "accent");
        osdVisible = true;
        osdSerial += 1;
    }

    // Single entry point for opening the welcome section from the Bar, launcher,
    // settings drawer, or IPC. Refuses to open over ext-session-lock.
    function requestWelcome() {
        if (locked)
            return;
        drawerOpen = false;
        launcherOpen = false;
        powerMenuOpen = false;
        settingsOpen = true;
        welcomeRevision += 1;
    }
}
