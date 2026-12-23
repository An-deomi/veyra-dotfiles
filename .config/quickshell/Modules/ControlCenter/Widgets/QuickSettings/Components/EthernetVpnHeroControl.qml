import QtQuick
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    property bool ethernetConnected: false
    property string ethernetConnection: ""
    property string ethernetDevice: ""
    property bool vpnActive: false
    property bool vpnBusy: false
    property string vpnName: ""
    property string vpnDevice: ""
    property string vpnShortName: "Off"
    property bool hasProtonApp: false

    readonly property string ethernetSubtitle: {
        const name = String(root.ethernetConnection || "").trim() || "Wired";
        const dev = String(root.ethernetDevice || "").trim();
        return dev !== "" ? (name + " · " + dev) : name;
    }

    signal vpnToggleRequested()
    signal ethernetRefreshRequested()

    crispIcon: true
    isActive: root.ethernetConnected ? true : root.vpnActive
    icon: root.ethernetConnected
        ? "pixel-ethernet"
        : (root.vpnActive ? "pixel-shield" : "pixel-shield-off")
    label: root.ethernetConnected ? "Ethernet" : "VPN"
    subtitle: root.ethernetConnected
        ? root.ethernetSubtitle
        : (root.vpnBusy ? "Switching..." : root.vpnShortName)
    hasMenu: true
    tooltipText: root.ethernetConnected
        ? ("Ethernet: " + root.ethernetSubtitle + " — click to disconnect")
        : (root.vpnActive
            ? ("VPN: " + root.vpnName + (root.vpnDevice ? " (" + root.vpnDevice + ")" : ""))
            : "Toggle VPN")

    onClicked: {
        if (root.ethernetConnected) {
            if (root.ethernetDevice !== "" && !XdgPaths.safeTestMode) {
                Quickshell.execDetached(["nmcli", "device", "disconnect", root.ethernetDevice]);
                IslandEventService.showEvent("ethernet", "Ethernet", "Disconnected", "ethernet", -1, 1600);
                ethRefreshTimer.restart();
            }
        } else {
            root.vpnToggleRequested();
        }
    }

    Timer {
        id: ethRefreshTimer

        interval: 650
        repeat: false
        onTriggered: root.ethernetRefreshRequested()
    }
}
