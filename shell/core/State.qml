pragma Singleton
import QtQuick

QtObject {
  // the UI State
  property bool drawerOpen: false
  property bool locked: false
  property bool launcherOpen: false
  property bool settingsOpen: false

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

  // Optional Git state for a repository at $HOME (requires git)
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
  property bool wallpaperSync: true

  // Adaptive hardware profile
  property string profile: "balanced"
  property string profileReason: "detecting"
  property string profileSource: "auto"
  property string compositor: "unknown"
  property int battery: 0
  readonly property bool eco: profile === "eco"
  readonly property bool performance: profile === "performance"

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
    osdTitle = String(title || "")
    osdDetail = String(detail || "")
    osdTone = String(tone || "accent")
    osdVisible = true
    osdSerial += 1
  }
}
