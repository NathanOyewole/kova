pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth
import "../theme"
import "../core"
import "../components"

KovaPanel {
    id: root

    implicitWidth: 340
    implicitHeight: contentCol.implicitHeight + (Tokens.spaceLg * 2)

    property int tab: 0 // 0 = Wi-Fi, 1 = Bluetooth
    property string wifiMessage: ""
    property string pendingSsid: ""
    property var pendingNetwork: null
    property string btMessage: ""
    property string btPendingAddr: ""

    // ---------------------------------------------------------------- Wi-Fi

    readonly property var wifiDevice: {
        const devs = Networking.devices.values;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wifi)
                return devs[i];
        }
        return null;
    }

    readonly property var wiredDevice: {
        const devs = Networking.devices.values;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i].type === DeviceType.Wired)
                return devs[i];
        }
        return null;
    }

    readonly property bool nmAvailable: Networking.backend !== NetworkBackendType.None
    readonly property bool wiredConnected: wiredDevice !== null && wiredDevice.connected
    readonly property bool wifiOn: Networking.wifiEnabled
    readonly property bool wifiHardware: Networking.wifiHardwareEnabled

    function syncKovaState() {
        if (typeof KovaState === "undefined" || !KovaState)
            return;
        if (!nmAvailable) {
            KovaState.wiredConnected = false;
            KovaState.wifiHardware = false;
            return;
        }
        KovaState.wiredConnected = wiredConnected;
        KovaState.wifiHardware = wifiHardware;
    }

    onNmAvailableChanged: syncKovaState()
    onWiredConnectedChanged: syncKovaState()
    onWifiHardwareChanged: syncKovaState()
    Component.onCompleted: syncKovaState()

    readonly property string connectedSsid: {
        if (!wifiDevice)
            return "";
        const nets = wifiDevice.networks.values;
        for (let i = 0; i < nets.length; i++) {
            if (nets[i].connected)
                return nets[i].name;
        }
        return "";
    }

    readonly property string wifiStatus: {
        if (!nmAvailable)
            return "NETWORKMANAGER OFFLINE";
        if (!wifiHardware)
            return wiredConnected ? "ETHERNET CONNECTED" : "NO WI-FI HARDWARE";
        if (!wifiOn)
            return "WI-FI RADIO OFF";
        if (connectedSsid.length > 0)
            return "CONNECTED: " + connectedSsid;
        if (wiredConnected)
            return "ETHERNET CONNECTED";
        return "SCANNING FOR NETWORKS";
    }

    readonly property var wifiNetworks: {
        if (!wifiDevice)
            return [];
        const src = wifiDevice.networks.values;
        const out = [];
        for (let i = 0; i < src.length; i++)
            out.push(src[i]);
        out.sort(function (a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            if (a.known !== b.known)
                return a.known ? -1 : 1;
            return signalPct(b.signalStrength) - signalPct(a.signalStrength);
        });
        return out;
    }

    // ------------------------------------------------------------- Bluetooth

    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btAvailable: btAdapter !== null
    readonly property bool btOn: btAvailable && btAdapter.enabled
    readonly property bool btBlocked: btAvailable && btAdapter.state === BluetoothAdapterState.Blocked

    readonly property string btStatus: {
        if (!btAvailable)
            return "NO BLUETOOTH ADAPTER";
        if (btBlocked)
            return "BLOCKED BY RFKILL";
        if (!btOn)
            return "ADAPTER OFF";
        if (btAdapter.discovering)
            return "SCANNING";
        return "READY TO PAIR";
    }

    readonly property var btDevices: {
        const src = Bluetooth.devices.values;
        const out = [];
        for (let i = 0; i < src.length; i++) {
            const dev = src[i];
            if (dev.connected || dev.paired || (dev.name && dev.name.length > 0) || (dev.address && dev.address.length > 0))
                out.push(dev);
        }
        out.sort(function (a, b) {
            if (a.connected !== b.connected)
                return a.connected ? -1 : 1;
            if (a.paired !== b.paired)
                return a.paired ? -1 : 1;
            return deviceLabel(a).localeCompare(deviceLabel(b));
        });
        return out.slice(0, 10);
    }

    // ---------------------------------------------------------------- Helpers

    function signalPct(value) {
        const n = Number(value || 0);
        if (n <= 1)
            return Math.max(0, Math.min(100, n * 100));
        return Math.max(0, Math.min(100, n));
    }

    function signalLabel(value) {
        const p = signalPct(value);
        if (p >= 75)
            return "▂▄▆█";
        if (p >= 50)
            return "▂▄▆";
        if (p >= 25)
            return "▂▄";
        return "▂";
    }

    function isOpen(security) {
        return security === WifiSecurityType.Open || security === WifiSecurityType.Owe;
    }

    function needsPsk(security) {
        return security === WifiSecurityType.WpaPsk || security === WifiSecurityType.Wpa2Psk || security === WifiSecurityType.Sae;
    }

    function securityLabel(security) {
        if (isOpen(security))
            return "OPEN";
        if (security === WifiSecurityType.Wpa2Psk)
            return "WPA2";
        if (security === WifiSecurityType.Sae || security === WifiSecurityType.Wpa3SuiteB192)
            return "WPA3";
        if (security === WifiSecurityType.WpaPsk)
            return "WPA";
        if (security === WifiSecurityType.Wpa2Eap || security === WifiSecurityType.WpaEap)
            return "ENTERPRISE";
        if (security === WifiSecurityType.StaticWep || security === WifiSecurityType.DynamicWep)
            return "WEP";
        return "SECURED";
    }

    function failureLabel(reason) {
        if (reason === ConnectionFailReason.NoSecrets)
            return "AUTH FAILED — CHECK PASSWORD";
        if (reason === ConnectionFailReason.WifiAuthTimeout)
            return "AUTHENTICATION TIMED OUT";
        if (reason === ConnectionFailReason.WifiNetworkLost)
            return "NETWORK LOST";
        if (reason === ConnectionFailReason.WifiClientFailed)
            return "CONNECTION FAILED";
        if (reason === ConnectionFailReason.WifiClientDisconnected)
            return "DISCONNECTED";
        return "CONNECTION FAILED";
    }

    function deviceLabel(dev) {
        if (!dev)
            return "Unknown device";
        if (dev.name && dev.name.length > 0)
            return dev.name;
        if (dev.deviceName && dev.deviceName.length > 0)
            return dev.deviceName;
        return dev.address || "Unknown device";
    }

    function deviceStatus(dev) {
        if (!dev)
            return "";
        if (dev.connected)
            return "CONNECTED";
        if (dev.pairing)
            return "PAIRING…";
        if (dev.state === BluetoothDeviceState.Connecting)
            return "CONNECTING…";
        if (dev.paired)
            return "PAIRED";
        return "PAIR";
    }

    function setWifiRadio(on) {
        if (Networking.backend === NetworkBackendType.None)
            return;
        Networking.wifiEnabled = on;
        root.wifiMessage = "";
        if (on) {
            root.wifiMessage = "ENABLING WI-FI…";
            if (root.wifiDevice)
                root.wifiDevice.scannerEnabled = true;
        } else {
            root.pendingNetwork = null;
            root.pendingSsid = "";
            if (passField)
                passField.text = "";
        }
    }

    function handleWifiClick(net) {
        if (!net)
            return;
        root.wifiMessage = "";
        if (net.connected) {
            net.disconnect();
            return;
        }
        if (root.pendingNetwork === net) {
            root.cancelWifiPassword();
            return;
        }
        if (root.isOpen(net.security)) {
            root.clearWifiPending();
            root.wifiMessage = "CONNECTING TO " + net.name + "…";
            net.connect();
        } else if (root.needsPsk(net.security) && net.known) {
            root.clearWifiPending();
            root.wifiMessage = "CONNECTING TO " + net.name + "…";
            net.connect();
        } else if (root.needsPsk(net.security)) {
            root.pendingNetwork = net;
            root.pendingSsid = net.name;
            passField.text = "";
            Qt.callLater(function () {
                passField.focusEditor();
            });
        } else {
            root.wifiMessage = securityLabel(net.security) + " NETWORKS NEED NMTUI FOR NOW";
        }
    }

    function submitWifiPassword() {
        const net = root.pendingNetwork;
        if (!net)
            return;
        const psk = passField.text;
        if (psk.length < 8 || psk.length > 63) {
            root.wifiMessage = "PASSPHRASE MUST BE 8–63 CHARACTERS";
            return;
        }
        root.wifiMessage = "CONNECTING TO " + net.name + "…";
        net.connectWithPsk(psk);
        root.pendingNetwork = null;
        root.pendingSsid = "";
        passField.text = "";
    }

    function cancelWifiPassword() {
        root.pendingNetwork = null;
        root.pendingSsid = "";
        root.wifiMessage = "";
        if (passField)
            passField.text = "";
    }

    function clearWifiPending() {
        root.pendingNetwork = null;
        root.pendingSsid = "";
        if (passField)
            passField.text = "";
    }

    function onWifiFailed(net, reason) {
        if (!net)
            return;
        root.wifiMessage = failureLabel(reason);
        if (!root.isOpen(net.security) && root.needsPsk(net.security)) {
            root.pendingNetwork = net;
            root.pendingSsid = net.name;
            passField.text = "";
            Qt.callLater(function () {
                passField.focusEditor();
            });
        }
    }

    function refreshWifi() {
        root.wifiMessage = "SCANNING FOR NETWORKS…";
        if (root.wifiDevice) {
            root.wifiDevice.scannerEnabled = false;
            root.wifiDevice.scannerEnabled = true;
        }
        rescanProc.command = ["nmcli", "device", "wifi", "rescan"];
        rescanProc.running = true;
        scanMsgTimer.restart();
    }

    function setBtRadio(on) {
        const adapter = root.btAdapter;
        if (!adapter)
            return;
        adapter.enabled = on;
        if (!on && adapter.discovering)
            adapter.discovering = false;
        root.btMessage = on ? "ENABLING BLUETOOTH…" : "";
    }

    function handleBtClick(dev) {
        if (!dev)
            return;
        root.btMessage = "";
        if (dev.connected) {
            dev.disconnect();
            return;
        }
        if (dev.pairing) {
            dev.cancelPair();
            root.btPendingAddr = "";
            return;
        }
        if (dev.paired) {
            dev.trusted = true;
            root.btPendingAddr = dev.address;
            root.btMessage = "CONNECTING…";
            dev.connect();
            return;
        }
        if (root.btPendingAddr === dev.address)
            return;
        root.btPendingAddr = dev.address;
        root.btMessage = "PAIRING…";
        dev.pair();
    }

    function toggleBtScan() {
        const adapter = root.btAdapter;
        if (!adapter)
            return;
        if (adapter.discovering) {
            adapter.discovering = false;
            btScanTimer.stop();
            if (root.btMessage.length > 0)
                root.btMessage = "";
        } else {
            adapter.discovering = true;
            root.btMessage = "SCANNING FOR DEVICES…";
            btScanTimer.restart();
        }
    }

    function openTerminalTool(command) {
        KovaState.drawerOpen = false;
        launcher.command = ["kitty", "-c", "/usr/share/kova/compositor/kitty.conf", "-e"].concat(command);
        launcher.running = true;
    }

    // -------------------------------------------------------------- Processes

    Process {
        id: rescanProc
    }
    Process {
        id: launcher
    }

    Timer {
        id: scanMsgTimer
        interval: 4500
        repeat: false
        onTriggered: if (root.wifiMessage === "SCANNING FOR NETWORKS…")
            root.wifiMessage = ""
    }

    Timer {
        id: btScanTimer
        interval: 12000
        repeat: false
        onTriggered: {
            if (root.btAdapter)
                root.btAdapter.discovering = false;
            if (root.btMessage === "SCANNING FOR DEVICES…")
                root.btMessage = "";
        }
    }

    Timer {
        id: autoRadioTimer
        interval: 1400
        running: true
        repeat: false
        onTriggered: {
            if (Networking.backend !== NetworkBackendType.None) {
                if (Networking.wifiHardwareEnabled && !Networking.wifiEnabled)
                    Networking.wifiEnabled = true;
                if (root.wifiDevice)
                    root.wifiDevice.scannerEnabled = true;
            }
            if (root.btAdapter && !root.btAdapter.enabled && !root.btBlocked)
                root.btAdapter.enabled = true;
        }
    }

    // ----------------------------------------------------------- Row delegates

    component WifiRow: Rectangle {
        id: wifiRow
        required property var modelData
        readonly property var network: modelData

        readonly property bool connected: network !== null && network.connected
        readonly property bool busy: network !== null && network.stateChanging
        readonly property bool known: network !== null && network.known
        readonly property bool isPending: root.pendingNetwork === network
        readonly property bool secured: network !== null && !root.isOpen(network.security)

        Layout.fillWidth: true
        implicitHeight: 44
        radius: 10
        color: wifiRow.connected ? Tokens.liveAccentSoft : wifiRow.isPending ? Tokens.controlHover : wifiArea.containsMouse ? Tokens.controlFill : "transparent"
        border.width: Tokens.borderWidth
        border.color: wifiRow.connected || wifiRow.isPending ? Tokens.liveAccentGlow : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Tokens.animFast
                easing.type: Easing.OutCubic
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: Tokens.animFast
                easing.type: Easing.OutCubic
            }
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 10
                rightMargin: 10
            }
            spacing: Tokens.spaceSm

            Text {
                text: wifiRow.secured ? "▲" : "◇"
                color: wifiRow.connected ? Tokens.liveAccent : wifiRow.secured ? Tokens.liveTextSecondary : Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: wifiRow.network ? wifiRow.network.name : ""
                    color: wifiRow.connected ? Tokens.liveTextPrimary : Tokens.liveTextSecondary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    font.weight: wifiRow.connected ? Font.Medium : Font.Normal
                    elide: Text.ElideRight
                }

                Text {
                    text: wifiRow.network ? root.securityLabel(wifiRow.network.security) + (wifiRow.known ? " · SAVED" : "") : ""
                    color: Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                }
            }

            Text {
                text: root.signalLabel(wifiRow.network ? wifiRow.network.signalStrength : 0)
                color: wifiRow.connected ? Tokens.liveAccent : Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }

            Text {
                text: wifiRow.connected ? "CONNECTED" : wifiRow.busy ? "…" : wifiRow.isPending ? "PASSWORD" : wifiRow.known ? "SAVED" : "CONNECT"
                color: wifiRow.connected || wifiRow.isPending ? Tokens.liveAccent : Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: 9
                font.bold: wifiRow.connected || wifiRow.isPending
            }
        }

        MouseArea {
            id: wifiArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.handleWifiClick(wifiRow.network)
        }

        Connections {
            target: wifiRow.network
            function onConnectionFailed(reason) {
                root.onWifiFailed(wifiRow.network, reason);
            }
            function onConnectedChanged() {
                if (wifiRow.network && wifiRow.network.connected)
                    root.clearWifiPending();
            }
        }
    }

    component BtRow: Rectangle {
        id: btRow
        required property var modelData
        readonly property var device: modelData

        readonly property bool connected: device !== null && device.connected
        readonly property bool paired: device !== null && device.paired
        readonly property bool pairing: device !== null && device.pairing
        readonly property bool connecting: device !== null && device.state === BluetoothDeviceState.Connecting

        Layout.fillWidth: true
        implicitHeight: 44
        radius: 10
        color: btRow.connected ? Tokens.liveAccentSoft : btArea.containsMouse ? Tokens.controlFill : "transparent"
        border.width: Tokens.borderWidth
        border.color: btRow.connected ? Tokens.liveAccentGlow : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Tokens.animFast
                easing.type: Easing.OutCubic
            }
        }
        Behavior on border.color {
            ColorAnimation {
                duration: Tokens.animFast
                easing.type: Easing.OutCubic
            }
        }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 10
                rightMargin: 10
            }
            spacing: Tokens.spaceSm

            Text {
                text: btRow.device && btRow.device.icon === "audio-card" ? "◉" : "◆"
                color: btRow.connected ? Tokens.liveAccent : btRow.paired ? Tokens.liveTextSecondary : Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: root.deviceLabel(btRow.device)
                    color: btRow.connected ? Tokens.liveTextPrimary : Tokens.liveTextSecondary
                    font.family: Tokens.fontSans
                    font.pixelSize: Tokens.textSm
                    font.weight: btRow.connected ? Font.Medium : Font.Normal
                    elide: Text.ElideRight
                }

                Text {
                    text: btRow.device ? btRow.device.address : ""
                    color: Tokens.liveTextMuted
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                }
            }

            Text {
                text: root.deviceStatus(btRow.device)
                color: btRow.connected ? Tokens.liveAccent : btRow.pairing || btRow.connecting ? Tokens.statusWarn : btRow.paired ? Tokens.liveTextSecondary : Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: 9
                font.bold: btRow.connected || btRow.pairing || btRow.connecting
            }
        }

        MouseArea {
            id: btArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.handleBtClick(btRow.device)
        }

        Connections {
            target: btRow.device
            function onPairedChanged() {
                const dev = btRow.device;
                if (!dev)
                    return;
                if (dev.paired && root.btPendingAddr === dev.address) {
                    dev.trusted = true;
                    root.btMessage = "CONNECTING…";
                    dev.connect();
                }
            }
            function onPairingChanged() {
                const dev = btRow.device;
                if (!dev)
                    return;
                if (!dev.pairing && root.btPendingAddr === dev.address && !dev.paired) {
                    root.btPendingAddr = "";
                    root.btMessage = "PAIRING FAILED";
                }
            }
            function onConnectedChanged() {
                const dev = btRow.device;
                if (!dev)
                    return;
                if (dev.connected) {
                    if (root.btPendingAddr === dev.address)
                        root.btPendingAddr = "";
                    root.btMessage = "";
                }
            }
            function onStateChanged() {
                const dev = btRow.device;
                if (!dev)
                    return;
                if (dev.state === BluetoothDeviceState.Disconnected && root.btPendingAddr === dev.address && dev.paired && !dev.pairing) {
                    root.btPendingAddr = "";
                    root.btMessage = "CONNECTION FAILED";
                }
            }
        }
    }

    // ---------------------------------------------------------------- Surface

    component TabButton: Rectangle {
        id: tabBtn
        property string label: ""
        property bool selected: false
        signal clicked

        Layout.preferredHeight: 28
        Layout.preferredWidth: tabText.implicitWidth + Tokens.spaceLg
        radius: 9
        color: tabBtn.selected ? Tokens.controlHover : tabArea.containsMouse ? Tokens.controlFill : "transparent"
        border.width: Tokens.borderWidth
        border.color: tabBtn.selected ? Tokens.liveAccentGlow : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Tokens.animFast
                easing.type: Easing.OutCubic
            }
        }

        Text {
            id: tabText
            anchors.centerIn: parent
            text: tabBtn.label
            color: tabBtn.selected ? Tokens.liveAccent : Tokens.liveTextSecondary
            font.family: Tokens.fontMono
            font.pixelSize: Tokens.textXs
            font.bold: true
            font.letterSpacing: 0.5
        }

        MouseArea {
            id: tabArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tabBtn.clicked()
        }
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

            Text {
                text: "CONNECTIVITY"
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
                text: root.tab === 0 ? "WI-FI" : "BLUETOOTH"
                color: root.tab === 0 ? (root.connectedSsid.length > 0 ? Tokens.liveAccent : Tokens.liveTextMuted) : (root.btOn ? Tokens.liveAccent : Tokens.liveTextMuted)
                font.family: Tokens.fontMono
                font.pixelSize: Tokens.textXs
                font.bold: true
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Tokens.borderWidth
            color: Tokens.cardBorder
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            TabButton {
                label: "WI-FI"
                selected: root.tab === 0
                onClicked: root.tab = 0
            }

            TabButton {
                label: "BLUETOOTH"
                selected: root.tab === 1
                onClicked: root.tab = 1
            }

            Item {
                Layout.fillWidth: true
            }

            KovaToggle {
                Layout.alignment: Qt.AlignVCenter
                checked: root.tab === 0 ? root.wifiOn : root.btOn
                enabled: root.tab === 0 ? root.nmAvailable : root.btAvailable
                onToggled: checked => {
                    if (root.tab === 0)
                        root.setWifiRadio(checked);
                    else
                        root.setBtRadio(checked);
                }
            }
        }

        // Wi-Fi panel
        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spaceXs
            spacing: Tokens.spaceXs
            visible: root.tab === 0

            Text {
                Layout.fillWidth: true
                text: root.wifiStatus
                color: root.connectedSsid.length > 0 || root.wiredConnected ? Tokens.liveAccent : Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: 9
                elide: Text.ElideRight
            }

            Repeater {
                model: ScriptModel {
                    values: root.wifiNetworks
                }

                WifiRow {}
            }

            Text {
                Layout.fillWidth: true
                visible: root.nmAvailable && root.wifiOn && root.wifiNetworks.length === 0 && !root.wiredConnected
                text: "NO NETWORKS FOUND — TAP REFRESH"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: 9
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spaceXs
                spacing: Tokens.spaceXs
                visible: root.pendingNetwork !== null

                Text {
                    Layout.fillWidth: true
                    text: "PASSWORD FOR " + root.pendingSsid
                    color: Tokens.liveTextSecondary
                    font.family: Tokens.fontMono
                    font.pixelSize: 9
                    elide: Text.ElideRight
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceSm

                    KovaField {
                        id: passField
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        placeholderText: "Network password"
                        password: true
                        onAccepted: root.submitWifiPassword()
                    }

                    KovaButton {
                        Layout.preferredHeight: 38
                        Layout.preferredWidth: 64
                        text: "JOIN"
                        accent: true
                        onClicked: root.submitWifiPassword()
                    }

                    KovaButton {
                        Layout.preferredHeight: 38
                        Layout.preferredWidth: 38
                        text: "×"
                        onClicked: root.cancelWifiPassword()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.wifiMessage.length > 0
                text: root.wifiMessage
                color: Tokens.liveTextSecondary
                font.family: Tokens.fontMono
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spaceXs
                spacing: Tokens.spaceSm

                KovaButton {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 92
                    text: "REFRESH"
                    interactive: root.nmAvailable && root.wifiOn
                    onClicked: root.refreshWifi()
                }

                Item {
                    Layout.fillWidth: true
                }

                KovaButton {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 76
                    text: "NMTUI"
                    onClicked: root.openTerminalTool(["nmtui"])
                }
            }
        }

        // Bluetooth panel
        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spaceXs
            spacing: Tokens.spaceXs
            visible: root.tab === 1

            Text {
                Layout.fillWidth: true
                text: root.btStatus
                color: root.btOn ? (root.btBlocked ? Tokens.statusWarn : Tokens.liveAccent) : Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: 9
                elide: Text.ElideRight
            }

            Repeater {
                model: ScriptModel {
                    values: root.btDevices
                }

                BtRow {}
            }

            Text {
                Layout.fillWidth: true
                visible: root.btAvailable && root.btOn && root.btDevices.length === 0
                text: "NO DEVICES YET — TAP SCAN"
                color: Tokens.liveTextMuted
                font.family: Tokens.fontMono
                font.pixelSize: 9
            }

            Text {
                Layout.fillWidth: true
                visible: root.btMessage.length > 0
                text: root.btMessage
                color: Tokens.liveTextSecondary
                font.family: Tokens.fontMono
                font.pixelSize: 9
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Tokens.spaceXs
                spacing: Tokens.spaceSm

                KovaButton {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 96
                    text: root.btAdapter && root.btAdapter.discovering ? "STOP SCAN" : "SCAN"
                    accent: root.btAdapter && root.btAdapter.discovering
                    interactive: root.btAvailable && root.btOn && !root.btBlocked
                    onClicked: root.toggleBtScan()
                }

                Item {
                    Layout.fillWidth: true
                }

                KovaButton {
                    Layout.preferredHeight: 30
                    Layout.preferredWidth: 96
                    text: "BLUETOOTHCTL"
                    onClicked: root.openTerminalTool(["bluetoothctl"])
                }
            }
        }
    }
}
