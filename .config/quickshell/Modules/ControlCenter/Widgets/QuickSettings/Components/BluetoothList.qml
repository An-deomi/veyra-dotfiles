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
            return "keyboard";
        if (kind.indexOf("mouse") >= 0 || kind.indexOf("pointing") >= 0)
            return "cursor";
        if (kind.indexOf("gaming") >= 0 || kind.indexOf("joystick") >= 0 || kind.indexOf("gamepad") >= 0)
            return "gamepad";
        if (kind.indexOf("audio") >= 0 || kind.indexOf("headset") >= 0 || kind.indexOf("headphone") >= 0 || kind.indexOf("speaker") >= 0)
            return "music";
        if (kind.indexOf("computer") >= 0 || kind.indexOf("display") >= 0 || kind.indexOf("laptop") >= 0)
            return "monitor";
        return device.connected ? "bluetooth" : "bluetooth-off";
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
            cardRadius: Chrome.radiusMd
            contentPadding: Constants.sizeSm + 2
            backgroundColor: root.actionFailed ? Chrome.attentionTint : Chrome.accentTint
            borderColor: root.actionFailed ? Chrome.attention : Chrome.accentTintStrong

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                SvgIcon {
                    icon: root.actionFailed ? "warning" : "check"
                    iconSize: 15
                    flat: true
                    iconColor: root.actionFailed ? Chrome.attention : Theme.accent
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 2
                }

                ThemedText {
                    text: root.statusMessage
                    color: Theme.fg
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
            cardRadius: Chrome.radiusLg
            contentPadding: Constants.sizeMd
            backgroundColor: Chrome.attentionTint
            borderColor: Chrome.attention

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    SvgIcon { icon: "warning"; iconSize: 16; flat: true; iconColor: Chrome.attention }
                    ThemedText {
                        text: "Remove Bluetooth device?"
                        color: Theme.fg
                        customSize: Constants.sizeSm + 1
                        font.bold: true
                        Layout.fillWidth: true
                    }
                }

                ThemedText {
                    text: 'Unpair and forget "' + (root.forgetName || root.forgetMac) + '"? You will need to pair it again to reconnect.'
                    color: Theme.muted
                    customSize: Constants.sizeXs + 2
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: cancelForgetLbl.implicitWidth + Constants.sizeMd * 2
                        implicitHeight: 32
                        radius: Chrome.radiusSm
                        color: Theme.bgSecondary
                        border.width: Chrome.borderWidth
                        border.color: Chrome.borderColor

                        ThemedText {
                            id: cancelForgetLbl
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: Theme.fg
                            customSize: Constants.sizeXs + 1
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                root.forgetMac = "";
                                root.forgetName = "";
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: confirmForgetLbl.implicitWidth + Constants.sizeMd * 2
                        implicitHeight: 32
                        radius: Chrome.radiusSm
                        color: Chrome.attention

                        ThemedText {
                            id: confirmForgetLbl
                            anchors.centerIn: parent
                            text: "Remove"
                            color: Theme.bg
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                const mac = root.forgetMac;
                                root.forgetMac = "";
                                root.forgetName = "";
                                root.forgetDevice(mac);
                            }
                        }
                    }
                }
            }
        }

        // Empty / Off / Scanning state card
        Card {
            visible: root.btList.length === 0
            Layout.fillWidth: true
            cardRadius: Chrome.radiusLg
            contentPadding: Constants.sizeLg
            backgroundColor: Theme.bgSecondary
            borderColor: Chrome.borderColor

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
                        icon: "reload"
                        iconColor: Theme.accent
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
                    icon: !root.adapterAvailable || root.hardBlocked ? "warning" : "bluetooth-off"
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
                    color: Theme.fg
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
                    color: Theme.muted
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
            ScrollBar.vertical.policy: ScrollBar.AsNeeded

            ColumnLayout {
                width: parent.width
                spacing: Constants.sizeMd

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
                            color: Theme.muted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, pairedCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: root.connectedCount > 0 ? Chrome.accentTint : Theme.bgSecondary
                            ThemedText {
                                id: pairedCnt
                                anchors.centerIn: parent
                                text: String(root.pairedList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: root.connectedCount > 0 ? Theme.accent : Theme.muted
                            }
                        }
                    }

                    Repeater {
                        model: root.pairedList

                        ControlCenterListDelegate {
                            Layout.fillWidth: true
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
                            color: Theme.muted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, nearCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: Theme.bgSecondary
                            ThemedText {
                                id: nearCnt
                                anchors.centerIn: parent
                                text: String(root.availableList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Theme.muted
                            }
                        }
                    }

                    Repeater {
                        model: root.availableList

                        ControlCenterListDelegate {
                            Layout.fillWidth: true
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
