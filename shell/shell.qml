import Quickshell
import Quickshell.Io
import "modules"
import "core"

ShellRoot {
    // Persistent 30px top status strip
    Bar {}

    // Frosted glass slide-out command drawer
    Drawer {}

    // Keybind IPC hook (trigger via: qs ipc call kova toggleDrawer)
    IpcHandler {
        target: "kova"

        function toggleDrawer(): void {
            State.drawerOpen = !State.drawerOpen
        }
    }
}

