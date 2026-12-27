pragma Singleton
import QtQuick

QtObject {
  // the UI State
  property bool drawerOpen: false
  property bool locked: false
  property bool launcherOpen: false
  property bool settingsOpen: false

  // the System Telemetry (my 8GB RAM / 128GB SSD baseline)
  property int cpuUsage: 24
  property int cpuTemp: 48
  property real memUsed: 3.1
  property real memTotal: 8.0
  property real diskUsed: 18.4
  property real diskTotal: 128.0
  property string netDown: "2.4MB/s"
  property string netUp: "840KB/s"
  property string uptime: "04D 12H 38M"

  // Development / Git State
  property string gitRepo: "kova"
  property string gitBranch: "main"
  property int gitModified: 2
  property int gitAhead: 1
  property bool gitDirty: true

  // Media State
  property bool mediaPlaying: false
  property string mediaTitle: "No Active Track"
  property string mediaArtist: "MPRIS Idle"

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
