import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property bool expanded: false
    property bool isActive: false
    property bool powerBusy: false
    property bool softBlocked: false
    property bool hardBlocked: false
    property var btList: []
    property bool isScanning: false
    property bool timedOut: false
    property bool isVisible: true
    property bool adapterAvailable: true
    property string adapterName: ""
    property string connectingMac: ""
    property string statusMessage: ""
    property bool actionFailed: false

    property string forgetMac: ""
    property string forgetName: ""

    readonly property var pairedList: {
        const result = [];
        for (let i = 0; i < root.btList.length; i++) {
            if (root.btList[i].paired || root.btList[i].connected)
                result.push(root.btList[i]);
        }
        return result;
    }
    readonly property var availableList: {
        const result = [];
        for (let i = 0; i < root.btList.length; i++) {
            if (!root.btList[i].paired && !root.btList[i].connected)
                result.push(root.btList[i]);
        }
        return result;
    }
    readonly property int connectedCount: {
        let count = 0;
        for (let i = 0; i < root.btList.length; i++) {
            if (root.btList[i].connected)
                count++;
        }
        return count;
    }

    signal connect(string mac)
    signal forgetDevice(string mac)
    signal refreshRequested()
    signal powerRequested()

    onExpandedChanged: {
        if (!expanded) {
            root.forgetMac = "";
            root.forgetName = "";
        }
    }

    Layout.fillWidth: true
    Layout.fillHeight: expanded
    implicitHeight: expanded ? 180 : 0
    opacity: expanded ? 1 : 0
    visible: opacity > 0
    clip: true
    radius: 0
    color: "transparent"
    border.width: 0

    // Keep all icons stroked per docs/DESIGN.md (no filled silhouettes mixed with stroked icons).
    function deviceIcon(device) {
        const kind = String(device.icon || "").toLowerCase();
        if (kind.indexOf("keyboard") >= 0)
            return "pixel-keyboard";
        if (kind.indexOf("mouse") >= 0 || kind.indexOf("pointing") >= 0)
            return "pixel-cursor";
        if (kind.indexOf("gaming") >= 0 || kind.indexOf("joystick") >= 0 || kind.indexOf("gamepad") >= 0)
            return "pixel-gamepad";
        if (kind.indexOf("audio") >= 0 || kind.indexOf("headset") >= 0 || kind.indexOf("headphone") >= 0 || kind.indexOf("speaker") >= 0)
            return "pixel-music";
        if (kind.indexOf("computer") >= 0 || kind.indexOf("display") >= 0 || kind.indexOf("laptop") >= 0)
            return "pixel-monitor";
        return device.connected ? "pixel-bluetooth" : "pixel-bluetooth-off";
    }

    function deviceBadge(device) {
        if (device.battery !== null && device.battery !== undefined && Number(device.battery) >= 0)
            return Number(device.battery) + "%";
        return "";
    }

    function deviceSubtitle(device, isPaired) {
        let parts = [];
        if (device.connected)
            parts.push("Connected");
        else if (isPaired)
            parts.push("Paired");
        else
            parts.push("Tap to pair");

        if (device.device_type && device.device_type !== "Device")
            parts.push(device.device_type);
        else if (!isPaired && device.proximity)
            parts.push(device.proximity);

        return parts.join(" · ");
    }

    ColumnLayout {
        id: panelContent
        anchors.fill: parent
        spacing: Constants.sizeSm

        BluetoothHeroCard {
            Layout.fillWidth: true
            adapterAvailable: root.adapterAvailable
            powered: root.isActive
            powerBusy: root.powerBusy
            scanning: root.isScanning
            softBlocked: root.softBlocked
            hardBlocked: root.hardBlocked
            adapterName: root.adapterName
            connectedCount: root.connectedCount
            pairedCount: root.pairedList.length
            onPowerRequested: root.powerRequested()
        }

        // Structured feedback banner
        Card {
            visible: root.statusMessage !== ""
            Layout.fillWidth: true
            cardRadius: Tokens.radiusMd
            contentPadding: Constants.sizeSm + 2
            backgroundColor: root.actionFailed ? Tokens.dangerTint : Tokens.surfaceAccentWarm
            borderColor: root.actionFailed ? Tokens.danger : Tokens.outlineActive

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                SvgIcon {
                    icon: root.actionFailed ? "pixel-warning" : "pixel-check"
                    iconSize: 15
                    flat: true
                    iconColor: root.actionFailed ? Tokens.danger : Tokens.accent
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 2
                }

                ThemedText {
                    text: root.statusMessage
                    color: Tokens.textPrimary
                    customSize: Constants.sizeXs + 2
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }

        // Inline confirmation card before removing a paired device
        Card {
            visible: root.forgetMac !== ""
            Layout.fillWidth: true
            cardRadius: Tokens.radiusLg
            contentPadding: Constants.sizeMd
            backgroundColor: Tokens.dangerTint
            borderColor: Tokens.danger

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    SvgIcon { icon: "pixel-warning"; iconSize: 16; flat: true; iconColor: Tokens.danger }
                    ThemedText {
                        text: "Remove Bluetooth device?"
                        color: Tokens.textPrimary
                        customSize: Constants.sizeSm + 1
                        font.bold: true
                        Layout.fillWidth: true
                    }
                }

                ThemedText {
                    text: 'Unpair and forget "' + (root.forgetName || root.forgetMac) + '"? You will need to pair it again to reconnect.'
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 2
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    Item { Layout.fillWidth: true }

                    VeyraButton {
                        text: "Cancel"
                        variant: "secondary"
                        onClicked: {
                            root.forgetMac = "";
                            root.forgetName = "";
                        }
                    }

                    VeyraButton {
                        text: "Remove"
                        variant: "danger"
                        onClicked: {
                            const mac = root.forgetMac;
                            root.forgetMac = "";
                            root.forgetName = "";
                            root.forgetDevice(mac);
                        }
                    }
                }
            }
        }

        // Empty / Off / Scanning state card
        Card {
            visible: root.btList.length === 0
            Layout.fillWidth: true
            cardRadius: Tokens.radiusLg
            contentPadding: Constants.sizeMd
            backgroundColor: Tokens.surface1
            borderColor: Tokens.outlineSubtle

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    width: Constants.size2Xl
                    height: Constants.size2Xl
                    visible: root.isActive && root.isScanning

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "pixel-refresh"
                        iconColor: Tokens.accent
                        iconSize: Constants.sizeLg
                        flat: true
                    }

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: Constants.animExpressive * 2
                        loops: Animation.Infinite
                        running: root.expanded && root.isScanning && root.btList.length === 0
                    }
                }

                GhostEmptyState {
                    visible: !(root.isActive && root.isScanning)
                    Layout.fillWidth: true
                    crisp: true
                    icon: !root.adapterAvailable || root.hardBlocked ? "pixel-warning" : "pixel-bluetooth-off"
                    text: root.hardBlocked
                        ? "Bluetooth is hardware-blocked"
                        : (!root.adapterAvailable
                            ? "No Bluetooth adapter available"
                            : (!root.isActive
                                ? "Bluetooth is turned off"
                                : "No devices found yet"))
                }

                ThemedText {
                    visible: root.isActive && root.isScanning
                    Layout.alignment: Qt.AlignHCenter
                    text: "Searching for nearby devices…"
                    color: Tokens.textPrimary
                    font.bold: true
                    customSize: Constants.sizeSm
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: root.hardBlocked
                        ? "Toggle your laptop's wireless switch or BIOS setting to enable Bluetooth."
                        : (!root.adapterAvailable
                            ? "Check that the Bluetooth adapter is enabled and the BlueZ service is running."
                            : (!root.isActive
                                ? "Use the switch above to turn Bluetooth on and discover devices."
                                : (root.isScanning
                                    ? "Put your headphones, keyboard, or other device into pairing mode."
                                    : "Tap the refresh button above to scan again.")))
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            visible: root.btList.length > 0
            ScrollBar.vertical: VeyraScrollBar {}

            ColumnLayout {
                width: parent.width
                spacing: Constants.sizeSm

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    visible: root.pairedList.length > 0

                    RowLayout {
                        Layout.fillWidth: true
                        ThemedText {
                            text: "MY DEVICES"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            font.letterSpacing: 0.7
                            color: Tokens.textMuted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, pairedCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: root.connectedCount > 0 ? Tokens.surfaceAccentWarm : Tokens.surface2
                            border.width: 1
                            border.color: root.connectedCount > 0 ? Tokens.outlineActive : Tokens.outlineSubtle
                            ThemedText {
                                id: pairedCnt
                                anchors.centerIn: parent
                                text: String(root.pairedList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: root.connectedCount > 0 ? Tokens.accent : Tokens.textMuted
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: width >= 480 ? 2 : 1
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: root.pairedList

                            ControlCenterListDelegate {
                                bentoTile: true
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                titleText: modelData.name
                                subtitleText: root.deviceSubtitle(modelData, true)
                                badgeText: root.deviceBadge(modelData)
                                iconName: root.deviceIcon(modelData)
                                isActive: modelData.connected
                                isConnecting: root.connectingMac === modelData.mac
                                canForget: true
                                onClicked: root.connect(modelData.mac)
                                onDisconnectClicked: root.connect(modelData.mac)
                                onForgetClicked: {
                                    root.forgetMac = modelData.mac;
                                    root.forgetName = modelData.name || modelData.mac;
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    visible: root.availableList.length > 0

                    RowLayout {
                        Layout.fillWidth: true
                        ThemedText {
                            text: "NEARBY DEVICES"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            font.letterSpacing: 0.7
                            color: Tokens.textMuted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, nearCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: Tokens.surface2
                            border.width: 1
                            border.color: Tokens.outlineSubtle
                            ThemedText {
                                id: nearCnt
                                anchors.centerIn: parent
                                text: String(root.availableList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Tokens.textMuted
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: width >= 480 ? 2 : 1
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: root.availableList

                            ControlCenterListDelegate {
                                bentoTile: true
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                titleText: modelData.name
                                subtitleText: root.deviceSubtitle(modelData, false)
                                badgeText: root.deviceBadge(modelData)
                                iconName: root.deviceIcon(modelData)
                                isActive: false
                                isConnecting: root.connectingMac === modelData.mac
                                connectLabel: "Pair"
                                onClicked: root.connect(modelData.mac)
                            }
                        }
                    }
                }
            }
        }
    }

    transform: Translate {
        y: root.expanded ? 0 : -Constants.sizeSm
        Behavior on y {
            NumberAnimation {
                duration: Constants.animNormal
                easing.type: Easing.OutCubic
            }
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Constants.animNormal
            easing.type: root.expanded ? Easing.Linear : Easing.OutCubic
        }
    }
}
