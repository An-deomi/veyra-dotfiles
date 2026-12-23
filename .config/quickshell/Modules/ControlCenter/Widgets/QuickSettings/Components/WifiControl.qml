import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components

QuickSettingsTile {
    id: root

    property bool expanded: false
    property bool isScanning: wifiScanProc.running
    property var wifiList: []
    property string connectedSsid: "Disconnected"
    property bool ethernetConnected: false
    property string ethernetConnection: ""
    property string ethernetDevice: ""
    property bool wifiConnected: false
    property string wifiConnection: ""
    property string wifiDevice: ""
    property string wifiIp: ""
    property string wifiBand: ""
    property string wifiChannel: ""
    property bool qrAvailable: false
    property bool vpnActive: false
    property string vpnConnection: ""
    property string vpnDevice: ""
    readonly property int activeSignal: {
        for (let i = 0; i < wifiList.length; i++) {
            if (wifiList[i].active)
                return Number(wifiList[i].signal || 0);
        }
        return 0;
    }
    readonly property string activeProfileUuid: {
        for (let i = 0; i < wifiList.length; i++) {
            if (wifiList[i].active && wifiList[i].profile_uuid)
                return String(wifiList[i].profile_uuid);
        }
        return "";
    }
    readonly property bool activeCanShare: {
        for (let i = 0; i < wifiList.length; i++) {
            if (wifiList[i].active)
                return Boolean(wifiList[i].profile_uuid && (wifiList[i].has_password || !wifiList[i].security));
        }
        return false;
    }
    property string currentSsid: {
        if (ethernetConnected) {
            const name = ethernetConnection.trim();
            return name.length > 0 ? ("Ethernet · " + name) : "Ethernet connected";
        }
        if (!isActive)
            return "Off";
        if (wifiConnected && connectedSsid !== "Disconnected" && wifiBand)
            return connectedSsid + " · " + wifiBand;
        return connectedSsid;
    }
    property bool isVisible: true
    property bool isConnecting: wifiConnectProc.running
    property string connectError: ""
    property string connectingSsid: ""
    property string connectionStatus: ""
    property bool connectionStatusSuccess: false

    function refreshStatus() {
        if (!wifiGetProc.running)
            wifiGetProc.running = true;
    }

    function toggle() {
        wifiSetProc.command = ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/wifi.py", "toggle-radio"];
        wifiSetProc.running = true;
        root.isActive = !root.isActive;
    }

    function scan(forceRescan) {
        if (!root.isActive)
            return;

        let rescan = (forceRescan === undefined) ? true : forceRescan;
        wifiScanProc.command = ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/wifi.py", "scan", rescan ? "yes" : "no"];
        wifiScanProc.running = false;
        wifiScanProc.running = true;
    }

    function beginConnection(ssid) {
        if (wifiConnectProc.running)
            return false;

        root.connectError = "";
        root.connectingSsid = ssid;
        root.connectionStatus = "Connecting to " + ssid + "…";
        root.connectionStatusSuccess = false;
        connectionStatusTimer.stop();
        return true;
    }

    function connect(ssid) {
        if (!root.beginConnection(ssid))
            return;

        wifiConnectProc.command = [
            "python3",
            Quickshell.shellDir + "/Modules/ControlCenter/scripts/wifi.py",
            "connect",
            ssid
        ];
        wifiConnectProc.running = true;
    }

    function connectWithPassword(ssid, password) {
        if (!root.beginConnection(ssid))
            return;

        // Secret travels over stdin, never in argv (/proc/<pid>/cmdline).
        wifiConnectProc.stdinEnabled = true;
        wifiConnectProc.command = [
            "python3",
            Quickshell.shellDir + "/Modules/ControlCenter/scripts/wifi.py",
            "connect",
            ssid,
            "--stdin"
        ];
        wifiConnectProc.running = true;
        wifiConnectProc.write(password + "\n");
        wifiConnectProc.stdinEnabled = false;
    }

    Timer {
        id: connectionStatusTimer
        interval: 6500
        repeat: false

        onTriggered: {
            root.connectionStatus = "";
            root.connectionStatusSuccess = false;
        }
    }

    hasMenu: true
    prominent: false
    icon: root.isActive ? "pixel-wifi" : "pixel-wifi-off"
    crispIcon: true
    label: "Wi-Fi"
    subtitle: root.currentSsid
    onClicked: root.toggle()
    onExpandedChanged: {
        if (expanded && isActive)
            scan(true);
    }
    onIsActiveChanged: {
        if (isActive) {
            scan(false);
            if (expanded)
                scan(true);
        } else {
            wifiList = [];
            connectedSsid = "Disconnected";
            wifiConnected = false;
            wifiIp = "";
            wifiBand = "";
            wifiChannel = "";
        }
    }
    onIsVisibleChanged: {
        if (isVisible && isActive && root.wifiList.length === 0)
            scan(false);
    }
    Component.onCompleted: {
        if (isActive && root.wifiList.length === 0)
            scan(false);
    }

    Timer {
        interval: 2500
        running: root.isVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!wifiGetProc.running)
                wifiGetProc.running = true;
        }
    }

    Process {
        id: wifiGetProc

        command: ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/wifi.py", "status"]

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;

                try {
                    const st = JSON.parse(data.trim());
                    root.isActive = !!st.radio;
                    root.connectedSsid = st.connected_ssid || "Disconnected";
                    root.ethernetConnected = !!st.ethernet_connected;
                    root.ethernetConnection = st.ethernet_connection || "";
                    root.ethernetDevice = st.ethernet_device || "";
                    root.wifiConnected = !!st.wifi_connected;
                    root.wifiConnection = st.wifi_connection || "";
                    root.wifiDevice = st.wifi_device || "";
                    root.wifiIp = st.wifi_ip || "";
                    root.wifiBand = st.wifi_band || "";
                    root.wifiChannel = st.wifi_channel || "";
                    root.qrAvailable = Boolean(st.qr_available);
                    root.vpnActive = !!st.vpn_active;
                    root.vpnConnection = st.vpn_connection || "";
                    root.vpnDevice = st.vpn_device || "";
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: wifiSetProc

        onRunningChanged: {
            if (!running && !wifiGetProc.running)
                wifiGetProc.running = true;
        }
    }

    Process {
        id: wifiScanProc

        command: ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/wifi.py", "scan"]

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;

                try {
                    const list = JSON.parse(data.trim());
                    if (Array.isArray(list))
                        root.wifiList = list;
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: wifiConnectProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;

                try {
                    const res = JSON.parse(data.trim());
                    root.connectError = res.success ? "" : (res.output || "Could not connect");
                    root.connectionStatus = res.success
                        ? ("Connected to " + root.connectingSsid)
                        : (res.output || "Could not connect");
                    root.connectionStatusSuccess = !!res.success;
                    connectionStatusTimer.restart();
                } catch (e) {
                }
            }
        }

        onRunningChanged: {
            if (!running) {
                if (root.connectionStatus.startsWith("Connecting to ")) {
                    root.connectionStatus = root.connectError || "Connection attempt finished.";
                    root.connectionStatusSuccess = false;
                    connectionStatusTimer.restart();
                }

                if (!wifiGetProc.running)
                    wifiGetProc.running = true;
                root.scan(true);
            }
        }
    }
}
