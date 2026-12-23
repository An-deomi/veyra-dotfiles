import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    property bool isVisible: false
    property bool vpnBusy: false
    property string vpnName: ""
    property string vpnDevice: ""
    property var vpnProfiles: []
    property bool hasProtonApp: false
    property bool openAppOnMenuClick: true

    readonly property string shortServerName: {
        if (!isActive || !vpnName)
            return "Off";
        const cleaned = String(vpnName).replace(/^proton\s*vpn\s*/i, "").trim();
        return cleaned !== "" ? cleaned : vpnName;
    }

    function refreshStatus() {
        if (!statusProc.running && !toggleProc.running)
            statusProc.running = true;
    }

    function toggleVpn() {
        if (vpnBusy || XdgPaths.safeTestMode)
            return;
        vpnBusy = true;
        toggleProc.running = false;
        toggleProc.command = ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/vpn.py", "toggle"];
        toggleProc.running = true;
    }

    function openProtonApp() {
        if (hasProtonApp)
            Quickshell.execDetached(["protonvpn-app"]);
    }

    isActive: false
    crispIcon: true
    icon: isActive ? "pixel-shield" : "pixel-shield-off"
    label: "VPN"
    pillLabel: isActive ? shortServerName : "VPN"
    subtitle: vpnBusy ? "Switching..." : shortServerName
    hasMenu: openAppOnMenuClick ? hasProtonApp : true
    tooltipText: isActive ? ("VPN: " + vpnName + (vpnDevice ? " (" + vpnDevice + ")" : "")) : "Toggle VPN (› for details)"
    onClicked: root.toggleVpn()
    onMenuClicked: {
        if (root.openAppOnMenuClick)
            root.openProtonApp();
    }

    onIsVisibleChanged: {
        if (isVisible)
            root.refreshStatus();
    }

    Component.onCompleted: root.refreshStatus()

    Timer {
        interval: 8000
        repeat: true
        running: root.isVisible
        onTriggered: root.refreshStatus()
    }

    Process {
        id: statusProc

        command: ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/vpn.py", "status"]
        stdout: StdioCollector {
            id: statusOut
        }
        onExited: (code) => {
            if (code !== 0)
                return;
            try {
                const parsed = JSON.parse((statusOut.text || "").trim());
                root.isActive = Boolean(parsed && parsed.active);
                root.vpnName = parsed && parsed.name ? String(parsed.name) : "";
                root.vpnDevice = parsed && parsed.device ? String(parsed.device) : "";
                root.vpnProfiles = parsed && Array.isArray(parsed.profiles) ? parsed.profiles : [];
                root.hasProtonApp = Boolean(parsed && parsed.hasProtonApp);
            } catch (e) {
            }
        }
    }

    Process {
        id: toggleProc

        stdout: StdioCollector {
            id: toggleOut
        }
        onExited: (code) => {
            root.vpnBusy = false;
            try {
                const res = JSON.parse((toggleOut.text || "").trim());
                if (res && res.ok) {
                    const msg = res.action === "down" ? "Disconnected" : (res.name || "Connected");
                    IslandEventService.showEvent("vpn", "VPN", msg, res.action === "down" ? "shield-off" : "sparkles", -1, 1800);
                } else if (res && res.error) {
                    IslandEventService.showEvent("vpn", "VPN", String(res.error).slice(0, 32), "shield-off", -1, 2200);
                }
            } catch (e) {
            }
            root.refreshStatus();
        }
    }
}
