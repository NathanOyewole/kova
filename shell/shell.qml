import Quickshell
import Quickshell.Io
import "modules"
import "core"

ShellRoot {
    // Persistent 30px top status strip
    Bar {}

    // Frosted glass slide-out command drawer
    Drawer {}

    // Live C++ Telemetry Streamer
    Process {
      id: telemetryProc
      command: [Qt.resolvedUrl("../core/kova-telemetry").toString().replace("file://", "")]
      running: true

      stdout: SplitParser {
        onRead: data => {
          try {
            const stats = JSON.parse(data)
            State.cpuUsage = stats.cpu
            State.memUsed = stats.memUsed
            State.memTotal = stats.memTotal
            State.diskUsed = stats.diskUsed
            State.diskTotal = stats.diskTotal
            State.uptime = stats.uptime
          } catch (e) {
            console.warn("Telemetry parse error", e)
          }
        }
      }
    }

    // Keybind IPC hook (trigger via: qs ipc call kova toggleDrawer)
    IpcHandler {
      target: "kova"

      function toggleDrawer(): void {
        State.drawerOpen = !State.drawerOpen
      }
    }
  }

