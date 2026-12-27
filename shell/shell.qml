import Quickshell
import Quickshell.Io
import "modules"
import "core"

ShellRoot {
    // Desktop backdrop on the Wayland background layer.
    Background {}

    // Floating translucent top status strip.
    Bar {}

    // Pond-inspired floating command drawer.
    Drawer {}
    LockScreen {}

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
                    KovaState.gitRepo = s.gitRepo
                    KovaState.gitBranch = s.gitBranch
                    KovaState.gitModified = s.gitModified
                    KovaState.gitAhead = s.gitAhead
                    KovaState.gitDirty = s.gitDirty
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
            KovaState.drawerOpen = !KovaState.drawerOpen
        }

        function lock(): void {
            KovaState.drawerOpen = false
            KovaState.locked = true
        }
    }
}
