import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    property string profileName: ""
    property string ssid: ""
    property int clientCount: 0
    property bool isVisible: true
    property bool busy: false
    property bool backendAvailable: false
    property bool initialized: false
    property string statusMessage: ""
    property bool statusError: false
    readonly property string script: Quickshell.shellDir + "/Modules/ControlCenter/scripts/hotspot.py"

    hasMenu: true
    icon: "pixel-hotspot"
    crispIcon: true
    label: "Hotspot"
    subtitle: {
        if (root.busy)
            return "Working…";
        if (!root.initialized)
            return "Checking…";
        if (root.isActive) {
            if (root.clientCount > 0)
                return "On · " + (root.clientCount === 1 ? "1 device" : root.clientCount + " devices");
            return root.ssid ? ("On · " + root.ssid) : "On";
        }
        return root.backendAvailable ? "Off" : "Setup needed";
    }

    function runAction(action) {
        if (root.busy)
            return;
        if (!root.isActive && !root.backendAvailable) {
            root.statusMessage = "Install linux-wifi-hotspot (AUR package)";
            root.statusError = true;
            return;
        }
        root.busy = true;
        root.statusError = false;
        AppState.polkitAuthActive = true;
        let cmd = ["python3", root.script, action];
        if (root.profileName)
            cmd.push(root.profileName);
        toggleProc.command = cmd;
        toggleProc.running = true;
    }

    function startWith24GHz() {
        runAction("switch-24ghz-and-start");
    }

    onClicked: runAction(root.isActive ? "stop" : "start")

    Component.onDestruction: {
        if (root.busy)
            AppState.polkitAuthActive = false;
    }

    Timer {
        interval: 5000
        running: root.isVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root.busy && !statusProc.running)
                statusProc.running = true;
        }
    }

    Process {
        id: statusProc
        command: ["python3", root.script, "status"]

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const d = JSON.parse(data.trim());
                    root.initialized = true;
                    root.backendAvailable = Boolean(d.backendAvailable);
                    root.isActive = Boolean(d.active);
                    root.clientCount = Number(d.clientCount || 0);
                    if (d.ssid !== undefined)
                        root.ssid = d.ssid || "";
                    if (d.profile)
                        root.profileName = d.profile;
                    if (d.message) {
                        root.statusMessage = d.message;
                        root.statusError = !d.backendAvailable;
                    }
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: toggleProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const d = JSON.parse(data.trim());
                    root.statusError = d.success === false;
                    if (d.message)
                        root.statusMessage = d.message;
                    if (d.active !== undefined)
                        root.isActive = Boolean(d.active);
                    if (d.backendAvailable !== undefined)
                        root.backendAvailable = Boolean(d.backendAvailable);
                } catch (e) {
                    root.statusMessage = data.trim();
                    root.statusError = true;
                }
            }
        }

        onRunningChanged: {
            if (!running) {
                root.busy = false;
                AppState.polkitAuthActive = false;
                if (!statusProc.running)
                    statusProc.running = true;
            }
        }
    }
}
