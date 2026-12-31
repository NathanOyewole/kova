import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../theme"
import "../core"
import "../components"

PanelWindow {
    id: launcher

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    color: "#66000000"
    visible: KovaState.launcherOpen
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "kova-launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.exclusionMode: ExclusionMode.Ignore

    property string query: ""
    property int selectedIndex: 0
    readonly property int pageSize: 8

    function entryValue(app, key) {
        if (!app.entries)
            return "";
        const entries = app.entries;
        if (typeof entries.value === "function") {
            const value = entries.value(key);
            return value === undefined || value === null ? "" : String(value);
        }
        if (entries[key] !== undefined)
            return String(entries[key]);
        const lower = key.toLowerCase();
        for (const candidate in entries) {
            if (candidate.toLowerCase() === lower)
                return String(entries[candidate] || "");
        }
        return "";
    }

    function splitDesktopList(value) {
        const out = [];
        const parts = String(value || "").split(";");
        for (let i = 0; i < parts.length; i++) {
            const item = parts[i].trim().toUpperCase();
            if (item.length > 0)
                out.push(item);
        }
        return out;
    }

    function currentDesktops() {
        const raw = Quickshell.env("XDG_CURRENT_DESKTOP") || "KOVA";
        const parts = raw.split(/[;:]/);
        const out = [];
        for (let i = 0; i < parts.length; i++) {
            const item = parts[i].trim().toUpperCase();
            if (item.length > 0)
                out.push(item);
        }
        if (out.indexOf("KOVA") < 0)
            out.push("KOVA");
        return out;
    }

    function isVisibleApp(app) {
        if (!app || app.noDisplay || app.hidden || !app.name || app.name.length === 0)
            return false;
        const id = String(app.id || "").toLowerCase();
        const name = String(app.name || "").toLowerCase();
        // Xfce ships helper utilities that are not useful in a standalone
        // launcher and otherwise clutter the application list.
        if (id === "xfce4-about.desktop" || id === "thunar-bulk-rename.desktop")
            return false;
        if (name === "about xfce" || name === "bulk rename")
            return false;
        const categories = app.categories || [];
        for (let i = 0; i < categories.length; i++) {
            const category = String(categories[i] || "").toLowerCase();
            if (category === "x-xfce" || category === "x-xfce-toplevel")
                return false;
        }
        const desktops = currentDesktops();
        const onlyShowIn = splitDesktopList(entryValue(app, "OnlyShowIn"));
        if (onlyShowIn.length > 0) {
            let supported = false;
            for (let i = 0; i < onlyShowIn.length; i++) {
                if (desktops.indexOf(onlyShowIn[i]) >= 0) {
                    supported = true;
                    break;
                }
            }
            if (!supported)
                return false;
        }
        const notShowIn = splitDesktopList(entryValue(app, "NotShowIn"));
        for (let i = 0; i < notShowIn.length; i++) {
            if (desktops.indexOf(notShowIn[i]) >= 0)
                return false;
        }
        return true;
    }

    property var allApps: {
        const src = DesktopEntries.applications.values;
        const out = [];
        for (let i = 0; i < src.length; i++) {
            if (isVisibleApp(src[i]))
                out.push(src[i]);
        }
        return out;
    }

    readonly property var builtins: [
        {
            name: "KOVA Welcome",
            detail: "Get started, install bundles, and run diagnostics",
            cmd: "kova-hello"
        },
        {
            name: "KOVA Settings",
            detail: "Open system control panel",
            cmd: "qs -p /usr/share/kova/shell ipc call kova toggleSettings"
        },
        {
            name: "Take Screenshot",
            detail: "Capture a region with grim + slurp",
            cmd: "kova-screenshot"
        },
        {
            name: "Check Updates",
            detail: "Check Arch and KOVA update channels",
            cmd: "qs -p /usr/share/kova/shell ipc call kova checkUpdate"
        },
        {
            name: "Terminal",
            detail: "Open kitty",
            cmd: "kitty -c /usr/share/kova/compositor/kitty.conf"
        },
        {
            name: "Lock Session",
            detail: "Lock the KOVA desktop",
            cmd: "qs -p /usr/share/kova/shell ipc call kova lock"
        }
    ]

    readonly property var filtered: {
        const q = launcher.query.trim().toLowerCase();
        const out = [];
        for (let i = 0; i < builtins.length; i++) {
            const b = builtins[i];
            if (q.length === 0 || b.name.toLowerCase().includes(q) || b.detail.toLowerCase().includes(q))
                out.push({
                    name: b.name,
                    detail: b.detail,
                    cmd: b.cmd,
                    app: null
                });
        }
        const apps = [];
        for (let i = 0; i < launcher.allApps.length; i++) {
            const app = launcher.allApps[i];
            const haystack = (app.name + " " + (app.genericName || "") + " " + (app.comment || "")).toLowerCase();
            if (q.length === 0 || haystack.includes(q))
                apps.push(app);
        }
        apps.sort(function (a, b) {
            return a.name.localeCompare(b.name);
        });
        for (let i = 0; i < apps.length; i++) {
            out.push({
                name: apps[i].name,
                detail: apps[i].genericName || apps[i].comment || "Application",
                cmd: "",
                app: apps[i]
            });
        }
        return out;
    }

    onVisibleChanged: {
        if (visible) {
            query = "";
            selectedIndex = 0;
            Qt.callLater(function () {
                searchField.focusEditor();
            });
        }
    }

    onSelectedIndexChanged: Qt.callLater(scrollToSelected)

    function launch(item) {
        if (!item)
            return;
        KovaState.launcherOpen = false;
        if (item.app) {
            item.app.execute();
        } else if (item.cmd) {
            launcherProc.command = ["sh", "-c", item.cmd];
            launcherProc.running = true;
        }
    }

    function moveSelection(delta) {
        const count = filtered.length;
        if (count === 0)
            return;
        selectedIndex = Math.max(0, Math.min(count - 1, selectedIndex + delta));
    }

    function scrollToSelected() {
        if (resultsList.count === 0 || selectedIndex < 0)
            return;
        resultsList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    Process {
        id: launcherProc
    }

    MouseArea {
        anchors.fill: parent
        onClicked: KovaState.launcherOpen = false
    }

    KovaPanel {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(60, parent.height * 0.16)
        width: 580
        implicitHeight: Math.min(560, contentCol.implicitHeight + Tokens.spaceLg * 2)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: mouse => mouse.accepted = true
        }

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: Tokens.spaceLg
            }
            spacing: Tokens.spaceSm

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                Text {
                    text: "KOVA // LAUNCHER"
                    color: Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: Tokens.textXs
                    font.bold: true
                    font.letterSpacing: 0.6
                }

                Item {
                    Layout.fillWidth: true
                }

                Text {
                    text: launcher.filtered.length + " RESULTS"
                    color: Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                }
            }

            KovaField {
                id: searchField
                Layout.fillWidth: true
                Layout.preferredHeight: 44
                placeholderText: "Search apps and KOVA actions…  (Esc to close)"
                onTextChanged: {
                    launcher.query = text;
                    launcher.selectedIndex = 0;
                }
                onAccepted: launcher.launch(launcher.filtered[launcher.selectedIndex])
                onEscapePressed: KovaState.launcherOpen = false
                onUpPressed: launcher.moveSelection(-1)
                onDownPressed: launcher.moveSelection(1)
                onPageUpPressed: launcher.moveSelection(-launcher.pageSize)
                onPageDownPressed: launcher.moveSelection(launcher.pageSize)
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Tokens.borderWidth
                color: Tokens.cardBorder
            }

            ListView {
                id: resultsList
                Layout.fillWidth: true
                Layout.preferredHeight: launcher.filtered.length === 0 ? 40 : Math.min(420, Math.max(80, contentHeight))
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                spacing: Tokens.spaceXs
                model: launcher.filtered
                currentIndex: launcher.selectedIndex
                highlightFollowsCurrentItem: true
                highlightMoveDuration: 0
                onCurrentIndexChanged: {
                    if (currentIndex !== launcher.selectedIndex)
                        launcher.selectedIndex = currentIndex;
                }

                delegate: Rectangle {
                    id: resultRow
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === launcher.selectedIndex

                    width: resultsList.width
                    height: 46
                    radius: 10
                    color: selected ? Tokens.controlHover : rowArea.containsMouse ? Tokens.controlFill : "transparent"
                    border.width: Tokens.borderWidth
                    border.color: selected ? Tokens.liveAccentGlow : "transparent"

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Tokens.spaceMd
                            rightMargin: Tokens.spaceMd
                        }
                        spacing: Tokens.spaceSm

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 8
                            color: resultRow.selected ? Tokens.liveAccentSoft : Tokens.controlFill
                            border.width: Tokens.borderWidth
                            border.color: Tokens.cardBorder

                            Text {
                                anchors.centerIn: parent
                                text: resultRow.modelData.name.charAt(0).toUpperCase()
                                color: resultRow.selected ? Tokens.liveAccent : Tokens.liveTextSecondary
                                font.family: Tokens.fontMono
                                font.pixelSize: Tokens.textSm
                                font.bold: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: resultRow.modelData.name
                                color: Tokens.liveTextPrimary
                                font.family: Tokens.fontSans
                                font.pixelSize: Tokens.textSm
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: resultRow.modelData.detail
                                color: Tokens.liveTextMuted
                                font.family: Tokens.fontMono
                                font.pixelSize: 9
                                elide: Text.ElideRight
                            }
                        }

                        Text {
                            visible: resultRow.selected
                            text: "ENTER"
                            color: Tokens.liveAccent
                            font.family: Tokens.fontMono
                            font.pixelSize: 9
                            font.bold: true
                        }
                    }

                    MouseArea {
                        id: rowArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: launcher.selectedIndex = resultRow.index
                        onClicked: launcher.launch(resultRow.modelData)
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                visible: launcher.filtered.length === 0
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "NO MATCHES"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }
        }
    }
}
