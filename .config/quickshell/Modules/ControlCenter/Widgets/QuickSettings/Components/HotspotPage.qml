import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool isOpen: false
    property string profileName: ""
    property bool hotspotActive: false
    property bool busy: false
    property string actionMessage: ""
    property bool actionError: false

    property var clients: []
    property string ssid: ""
    property string psk: ""
    property string statusMsg: ""
    property string serviceMessage: ""
    property string interfaceSummary: ""
    property bool backendAvailable: false
    property var wifiInterfaces: []
    property var internetInterfaces: ["AUTO", "NONE"]
    property var internetLabels: ({ "AUTO": "Automatic (default route)", "NONE": "No Internet sharing" })
    property string selectedWifiInterface: ""
    property string selectedInternetInterface: "AUTO"
    property string defaultInternetInterface: ""
    property string vpnInterface: ""
    property bool shareVpn: false
    property string interfaceMessage: ""
    property bool interfaceSaving: false
    property bool saving: false
    property int currentTab: 0 // 0 = Overview, 1 = Devices, 2 = Settings

    // Live metrics & channel status
    property var stats: ({})
    property var channelStatus: ({})
    property real prevRxBytes: -1
    property real prevTxBytes: -1
    property real prevSampleMs: 0
    property real rxBytesPerSec: 0
    property real txBytesPerSec: 0

    // QR & clipboard feedback
    property bool qrAvailable: false
    property bool qrOpen: false
    property bool qrLoading: false
    property string qrSource: ""
    property string qrError: ""
    property bool passwordCopied: false

    // Diagnostics
    property var diagnosticChecks: []
    property string diagnosticError: ""
    property bool diagnosticsBusy: false

    readonly property string script: Quickshell.shellDir + "/Modules/ControlCenter/scripts/hotspot.py"
    readonly property bool channelBlocked: Boolean(channelStatus && channelStatus.blockedNoIr) && !hotspotActive
    readonly property bool canSwitch24GHz: channelBlocked && Boolean(channelStatus.canSwitchTo24GHz)
    readonly property bool showNotice: !backendAvailable || channelBlocked || actionMessage !== ""
    readonly property bool noticeIsAttention: !backendAvailable || channelBlocked || actionError

    signal toggleRequested()
    signal switch24GHzStartRequested()

    function formatBytes(bytes) {
        const value = Number(bytes || 0);
        if (!Number.isFinite(value) || value <= 0)
            return "0 B";
        const units = ["B", "KB", "MB", "GB"];
        let v = value;
        let i = 0;
        while (v >= 1024 && i < units.length - 1) {
            v /= 1024;
            i += 1;
        }
        return (i === 0 ? Math.round(v) : v.toFixed(1)) + " " + units[i];
    }

    function formatRate(bps) {
        return formatBytes(bps) + "/s";
    }

    function formatUptime(sec) {
        const total = Math.max(0, Math.floor(Number(sec || 0)));
        if (total < 60)
            return total + "s";
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        return h > 0 ? (h + "h " + m + "m") : (m + "m");
    }

    function currentBandLabel() {
        if (hotspotActive && stats && stats.band)
            return stats.channel ? (stats.band + " · ch " + stats.channel) : stats.band;
        if (channelStatus && channelStatus.band)
            return channelStatus.channel ? (channelStatus.band + " · ch " + channelStatus.channel) : channelStatus.band;
        return "";
    }

    function updateVpnToggle() {
        const source = selectedInternetInterface === "AUTO"
            ? (defaultInternetInterface || "")
            : selectedInternetInterface;
        shareVpn = Boolean(vpnInterface && source === vpnInterface);
    }

    function refreshSnapshot(includeSecrets) {
        if (snapshotProc.running)
            return;
        let cmd = ["python3", root.script, "snapshot"];
        if (root.profileName)
            cmd.push(root.profileName);
        if (!includeSecrets)
            cmd.push("--no-secrets");
        snapshotProc.includeSecrets = Boolean(includeSecrets);
        snapshotProc.command = cmd;
        snapshotProc.running = true;
    }

    function saveInterfaceChoices() {
        if (root.interfaceSaving || !root.selectedWifiInterface || !root.selectedInternetInterface)
            return;
        root.interfaceSaving = true;
        AppState.polkitAuthActive = true;
        root.interfaceMessage = "Saving interface choices and updating UFW…";
        saveInterfacesProc.command = ["python3", root.script, "set-interfaces", root.selectedWifiInterface, root.selectedInternetInterface];
        saveInterfacesProc.running = true;
    }

    function setVpnSharing(enabled) {
        if (root.interfaceSaving || root.hotspotActive || root.busy)
            return;
        if (enabled) {
            if (!root.vpnInterface) {
                root.interfaceMessage = "No active VPN tunnel was detected. Connect your VPN, then refresh.";
                root.shareVpn = false;
                return;
            }
            root.selectedInternetInterface = root.vpnInterface;
        } else {
            if (!root.selectedWifiInterface) {
                root.interfaceMessage = "No Wi-Fi interface is selected for direct sharing.";
                return;
            }
            root.selectedInternetInterface = root.selectedWifiInterface;
        }
        root.shareVpn = enabled;
        root.saveInterfaceChoices();
    }

    function saveCredentials(newSsid, newPsk) {
        if (root.saving)
            return;
        root.saving = true;
        root.statusMsg = "";
        saveProc.command = ["python3", root.script, "set-stdin"];
        saveProc.stdinEnabled = true;
        saveProc.running = true;
        saveProc.write(JSON.stringify({
            profile: root.profileName,
            ssid: newSsid,
            psk: newPsk
        }) + "\n");
        saveProc.stdinEnabled = false;
    }

    function copyPassword() {
        if (!root.psk || copyProc.running)
            return;
        copyProc.command = ["wl-copy"];
        copyProc.stdinEnabled = true;
        copyProc.running = true;
        copyProc.write(root.psk);
        copyProc.stdinEnabled = false;
        root.passwordCopied = true;
        copyResetTimer.restart();
    }

    function toggleQr() {
        if (root.qrOpen) {
            root.qrOpen = false;
            return;
        }
        root.qrOpen = true;
        root.qrError = "";
        root.qrLoading = true;
        let cmd = ["python3", root.script, "qr"];
        if (root.profileName)
            cmd.push(root.profileName);
        qrProc.command = cmd;
        qrProc.running = true;
    }

    function reloadDiagnostics() {
        if (root.diagnosticsBusy)
            return;
        root.diagnosticsBusy = true;
        root.diagnosticError = "";
        let cmd = ["python3", root.script, "diagnostics"];
        if (root.profileName)
            cmd.push(root.profileName);
        diagnosticProc.command = cmd;
        diagnosticProc.running = true;
    }

    onIsOpenChanged: {
        AppState.textInputActive = isOpen;
        if (isOpen) {
            statusMsg = "";
            refreshSnapshot(true);
        } else {
            qrOpen = false;
        }
    }

    onHotspotActiveChanged: {
        if (!hotspotActive) {
            clients = [];
            prevRxBytes = -1;
            prevTxBytes = -1;
            rxBytesPerSec = 0;
            txBytesPerSec = 0;
        }
        if (isOpen)
            refreshSnapshot(false);
    }

    Component.onDestruction: {
        AppState.textInputActive = false;
        AppState.polkitAuthActive = false;
    }

    Timer {
        id: copyResetTimer
        interval: 2000
        repeat: false
        onTriggered: root.passwordCopied = false
    }

    Timer {
        interval: 3000
        running: root.isOpen && root.hotspotActive
        repeat: true
        onTriggered: root.refreshSnapshot(false)
    }

    Process {
        id: snapshotProc
        property bool includeSecrets: false

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const d = JSON.parse(data.trim());
                    root.backendAvailable = Boolean(d.backendAvailable);
                    root.serviceMessage = d.message || "";
                    root.interfaceSummary = d.interfaceSummary || "";
                    root.ssid = d.ssid || "";
                    if (snapshotProc.includeSecrets && d.psk !== undefined) {
                        root.psk = d.psk || "";
                        if (!settingsTab.editingCredentials) {
                            settingsTab.ssidText = root.ssid;
                            settingsTab.pskText = root.psk;
                        }
                    } else if (!settingsTab.editingCredentials && !settingsTab.ssidText) {
                        settingsTab.ssidText = root.ssid;
                    }
                    root.wifiInterfaces = Array.isArray(d.wifi) ? d.wifi : [];
                    root.internetInterfaces = Array.isArray(d.internet) ? d.internet : ["AUTO", "NONE"];
                    root.internetLabels = d.internetLabels || ({ "AUTO": "Automatic (default route)", "NONE": "No Internet sharing" });
                    root.selectedWifiInterface = d.selectedWifi || "";
                    root.selectedInternetInterface = d.selectedInternet || "AUTO";
                    root.defaultInternetInterface = d.defaultInternet || "";
                    root.vpnInterface = d.vpnInterface || "";
                    root.updateVpnToggle();
                    root.clients = Array.isArray(d.clients) ? d.clients : [];
                    root.channelStatus = d.channelStatus || ({});
                    root.qrAvailable = Boolean(d.qrAvailable);

                    const nextStats = d.stats || ({});
                    root.stats = nextStats;
                    const now = Date.now();
                    const rx = Number(nextStats.rxBytes || 0);
                    const tx = Number(nextStats.txBytes || 0);
                    if (d.active && root.prevSampleMs > 0 && root.prevRxBytes >= 0 && now > root.prevSampleMs) {
                        const dt = (now - root.prevSampleMs) / 1000.0;
                        root.rxBytesPerSec = Math.max(0, (rx - root.prevRxBytes) / dt);
                        root.txBytesPerSec = Math.max(0, (tx - root.prevTxBytes) / dt);
                    } else {
                        root.rxBytesPerSec = 0;
                        root.txBytesPerSec = 0;
                    }
                    if (d.active) {
                        root.prevRxBytes = rx;
                        root.prevTxBytes = tx;
                        root.prevSampleMs = now;
                    }
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: saveInterfacesProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const d = JSON.parse(data.trim());
                    root.interfaceMessage = d.message || (d.success ? "Interface choices saved." : "Could not save interface choices.");
                } catch (e) {
                    root.interfaceMessage = data.trim();
                }
            }
        }

        onRunningChanged: {
            if (!running) {
                root.interfaceSaving = false;
                AppState.polkitAuthActive = false;
                if (root.isOpen)
                    root.refreshSnapshot(false);
            }
        }
    }

    Process {
        id: saveProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const d = JSON.parse(data.trim());
                    root.statusMsg = d.message || (d.success ? "Saved" : "Failed");
                    if (d.success) {
                        root.ssid = settingsTab.ssidText.trim();
                        root.psk = settingsTab.pskText;
                        root.qrSource = "";
                        if (root.qrOpen)
                            root.qrOpen = false;
                    }
                } catch (e) {
                }
            }
        }

        onRunningChanged: {
            if (!running) {
                root.saving = false;
                if (root.isOpen)
                    root.refreshSnapshot(true);
            }
        }
    }

    Process {
        id: copyProc
    }

    Process {
        id: qrProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const d = JSON.parse(data.trim());
                    if (d.success && d.path) {
                        root.qrSource = "file://" + d.path + "?v=" + (d.version || Date.now());
                        root.qrError = "";
                    } else {
                        root.qrSource = "";
                        root.qrError = d.message || "Could not generate QR code.";
                    }
                } catch (e) {
                    root.qrSource = "";
                    root.qrError = "Could not generate QR code.";
                }
            }
        }

        onRunningChanged: {
            if (!running)
                root.qrLoading = false;
        }
    }

    Process {
        id: diagnosticProc

        stdout: SplitParser {
            onRead: (data) => {
                try {
                    const d = JSON.parse(data.trim());
                    root.diagnosticChecks = Array.isArray(d.checks) ? d.checks : [];
                    root.diagnosticError = "";
                } catch (e) {
                    root.diagnosticChecks = [];
                    root.diagnosticError = "Could not read diagnostics.";
                }
            }
        }

        onRunningChanged: {
            if (!running)
                root.diagnosticsBusy = false;
        }
    }

    Flickable {
        id: settingsFlickable
        anchors.fill: parent
        contentWidth: width
        contentHeight: settingsContent.implicitHeight + Constants.sizeSm
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick

        ScrollBar.vertical: VeyraScrollBar {}

        ColumnLayout {
            id: settingsContent
            width: settingsFlickable.width
            spacing: Constants.sizeSm

            HotspotHeroCard {
                Layout.fillWidth: true
                hotspotActive: root.hotspotActive
                busy: root.busy
                backendAvailable: root.backendAvailable
                ssid: root.ssid
                clientCount: root.clients.length
                bandLabel: root.currentBandLabel()
                uptimeLabel: root.hotspotActive ? root.formatUptime(root.stats.uptimeSeconds) : ""
                onToggleRequested: root.toggleRequested()
            }

            // Attention / status banner with optional one-click 2.4 GHz switch
            Card {
                visible: root.showNotice
                Layout.fillWidth: true
                cardRadius: Tokens.radiusMd
                contentPadding: 10
                backgroundColor: root.noticeIsAttention ? Tokens.dangerTint : Tokens.surface1
                borderColor: root.noticeIsAttention ? Tokens.danger : Tokens.outlineSubtle

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: Constants.sizeSm

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeSm

                        SvgIcon {
                            icon: root.noticeIsAttention ? "pixel-warning" : "pixel-info"
                            iconSize: 16
                            flat: true
                            iconColor: root.noticeIsAttention ? Tokens.danger : Tokens.textMuted
                            Layout.alignment: Qt.AlignTop
                            Layout.topMargin: 2
                        }

                        ThemedText {
                            text: {
                                if (!root.backendAvailable)
                                    return root.serviceMessage || "Install linux-wifi-hotspot to enable hotspot sharing.";
                                if (root.actionMessage !== "")
                                    return root.actionMessage;
                                if (root.channelBlocked)
                                    return "Wi-Fi is on " + (root.channelStatus.band || "5 GHz") + " channel " + (root.channelStatus.channel || "?") + ", where your adapter blocks AP mode (no-IR). Switch to 2.4 GHz or Ethernet to start the hotspot.";
                                return "";
                            }
                            color: root.noticeIsAttention ? Tokens.textPrimary : Tokens.textMuted
                            wrapMode: Text.WordWrap
                            customSize: Constants.sizeXs + 2
                            Layout.fillWidth: true
                        }
                    }

                    VeyraButton {
                        visible: root.canSwitch24GHz
                        Layout.fillWidth: true
                        variant: "primary"
                        text: root.busy ? "Switching to 2.4 GHz…" : "Switch Wi-Fi to 2.4 GHz & Start"
                        enabled: !root.busy
                        onClicked: root.switch24GHzStartRequested()
                    }
                }
            }

            // Segmented navigation
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: false
                implicitHeight: 36
                radius: Tokens.radiusMd
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 4

                    Repeater {
                        model: ["Overview", "Devices", "Settings"]
                        delegate: Item {
                            required property int index
                            required property string modelData
                            readonly property bool selected: root.currentTab === index
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            HoverHandler { id: hsTabHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                id: hsTabTap
                                onTapped: {
                                    root.currentTab = index;
                                    settingsFlickable.contentY = 0;
                                }
                            }

                            Rectangle {
                                visible: selected
                                x: 0; y: 2
                                width: parent.width; height: Math.max(0, parent.height - 2)
                                radius: Tokens.radiusSm
                                color: Tokens.hardShadowColor
                            }

                            Rectangle {
                                x: 0; y: hsTabTap.pressed ? Tokens.pressShiftY : 0
                                width: parent.width; height: Math.max(0, parent.height - 2)
                                radius: Tokens.radiusSm
                                color: selected ? Tokens.accent : (hsTabHover.hovered ? Tokens.surface2 : "transparent")
                                border.width: selected || hsTabHover.hovered ? Tokens.outlineWidth : 0
                                border.color: selected ? Tokens.outlineContrast : Tokens.outlineSubtle

                                Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: Constants.animFast } }

                                ThemedText {
                                    anchors.centerIn: parent
                                    text: index === 1 && root.clients.length > 0 ? ("Devices (" + root.clients.length + ")") : modelData
                                    customSize: Constants.sizeXs + 2
                                    font.bold: true
                                    color: selected ? Tokens.surface0 : Tokens.textPrimary
                                }
                            }
                        }
                    }
                }
            }

            HotspotOverviewTab {
                visible: root.currentTab === 0
                Layout.fillWidth: true
                hotspotActive: root.hotspotActive
                busy: root.busy
                ssid: root.ssid
                hasPassword: root.psk.length >= 8
                interfaceSummary: root.interfaceSummary
                selectedWifiInterface: root.selectedWifiInterface
                clientCount: root.clients.length
                uptimeLabel: root.hotspotActive ? root.formatUptime(root.stats.uptimeSeconds) : "—"
                bandLabel: root.currentBandLabel()
                speedDownLabel: root.formatRate(root.txBytesPerSec)
                speedUpLabel: root.formatRate(root.rxBytesPerSec)
                totalDataLabel: root.formatBytes(Number(root.stats.rxBytes || 0) + Number(root.stats.txBytes || 0))
                qrAvailable: root.qrAvailable
                qrOpen: root.qrOpen
                qrLoading: root.qrLoading
                qrSource: root.qrSource
                qrError: root.qrError
                passwordCopied: root.passwordCopied
                onCopyPasswordRequested: root.copyPassword()
                onToggleQrRequested: root.toggleQr()
                onViewDevicesRequested: {
                    root.currentTab = 1;
                    settingsFlickable.contentY = 0;
                }
            }

            HotspotDevicesTab {
                visible: root.currentTab === 1
                Layout.fillWidth: true
                hotspotActive: root.hotspotActive
                clients: root.clients
            }

            HotspotSettingsTab {
                id: settingsTab
                visible: root.currentTab === 2
                Layout.fillWidth: true
                hotspotActive: root.hotspotActive
                busy: root.busy
                backendAvailable: root.backendAvailable
                interfaceSaving: root.interfaceSaving
                saving: root.saving
                diagnosticsBusy: root.diagnosticsBusy
                wifiInterfaces: root.wifiInterfaces
                internetInterfaces: root.internetInterfaces
                internetLabels: root.internetLabels
                selectedWifiInterface: root.selectedWifiInterface
                selectedInternetInterface: root.selectedInternetInterface
                defaultInternetInterface: root.defaultInternetInterface
                vpnInterface: root.vpnInterface
                shareVpn: root.shareVpn
                interfaceMessage: root.interfaceMessage
                statusMsg: root.statusMsg
                diagnosticChecks: root.diagnosticChecks
                diagnosticError: root.diagnosticError
                onWifiSelected: (iface) => {
                    root.selectedWifiInterface = iface;
                    root.saveInterfaceChoices();
                }
                onInternetSelected: (iface) => {
                    root.selectedInternetInterface = iface;
                    root.updateVpnToggle();
                    root.saveInterfaceChoices();
                }
                onVpnSharingToggled: (enabled) => root.setVpnSharing(enabled)
                onSaveCredentialsRequested: (newSsid, newPsk) => root.saveCredentials(newSsid, newPsk)
                onRunDiagnosticsRequested: root.reloadDiagnostics()
            }
        }
    }
}
