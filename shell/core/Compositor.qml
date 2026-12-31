pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Compositor abstraction so the KOVA shell works identically under Hyprland
// and Niri. Niri has no first-class Quickshell module in 0.3.x, so workspace
// state is polled from `niri msg --json workspaces`.
QtObject {
    id: root

    readonly property bool isHyprland: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "").length > 0
    readonly property bool isNiri: !isHyprland && (Quickshell.env("NIRI_SOCKET") || "").length > 0
    readonly property string name: isHyprland ? "hyprland" : isNiri ? "niri" : "unknown"

    property int niriActive: 1
    property var niriOccupied: ({})
    property var niriWorkspaces: []

    readonly property int activeWorkspace: {
        if (isHyprland)
            return Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1;
        if (isNiri)
            return niriActive;
        return 1;
    }

    readonly property var occupiedWorkspaces: {
        const map = {};
        if (isHyprland) {
            const list = Hyprland.workspaces ? Hyprland.workspaces.values : [];
            for (let i = 0; i < list.length; i++) {
                const ws = list[i];
                if (ws && ws.id >= 1 && ws.id <= 5)
                    map[ws.id] = true;
            }
            return map;
        }
        if (isNiri)
            return niriOccupied;
        return map;
    }

    function switchWorkspace(id) {
        if (id < 1)
            return;
        if (isHyprland) {
            Hyprland.dispatch("workspace " + id);
        } else if (isNiri) {
            niriFocus.command = ["niri", "msg", "action", "focus-workspace", String(id)];
            niriFocus.running = true;
        }
    }

    function refreshNiri() {
        if (!isNiri || niriPoll.running)
            return;
        niriPoll.command = ["niri", "msg", "--json", "workspaces"];
        niriPoll.running = true;
    }

    function parseNiri(text) {
        try {
            const list = JSON.parse(text);
            if (!Array.isArray(list))
                return;
            const occupied = {};
            let active = root.niriActive;
            for (let i = 0; i < list.length; i++) {
                const ws = list[i];
                const idx = Number(ws.idx !== undefined ? ws.idx : ws.id);
                if (!Number.isFinite(idx) || idx < 1)
                    continue;
                if (ws.active_window_id !== undefined && ws.active_window_id !== null)
                    occupied[idx] = true;
                else if (ws.windows && ws.windows.length > 0)
                    occupied[idx] = true;
                if (ws.is_focused || ws.is_active)
                    active = idx;
            }
            root.niriOccupied = occupied;
            root.niriWorkspaces = list;
            root.niriActive = active;
        } catch (e) {
            console.warn("niri workspace parse error", e);
        }
    }

    property Process niriFocus: Process {
        id: niriFocusProc
    }

    property Process niriPoll: Process {
        id: niriPollProc
        stdout: StdioCollector {
            onStreamFinished: root.parseNiri(text)
        }
    }

    property Timer niriTimer: Timer {
        id: niriPollTimer
        interval: 1000
        running: root.isNiri
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshNiri()
    }
}
