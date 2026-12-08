import Qt5Compat.GraphicalEffects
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
    property bool isScanning: btDiscoveryProc.running
    property var btList: []
    property bool isVisible: true
    property bool adapterAvailable: true
    property bool softBlocked: false
    property bool hardBlocked: false
    property bool powerBusy: btSetProc.running
    property string adapterName: ""
    property string statusMessage: ""
    property bool actionFailed: false
    property string connectingMac: ""
    readonly property string script: Quickshell.shellDir + "/Modules/ControlCenter/scripts/bluetooth.py"

    readonly property int connectedCount: {
        let count = 0;
        for (let i = 0; i < btList.length; i++) {
            if (btList[i].connected)
                count++;
        }
        return count;
    }

    function showMessage(message, failed) {
        root.statusMessage = message || "";
        root.actionFailed = failed === true;
        if (root.statusMessage !== "")
            actionMessageTimer.restart();
        else
            actionMessageTimer.stop();
    }

    function consumeActionOutput(data) {
        if (!data)
            return;
        try {
            const parsed = JSON.parse(data);
            if (parsed.message !== undefined)
                showMessage(parsed.message, parsed.ok === false);
        } catch (e) {
            // Ignore non-JSON noise from bluetoothctl; the helper returns JSON.
        }
    }

    function toggle() {
        if (btSetProc.running)
            return;
        showMessage("", false);
        btSetProc.command = ["python3", root.script, "toggle-power"];
        btSetProc.running = true;
    }

    function scan() {
        if (!root.isActive || !root.adapterAvailable)
            return;
        btDiscoveryProc.running = false;
        btDiscoveryProc.running = true;
    }

    function connect(mac) {
        if (!mac || root.connectingMac !== "")
            return;
        root.connectingMac = mac;
        showMessage("", false);
        btConnectProc.command = ["python3", root.script, "toggle-connect", mac];
        btConnectProc.running = false;
        btConnectProc.running = true;
    }

    function removeDevice(mac) {
        if (!mac || btRemoveProc.running)
            return;
        showMessage("", false);
        btRemoveProc.command = ["python3", root.script, "remove", mac];
        btRemoveProc.running = true;
    }

    hasMenu: true
    icon: root.isActive ? "bluetooth" : "bluetooth-off"
    label: "Bluetooth"
    subtitle: {
        if (root.powerBusy)
            return "Working…";
        if (root.hardBlocked)
            return "Hardware off";
        if (!root.adapterAvailable)
            return "Unavailable";
        if (!isActive)
            return "Off";
        if (root.connectedCount > 1)
            return root.connectedCount + " devices";
        for (let i = 0; i < btList.length; i++) {
            if (btList[i].connected)
                return btList[i].name;
        }
        return "On · Ready";
    }
    onClicked: root.toggle()
    onExpandedChanged: {
        if (expanded && isActive)
            scan();
        else
            btDiscoveryProc.running = false;
    }
    onIsActiveChanged: {
        if (!isActive) {
            btDiscoveryProc.running = false;
            btList = [];
        } else {
            if (!btGetProc.running)
                btGetProc.running = true;
            if (expanded)
                Qt.callLater(root.scan);
        }
    }
    onIsVisibleChanged: {
        if (isVisible && !btGetProc.running)
            btGetProc.running = true;
    }
    Component.onCompleted: {
        btGetProc.running = true;
    }

    Timer {
        id: updateTimer
        interval: 3000
        running: root.isVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!btGetProc.running)
                btGetProc.running = true;
        }
    }

    Timer {
        id: actionMessageTimer
        interval: 6500
        repeat: false
        onTriggered: root.statusMessage = ""
    }

    Process {
        id: btGetProc
        command: ["python3", root.script, "status"]
        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const parsed = JSON.parse(data);
                    root.adapterAvailable = parsed.adapter_available !== false;
                    root.softBlocked = Boolean(parsed.soft_blocked);
                    root.hardBlocked = Boolean(parsed.hard_blocked);
                    root.adapterName = parsed.adapter_name || "";
                    if (parsed.error) {
                        root.showMessage(parsed.error, true);
                    } else if (root.statusMessage === "") {
                        root.actionFailed = false;
                    }
                    root.isActive = !!parsed.powered;
                    if (!btDiscoveryProc.running || root.btList.length === 0) {
                        const devices = (parsed.devices || []).slice();
                        if (devices.length > 0 || !root.isScanning)
                            root.btList = devices;
                    }
                } catch (e) {
                    root.adapterAvailable = false;
                    root.showMessage("Could not read Bluetooth status.", true);
                }
            }
        }
    }

    Process {
        id: btSetProc
        stdout: SplitParser {
            onRead: (data) => root.consumeActionOutput(data)
        }
        onRunningChanged: {
            if (!running && !btGetProc.running)
                btGetProc.running = true;
        }
    }

    Process {
        id: btDiscoveryProc
        command: ["python3", root.script, "scan"]
        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const parsed = JSON.parse(data);
                    if (parsed.event === "devices")
                        root.btList = (parsed.devices || []).slice();
                    else if (parsed.event === "error")
                        root.showMessage(parsed.message || "Bluetooth scan failed.", true);
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: btConnectProc
        stdout: SplitParser {
            onRead: (data) => root.consumeActionOutput(data)
        }
        onRunningChanged: {
            if (!running) {
                root.connectingMac = "";
                if (!btGetProc.running)
                    btGetProc.running = true;
                if (root.expanded)
                    Qt.callLater(root.scan);
            }
        }
    }

    Process {
        id: btRemoveProc
        stdout: SplitParser {
            onRead: (data) => root.consumeActionOutput(data)
        }
        onRunningChanged: {
            if (!running) {
                if (!btGetProc.running)
                    btGetProc.running = true;
                if (root.expanded && root.isActive)
                    Qt.callLater(root.scan);
            }
        }
    }
}
