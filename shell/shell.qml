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
        readonly property string home: Quickshell.env("HOME")
        command: [home + "/kova/core/kova-telemetry", home + "/kova"]
        running: true


      stdout: SplitParser {
        onRead: data => {
          try {
            const stats = JSON.parse(data)
            State.cpuUsage = s.cpu
            State.cpuTemp = s.cpuTemp
            State.memUsed = s.memUsed
            State.memTotal = s.memTotal
            State.diskUsed = s.diskUsed
            State.diskTotal = s.diskTotal
            State.uptime = s.uptime
            State.netDown = s.netDown
            State.netUp = s.netUp
            State.gitRepo = s.gitRepo
            State.gitBranch = s.gitBranch
            State.gitModified = s.gitModified
            State.gitAhead = s.gitAhead
            State.gitDirty = s.gitDirty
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

