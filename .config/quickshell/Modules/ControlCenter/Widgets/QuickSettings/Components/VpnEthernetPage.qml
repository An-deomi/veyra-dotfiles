import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

ColumnLayout {
    id: root

    property bool isOpen: false
    property var details: ({})
    property bool vpnBusy: false
    property bool ethBusy: false
    property string statusMessage: ""
    property bool statusError: false

    readonly property var vpnInfo: (root.details && root.details.vpn) ? root.details.vpn : ({})
    readonly property bool vpnActive: Boolean(vpnInfo.active)
    readonly property string vpnName: vpnInfo.name ? String(vpnInfo.name) : ""
    readonly property string vpnShortName: {
        if (!vpnActive || !vpnName)
            return "VPN is off";
        const cleaned = vpnName.replace(/^proton\s*vpn\s*/i, "").trim();
        return cleaned !== "" ? cleaned : vpnName;
    }
    readonly property string vpnDevice: vpnInfo.device ? String(vpnInfo.device) : ""
    readonly property string vpnType: vpnInfo.type ? String(vpnInfo.type).toUpperCase() : ""
    readonly property string vpnIp: vpnInfo.ip ? String(vpnInfo.ip) : ""
    readonly property var vpnProfiles: Array.isArray(vpnInfo.profiles) ? vpnInfo.profiles : []
    readonly property bool hasProtonApp: Boolean(vpnInfo.hasProtonApp)

    readonly property var ethInfo: (root.details && root.details.ethernet) ? root.details.ethernet : ({})
    readonly property bool ethAvailable: Boolean(ethInfo.available)
    readonly property bool ethConnected: Boolean(ethInfo.connected)
    readonly property string ethState: ethInfo.state ? String(ethInfo.state) : ""
    readonly property bool ethCarrier: Boolean(ethInfo.carrier)
    readonly property string ethDevice: ethInfo.device ? String(ethInfo.device) : ""
    readonly property string ethConnection: ethInfo.connection ? String(ethInfo.connection) : ""
    readonly property string ethIp: ethInfo.ip ? String(ethInfo.ip) : ""
    readonly property string ethGateway: ethInfo.gateway ? String(ethInfo.gateway) : ""
    readonly property string ethSpeed: ethInfo.speed ? String(ethInfo.speed) : ""
    readonly property string ethMac: ethInfo.mac ? String(ethInfo.mac) : ""

    signal backRequested()
    signal networkStateChanged()

    function refresh() {
        if (!detailsProc.running)
            detailsProc.running = true;
    }

    function toggleVpn(profileName) {
        if (root.vpnBusy || XdgPaths.safeTestMode)
            return;
        root.vpnBusy = true;
        root.statusMessage = "";
        root.statusError = false;
        let cmd = ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/vpn.py", "toggle"];
        if (profileName && String(profileName).trim() !== "")
            cmd.push(String(profileName).trim());
        vpnActionProc.command = cmd;
        vpnActionProc.running = false;
        vpnActionProc.running = true;
    }

    function toggleEthernet() {
        if (root.ethBusy || !root.ethAvailable || XdgPaths.safeTestMode)
            return;
        root.ethBusy = true;
        root.statusMessage = "";
        root.statusError = false;
        let cmd = ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/vpn.py", "eth-toggle"];
        if (root.ethDevice !== "")
            cmd.push(root.ethDevice);
        ethActionProc.command = cmd;
        ethActionProc.running = false;
        ethActionProc.running = true;
    }

    spacing: Constants.sizeSm

    onIsOpenChanged: {
        if (root.isOpen) {
            root.statusMessage = "";
            root.statusError = false;
            root.refresh();
        }
    }

    Component.onCompleted: root.refresh()

    Process {
        id: detailsProc

        command: ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/vpn.py", "details"]
        stdout: StdioCollector { id: detailsOut }
        onExited: (code) => {
            if (code !== 0)
                return;
            try {
                const raw = (detailsOut.text || "").trim();
                if (raw)
                    root.details = JSON.parse(raw);
            } catch (e) {
            }
        }
    }

    Process {
        id: vpnActionProc

        stdout: StdioCollector { id: vpnActionOut }
        onExited: {
            root.vpnBusy = false;
            try {
                const res = JSON.parse((vpnActionOut.text || "").trim());
                if (res && res.ok) {
                    root.statusError = false;
                    root.statusMessage = res.action === "down"
                        ? ("VPN disconnected (" + (res.name || "") + ")")
                        : (res.action === "launch-app" ? "Opened Proton VPN" : ("VPN connected: " + (res.name || "")));
                } else if (res && res.error) {
                    root.statusError = true;
                    root.statusMessage = String(res.error);
                }
            } catch (e) {
                root.statusError = true;
                root.statusMessage = "VPN command failed";
            }
            root.refresh();
            root.networkStateChanged();
        }
    }

    Process {
        id: ethActionProc

        stdout: StdioCollector { id: ethActionOut }
        onExited: {
            root.ethBusy = false;
            try {
                const res = JSON.parse((ethActionOut.text || "").trim());
                if (res && res.ok) {
                    root.statusError = false;
                    root.statusMessage = res.action === "disconnect"
                        ? ("Ethernet disconnected (" + (res.device || "") + ")")
                        : ("Ethernet connected (" + (res.device || "") + ")");
                } else if (res && res.error) {
                    root.statusError = true;
                    root.statusMessage = String(res.error);
                }
            } catch (e) {
                root.statusError = true;
                root.statusMessage = "Ethernet command failed";
            }
            root.refresh();
            root.networkStateChanged();
        }
    }

    // Header Row
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        spacing: 6

        SvgIconButton {
            icon: "pixel-chevron-left"
            crisp: true
            iconSize: Constants.sizeLg
            flat: true
            onClicked: root.backRequested()
        }

        ThemedText {
            text: "VPN & Ethernet"
            customSize: Constants.sizeLg
            font.bold: true
            Layout.fillWidth: true
        }

        SvgIconButton {
            icon: "pixel-refresh"
            crisp: true
            iconSize: Constants.sizeMd
            flat: true
            disabled: detailsProc.running
            onClicked: root.refresh()

            RotationAnimation on rotation {
                from: 0
                to: 360
                duration: Constants.animExpressive * 2
                loops: Animation.Infinite
                running: detailsProc.running
            }
        }
    }

    ScrollView {
        id: scrollArea

        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        ScrollBar.vertical: VeyraScrollBar {
            parent: scrollArea
            anchors.right: scrollArea.right
            anchors.top: scrollArea.top
            anchors.bottom: scrollArea.bottom
        }

        ColumnLayout {
            width: scrollArea.availableWidth
            spacing: Constants.sizeSm

            // Status Banner
            Rectangle {
                visible: root.statusMessage !== ""
                Layout.fillWidth: true
                implicitHeight: statusText.implicitHeight + 14
                radius: Tokens.radiusMd
                color: root.statusError ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                border.width: Tokens.outlineWidth
                border.color: root.statusError ? Tokens.danger : Tokens.outlineActive

                ThemedText {
                    id: statusText

                    anchors.fill: parent
                    anchors.margins: 7
                    text: root.statusMessage
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    color: root.statusError ? Tokens.danger : Tokens.accent
                    wrapMode: Text.WordWrap
                }
            }

            // VPN Hero Card
            Card {
                Layout.fillWidth: true
                cardRadius: Tokens.radiusLg
                contentPadding: 10
                backgroundColor: root.vpnActive ? Tokens.surfaceAccentWarm : Tokens.surface1
                borderColor: root.vpnActive ? Tokens.outlineActive : Tokens.outlineSubtle

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeSm

                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: Tokens.radiusMd
                            color: root.vpnActive ? Tokens.accent : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: root.vpnActive ? Tokens.outlineContrast : Tokens.outlineSubtle

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: root.vpnActive ? "pixel-shield" : "pixel-shield-off"
                                crisp: true
                                iconSize: 19
                                flat: true
                                iconColor: root.vpnActive ? Tokens.surface0 : Tokens.textMuted
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Constants.sizeXs

                                ThemedText {
                                    text: root.vpnActive ? root.vpnShortName : "VPN is off"
                                    font.bold: true
                                    customSize: Constants.sizeSm + 2
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Rectangle {
                                    visible: root.vpnActive && root.vpnType !== ""
                                    implicitWidth: vpnTypeLbl.implicitWidth + Constants.sizeSm * 2
                                    implicitHeight: 20
                                    radius: Tokens.radiusPill
                                    color: Tokens.surfaceAccentStrong
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineActive

                                    ThemedText {
                                        id: vpnTypeLbl

                                        anchors.centerIn: parent
                                        text: root.vpnType
                                        customSize: Constants.sizeXs
                                        font.bold: true
                                        color: Tokens.accent
                                    }
                                }
                            }

                            ThemedText {
                                text: {
                                    if (root.vpnBusy)
                                        return "Switching connection...";
                                    if (root.vpnActive) {
                                        let parts = [];
                                        if (root.vpnIp) parts.push(root.vpnIp);
                                        if (root.vpnDevice) parts.push(root.vpnDevice);
                                        return parts.length > 0 ? parts.join(" · ") : "Connected";
                                    }
                                    return root.vpnProfiles.length > 0
                                        ? (root.vpnProfiles.length + " saved profile" + (root.vpnProfiles.length === 1 ? "" : "s"))
                                        : "No saved NetworkManager VPN profiles";
                                }
                                color: Tokens.textMuted
                                customSize: Constants.sizeXs + 1
                                font.features: ({ "tnum": 1 })
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        VeyraSwitch {
                            compact: true
                            checked: root.vpnActive
                            enabled: !root.vpnBusy
                            accessibleName: "Toggle VPN"
                            onToggled: root.toggleVpn("")
                        }
                    }

                    // Optional Proton VPN App Launcher Row
                    Item {
                        visible: root.hasProtonApp
                        Layout.fillWidth: true
                        implicitHeight: 30

                        Rectangle {
                            x: 0; y: 2
                            width: parent.width
                            height: 28
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: protonAppTap.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: 28
                            radius: Tokens.radiusMd
                            color: protonAppHover.hovered ? Tokens.surface2 : Tokens.surface0
                            border.width: Tokens.outlineWidth
                            border.color: protonAppHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 6

                                SvgIcon {
                                    icon: "pixel-shield"
                                    crisp: true
                                    iconSize: 13
                                    flat: true
                                    iconColor: Tokens.accent
                                }

                                ThemedText {
                                    text: "Open Proton VPN"
                                    customSize: Constants.sizeXs + 1
                                    font.bold: true
                                    color: Tokens.textPrimary
                                }
                            }

                            HoverHandler { id: protonAppHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                id: protonAppTap
                                onTapped: Quickshell.execDetached(["protonvpn-app"])
                            }
                        }
                    }
                }
            }

            // Ethernet Hero Card
            Card {
                Layout.fillWidth: true
                cardRadius: Tokens.radiusLg
                contentPadding: 10
                backgroundColor: root.ethConnected ? Tokens.surfaceAccentWarm : Tokens.surface1
                borderColor: root.ethConnected ? Tokens.outlineActive : Tokens.outlineSubtle

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeSm

                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: Tokens.radiusMd
                            color: root.ethConnected ? Tokens.accent : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: root.ethConnected ? Tokens.outlineContrast : Tokens.outlineSubtle

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: "pixel-ethernet"
                                crisp: true
                                iconSize: 19
                                flat: true
                                iconColor: root.ethConnected ? Tokens.surface0 : Tokens.textMuted
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Constants.sizeXs

                                ThemedText {
                                    text: root.ethConnected
                                        ? (root.ethConnection || "Ethernet")
                                        : (!root.ethAvailable
                                            ? "No Ethernet adapter"
                                            : (root.ethCarrier ? "Ethernet ready" : "Cable unplugged"))
                                    font.bold: true
                                    customSize: Constants.sizeSm + 2
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Rectangle {
                                    visible: root.ethConnected && root.ethSpeed !== ""
                                    implicitWidth: ethSpeedLbl.implicitWidth + Constants.sizeSm * 2
                                    implicitHeight: 20
                                    radius: Tokens.radiusPill
                                    color: Tokens.surfaceAccentStrong
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineActive

                                    ThemedText {
                                        id: ethSpeedLbl

                                        anchors.centerIn: parent
                                        text: root.ethSpeed
                                        customSize: Constants.sizeXs
                                        font.bold: true
                                        font.features: ({ "tnum": 1 })
                                        color: Tokens.accent
                                    }
                                }
                            }

                            ThemedText {
                                text: {
                                    if (root.ethBusy)
                                        return "Switching connection...";
                                    if (root.ethConnected) {
                                        let parts = [];
                                        if (root.ethIp) parts.push(root.ethIp);
                                        if (root.ethDevice) parts.push(root.ethDevice);
                                        return parts.length > 0 ? parts.join(" · ") : "Wired connected";
                                    }
                                    return root.ethDevice !== ""
                                        ? ("Adapter " + root.ethDevice + (root.ethCarrier ? " · Carrier detected" : " · No link"))
                                        : "No wired interface detected";
                                }
                                color: Tokens.textMuted
                                customSize: Constants.sizeXs + 1
                                font.features: ({ "tnum": 1 })
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        VeyraSwitch {
                            compact: true
                            checked: root.ethConnected
                            enabled: root.ethAvailable && (root.ethConnected || root.ethCarrier) && !root.ethBusy
                            accessibleName: "Toggle Ethernet"
                            onToggled: root.toggleEthernet()
                        }
                    }

                    // 2-column telemetry strip when connected
                    GridLayout {
                        visible: root.ethConnected
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 6
                        rowSpacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: gwCol.implicitHeight + 12
                            radius: Tokens.radiusMd
                            color: Tokens.surface0
                            border.width: 1
                            border.color: Tokens.outlineSubtle

                            ColumnLayout {
                                id: gwCol

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 8
                                spacing: 1

                                ThemedText {
                                    text: "GATEWAY"
                                    customSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.7
                                    color: Tokens.textMuted
                                }

                                ThemedText {
                                    text: root.ethGateway || "—"
                                    customSize: Constants.sizeXs + 1
                                    font.bold: true
                                    font.features: ({ "tnum": 1 })
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: macCol.implicitHeight + 12
                            radius: Tokens.radiusMd
                            color: Tokens.surface0
                            border.width: 1
                            border.color: Tokens.outlineSubtle

                            ColumnLayout {
                                id: macCol

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.margins: 8
                                spacing: 1

                                ThemedText {
                                    text: "MAC ADDRESS"
                                    customSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.7
                                    color: Tokens.textMuted
                                }

                                ThemedText {
                                    text: root.ethMac || "—"
                                    customSize: Constants.sizeXs + 1
                                    font.bold: true
                                    font.features: ({ "tnum": 1 })
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }
                }
            }

            // Saved VPN Profiles
            ColumnLayout {
                visible: root.vpnProfiles.length > 0
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    ThemedText {
                        text: "VPN PROFILES"
                        customSize: Constants.sizeXs
                        font.bold: true
                        font.letterSpacing: 0.8
                        color: Tokens.textMuted
                    }

                    Rectangle {
                        implicitWidth: profCntLbl.implicitWidth + 10
                        implicitHeight: 16
                        radius: Tokens.radiusPill
                        color: Tokens.surface2
                        border.width: 1
                        border.color: Tokens.outlineSubtle

                        ThemedText {
                            id: profCntLbl

                            anchors.centerIn: parent
                            text: String(root.vpnProfiles.length)
                            customSize: 9
                            font.bold: true
                            color: Tokens.textMuted
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                Repeater {
                    model: root.vpnProfiles

                    delegate: Rectangle {
                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: 42
                        radius: Tokens.radiusMd
                        color: modelData.active
                            ? Tokens.surfaceAccentWarm
                            : (profHover.hovered ? Tokens.surface2 : Tokens.surface1)
                        border.width: Tokens.outlineWidth
                        border.color: modelData.active
                            ? Tokens.outlineActive
                            : (profHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            SvgIcon {
                                icon: modelData.active ? "pixel-shield" : "pixel-shield-off"
                                crisp: true
                                iconSize: 15
                                flat: true
                                iconColor: modelData.active ? Tokens.accent : Tokens.textMuted
                            }

                            ThemedText {
                                text: modelData.name || "VPN"
                                customSize: Constants.sizeSm
                                font.bold: Boolean(modelData.active)
                                color: Tokens.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Rectangle {
                                visible: Boolean(modelData.type)
                                implicitWidth: pTypeLbl.implicitWidth + 10
                                implicitHeight: 18
                                radius: Tokens.radiusPill
                                color: modelData.active ? Tokens.surfaceAccentStrong : Tokens.surface2
                                border.width: 1
                                border.color: modelData.active ? Tokens.outlineActive : Tokens.outlineSubtle

                                ThemedText {
                                    id: pTypeLbl

                                    anchors.centerIn: parent
                                    text: String(modelData.type || "").toUpperCase()
                                    customSize: 9
                                    font.bold: true
                                    color: modelData.active ? Tokens.accent : Tokens.textMuted
                                }
                            }

                            ThemedText {
                                text: modelData.active ? "Active" : "Connect"
                                customSize: Constants.sizeXs
                                font.bold: true
                                color: modelData.active ? Tokens.accent : Tokens.textMuted
                            }
                        }

                        HoverHandler { id: profHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: root.toggleVpn(modelData.name)
                        }
                    }
                }
            }

            Item { Layout.preferredHeight: 4 }
        }
    }
}
