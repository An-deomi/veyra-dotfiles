import "Components"
import QtQuick
import Quickshell
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Windows
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool quickSettingsOpen: false
    property var notificationService
    property int activePageIndex: 0
    property string audioMode: "out"
    property real extraExpandedHeight: 0
    property int _closingPageIndex: 0
    property int _prevPageIndex: 0

    function isSubPageLoaded(pageIdx) {
        return (root.quickSettingsOpen || resetPageTimer.running)
            && (root.activePageIndex === pageIdx || root._closingPageIndex === pageIdx);
    }

    function resetView() {
        root.activePageIndex = 0;
    }

    onQuickSettingsOpenChanged: {
        if (!quickSettingsOpen) {
            resetPageTimer.restart();
        } else {
            resetPageTimer.stop();
            root.resetView();
        }
    }

    onActivePageIndexChanged: {
        if (root._prevPageIndex !== 0 && root._prevPageIndex !== root.activePageIndex) {
            root._closingPageIndex = root._prevPageIndex;
            subPageUnloadTimer.restart();
        }
        root._prevPageIndex = root.activePageIndex;
        if (root.activePageIndex === 3 && root.quickSettingsOpen)
            Qt.callLater(SystemInfoService.refreshBatteryHardwareDetails);
    }

    implicitWidth: Math.max(588, mainPage.implicitWidth)
    implicitHeight: root.activePageIndex === 0
        ? mainPage.implicitHeight
        : Math.max(mainPage.implicitHeight + extraExpandedHeight, 416)

    Timer {
        id: subPageUnloadTimer

        interval: Math.round(180 * Constants.durationFactor) + 50
        repeat: false
        onTriggered: {
            if (root._closingPageIndex !== root.activePageIndex)
                root._closingPageIndex = 0;
        }
    }

    Timer {
        id: resetPageTimer

        interval: Math.round(180 * Constants.durationFactor) + 50
        repeat: false
        onTriggered: {
            if (!root.quickSettingsOpen)
                root.resetView();

        }
    }

    Item {
        id: stackContainer

        anchors.fill: parent
        clip: true

        ColumnLayout {
            id: mainPage

            width: parent.width
            spacing: 10
            x: root.activePageIndex === 0 ? 0 : -parent.width

            // Row 1: 4 Chunky Hero Tiles side-by-side
            RowLayout {
                id: heroTilesRow

                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 8

                WifiControl {
                    id: wifiControl

                    tileStyle: "hero"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 88
                    isVisible: root.quickSettingsOpen
                    expanded: root.activePageIndex === 1
                    onMenuClicked: {
                        root.activePageIndex = 1;
                    }
                }

                BluetoothControl {
                    id: btControl

                    tileStyle: "hero"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 88
                    isVisible: root.quickSettingsOpen
                    expanded: root.activePageIndex === 2
                    onMenuClicked: {
                        root.activePageIndex = 2;
                    }
                }

                HotspotControl {
                    id: hotspotBtn

                    tileStyle: "hero"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 88
                    isVisible: root.quickSettingsOpen
                    onMenuClicked: {
                        root.activePageIndex = 4;
                    }
                }

                EthernetVpnHeroControl {
                    id: ethernetVpnHero

                    tileStyle: "hero"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 88
                    ethernetConnected: wifiControl.ethernetConnected
                    ethernetConnection: wifiControl.ethernetConnection
                    ethernetDevice: wifiControl.ethernetDevice
                    vpnActive: vpnBtn.isActive
                    vpnBusy: vpnBtn.vpnBusy
                    vpnName: vpnBtn.vpnName
                    vpnDevice: vpnBtn.vpnDevice
                    vpnShortName: vpnBtn.shortServerName
                    hasProtonApp: vpnBtn.hasProtonApp
                    onVpnToggleRequested: vpnBtn.toggleVpn()
                    onMenuClicked: root.activePageIndex = 7
                    onEthernetRefreshRequested: wifiControl.refreshStatus()
                }
            }

            // Row 2: Balanced 4x2 Quick-Toggle Pill Grid
            GridLayout {
                id: quickTogglesGrid

                Layout.fillWidth: true
                Layout.fillHeight: false
                columns: 4
                columnSpacing: 6
                rowSpacing: 6

                NightLightControl {
                    id: nightLightBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                }

                CaffeineControl {
                    id: caffeineBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                }

                GameModeControl {
                    id: gamepadBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                }

                DoNotDisturbControl {
                    id: dndBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                }

                Item {
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38

                    VpnControl {
                        id: vpnBtn

                        anchors.fill: parent
                        tileStyle: "pill"
                        openAppOnMenuClick: false
                        isVisible: root.quickSettingsOpen
                        visible: wifiControl.ethernetConnected
                        onMenuClicked: root.activePageIndex = 7
                    }

                    MicControl {
                        id: micBtn

                        anchors.fill: parent
                        tileStyle: "pill"
                        visible: !wifiControl.ethernetConnected
                        onMenuClicked: {
                            root.audioMode = "in";
                            root.activePageIndex = 5;
                        }
                    }
                }

                ShaderControl {
                    id: shaderBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                    onMenuClicked: root.activePageIndex = 6
                }

                PixelModeControl {
                    id: pixelModeBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                }

                BatteryLimitControl {
                    id: batteryLimitBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                    isVisible: root.quickSettingsOpen
                    onMenuClicked: root.activePageIndex = 3
                }
            }

            // Row 3: Chunky Sliders
            Item {
                Layout.fillWidth: true
                implicitHeight: sliderCol.implicitHeight + 20 + Tokens.cardShadowOffset

                Rectangle {
                    x: 0
                    y: Tokens.cardShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    id: sliderPanel

                    x: 0
                    y: 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        id: sliderCol

                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        anchors.topMargin: 10
                        anchors.bottomMargin: 10
                        spacing: 8

                        BrightnessSlider {
                            Layout.fillWidth: true
                            label: ""
                            iconButtonStyle: true
                            isVisible: root.quickSettingsOpen
                        }

                        VolumeSlider {
                            Layout.fillWidth: true
                            label: ""
                            iconButtonStyle: true
                            openAudioOnIconClick: true
                            iconTooltip: "Open Audio Center"
                            onAudioPageRequested: {
                                root.audioMode = "out";
                                root.activePageIndex = 5;
                            }
                        }
                    }
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }

            }

        }


        Loader {
            id: wifiPageLoader

            width: parent.width
            height: parent.height
            x: root.activePageIndex === 1 ? 0 : parent.width
            active: root.isSubPageLoaded(1)

            sourceComponent: Component {
                ColumnLayout {
                    id: wifiPage
        
                    spacing: Constants.sizeSm
        
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        spacing: 6
        
                        SvgIconButton {
                            icon: "pixel-chevron-left"
                            crisp: true
                            iconSize: Constants.sizeLg
                            flat: true
                            onClicked: root.activePageIndex = 0
                        }
        
                        ThemedText {
                            text: "Wi-Fi"
                            customSize: Constants.sizeLg
                            font.bold: true
                            Layout.fillWidth: true
                        }
        
                        SvgIconButton {
                            icon: "pixel-refresh"
                            crisp: true
                            iconSize: Constants.sizeMd
                            flat: true
                            onClicked: wifiList.showSavedProfiles ? wifiList.loadSavedProfiles() : wifiControl.scan(true)
                            visible: wifiList.showSavedProfiles || wifiControl.isActive
        
                            RotationAnimation on rotation {
                                from: 0
                                to: 360
                                duration: Constants.animExpressive * 2
                                loops: Animation.Infinite
                                running: !wifiList.showSavedProfiles && wifiControl.isScanning
                            }
                        }
                    }
        
                    WifiList {
                        id: wifiList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        isVisible: root.quickSettingsOpen
                        expanded: root.activePageIndex === 1
                        isActive: wifiControl.isActive
                        wifiConnected: wifiControl.wifiConnected
                        connectedSsid: wifiControl.connectedSsid
                        wifiIp: wifiControl.wifiIp
                        wifiBand: wifiControl.wifiBand
                        wifiChannel: wifiControl.wifiChannel
                        activeSignal: wifiControl.activeSignal
                        activeProfileUuid: wifiControl.activeProfileUuid
                        activeCanShare: wifiControl.activeCanShare
                        qrAvailable: wifiControl.qrAvailable
                        wifiList: wifiControl.wifiList
                        isScanning: wifiControl.isScanning
                        onConnect: (ssid) => {
                            return wifiControl.connect(ssid);
                        }
                        onPowerToggled: wifiControl.toggle()
                        connecting: wifiControl.isConnecting
                        connectError: wifiControl.connectError
                        connectErrorSsid: wifiControl.connectingSsid
                        connectionStatus: wifiControl.connectionStatus
                        connectionStatusSuccess: wifiControl.connectionStatusSuccess
                        onConnectWithPassword: (ssid, password) => {
                            return wifiControl.connectWithPassword(ssid, password);
                        }
                        onPasswordCancelled: wifiControl.connectError = ""
                        onRefreshRequested: {
                            wifiControl.scan(true);
                        }
                    }
        
        
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Loader {
            id: hotspotPageLoader

            width: parent.width
            height: parent.height
            x: root.activePageIndex === 4 ? 0 : parent.width
            active: root.isSubPageLoaded(4)

            sourceComponent: Component {
                ColumnLayout {
                    id: hotspotPageCol
        
                    spacing: Constants.sizeSm
        
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        spacing: 6
        
                        SvgIconButton {
                            icon: "pixel-chevron-left"
                            crisp: true
                            iconSize: Constants.sizeLg
                            flat: true
                            onClicked: root.activePageIndex = 0
                        }
        
                        ThemedText {
                            text: "Hotspot"
                            customSize: Constants.sizeLg
                            font.bold: true
                            Layout.fillWidth: true
                        }
        
                        SvgIconButton {
                            icon: "pixel-refresh"
                            crisp: true
                            iconSize: Constants.sizeMd
                            flat: true
                            onClicked: hotspotPage.refreshSnapshot(true)
                        }
        
                    }
        
                    HotspotPage {
                        id: hotspotPage
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        isOpen: root.activePageIndex === 4 && root.quickSettingsOpen
                        profileName: hotspotBtn.profileName
                        hotspotActive: hotspotBtn.isActive
                        busy: hotspotBtn.busy
                        actionMessage: hotspotBtn.statusMessage
                        actionError: hotspotBtn.statusError
                        onToggleRequested: hotspotBtn.clicked()
                        onSwitch24GHzStartRequested: hotspotBtn.startWith24GHz()
                    }
        
        
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Loader {
            id: audioPageLoader

            width: parent.width
            height: parent.height
            x: root.activePageIndex === 5 ? 0 : parent.width
            active: root.isSubPageLoaded(5)

            sourceComponent: Component {
                ColumnLayout {
                    id: audioPageCol
        
                    spacing: Constants.sizeSm
        
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        spacing: 6
        
                        SvgIconButton {
                            icon: "pixel-chevron-left"
                            crisp: true
                            iconSize: Constants.sizeLg
                            flat: true
                            onClicked: root.activePageIndex = 0
                        }
        
                        ThemedText {
                            text: "Audio Center"
                            customSize: Constants.sizeLg
                            font.bold: true
                            Layout.fillWidth: true
                        }
        
                        SvgIconButton {
                            icon: "pixel-refresh"
                            crisp: true
                            iconSize: Constants.sizeMd
                            flat: true
                            onClicked: audioPage.refresh()
                        }
        
                    }
        
                    AudioPage {
                        id: audioPage
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        isOpen: root.activePageIndex === 5 && root.quickSettingsOpen
                        mode: root.audioMode
                        onModeRequested: (requestedMode) => { root.audioMode = requestedMode; }
                    }
        
        
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Loader {
            id: batteryPageLoader

            width: parent.width
            height: parent.height
            x: root.activePageIndex === 3 ? 0 : parent.width
            active: root.isSubPageLoaded(3)

            sourceComponent: Component {
                BatteryPage {
                    batteryLimitActive: batteryLimitBtn.isLimitActive
                    batteryLimitDisabled: batteryLimitBtn.disabled
                    onBackRequested: root.activePageIndex = 0
                    onBatteryLimitToggleRequested: batteryLimitBtn.clicked()
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Loader {
            id: bluetoothPageLoader

            width: parent.width
            height: parent.height
            x: root.activePageIndex === 2 ? 0 : parent.width
            active: root.isSubPageLoaded(2)

            sourceComponent: Component {
                ColumnLayout {
                    id: bluetoothPage
        
                    spacing: Constants.sizeSm
        
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        spacing: 6
        
                        SvgIconButton {
                            icon: "pixel-chevron-left"
                            crisp: true
                            iconSize: Constants.sizeLg
                            flat: true
                            onClicked: root.activePageIndex = 0
                        }
        
                        ThemedText {
                            text: "Bluetooth"
                            customSize: Constants.sizeLg
                            font.bold: true
                            Layout.fillWidth: true
                        }
        
                        SvgIconButton {
                            icon: "pixel-refresh"
                            crisp: true
                            iconSize: Constants.sizeMd
                            flat: true
                            onClicked: btControl.scan()
                            visible: btControl.isActive
        
                            RotationAnimation on rotation {
                                from: 0
                                to: 360
                                duration: Constants.animExpressive * 2
                                loops: Animation.Infinite
                                running: btControl.isScanning
                            }
        
                        }
        
                    }
        
                    BluetoothList {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        isVisible: root.quickSettingsOpen
                        expanded: root.activePageIndex === 2
                        isActive: btControl.isActive
                        powerBusy: btControl.powerBusy
                        softBlocked: btControl.softBlocked
                        hardBlocked: btControl.hardBlocked
                        btList: btControl.btList
                        isScanning: btControl.isScanning
                        connectingMac: btControl.connectingMac
                        statusMessage: btControl.statusMessage
                        actionFailed: btControl.actionFailed
                        adapterAvailable: btControl.adapterAvailable
                        adapterName: btControl.adapterName
                        onConnect: (mac) => {
                            return btControl.connect(mac);
                        }
                        onForgetDevice: (mac) => btControl.removeDevice(mac)
                        onRefreshRequested: {
                            btControl.scan();
                        }
                        onPowerRequested: btControl.toggle()
                    }
        
        
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Loader {
            id: shaderPageLoader

            width: parent.width
            height: parent.height
            x: root.activePageIndex === 6 ? 0 : parent.width
            active: root.isSubPageLoaded(6)

            sourceComponent: Component {
                ShaderPage {
                    onBackRequested: root.activePageIndex = 0
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

        Loader {
            id: vpnEthernetPageLoader

            width: parent.width
            height: parent.height
            x: root.activePageIndex === 7 ? 0 : parent.width
            active: root.isSubPageLoaded(7)

            sourceComponent: Component {
                VpnEthernetPage {
                    isOpen: root.activePageIndex === 7 && root.quickSettingsOpen
                    onBackRequested: root.activePageIndex = 0
                    onNetworkStateChanged: {
                        vpnBtn.refreshStatus();
                        wifiControl.refreshStatus();
                    }
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Math.round(180 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

    }

}
