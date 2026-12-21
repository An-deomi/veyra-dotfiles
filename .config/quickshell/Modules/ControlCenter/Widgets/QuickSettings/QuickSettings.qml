import "Components"
import QtQuick
import Quickshell
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io
import Quickshell.Services.UPower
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
        if (root.activePageIndex === 3 && root.quickSettingsOpen)
            Qt.callLater(batteryPage.refreshHardwareDetails);
    }

    implicitWidth: Math.max(588, mainPage.implicitWidth)
    implicitHeight: root.activePageIndex === 0
        ? mainPage.implicitHeight
        : Math.max(mainPage.implicitHeight + extraExpandedHeight, 416)

    Timer {
        id: resetPageTimer

        interval: Constants.animNormal + 50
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

                PowerSaverControl {
                    id: powerSaverBtn

                    tileStyle: "hero"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 88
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

                VpnControl {
                    id: vpnBtn

                    tileStyle: "pill"
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 38
                    isVisible: root.quickSettingsOpen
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
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }

            }

        }

        ColumnLayout {
            id: wifiPage

            spacing: Constants.sizeSm
            width: parent.width
            height: parent.height
            x: root.activePageIndex === 1 ? 0 : parent.width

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

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }

            }

        }

        ColumnLayout {
            id: hotspotPageCol

            spacing: Constants.sizeSm
            width: parent.width
            height: parent.height
            x: root.activePageIndex === 4 ? 0 : parent.width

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

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }

            }

        }

        ColumnLayout {
            id: audioPageCol

            spacing: Constants.sizeSm
            width: parent.width
            height: parent.height
            x: root.activePageIndex === 5 ? 0 : parent.width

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

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }

            }

        }

        ColumnLayout {
            id: batteryPage

            property var hardwareDetails: ({})
            readonly property var dev: UPower.displayDevice
            readonly property bool devReady: dev !== null && dev.ready
            readonly property int st: devReady ? dev.state : UPowerDeviceState.Unknown
            readonly property bool charging: st === UPowerDeviceState.Charging
            readonly property bool discharging: st === UPowerDeviceState.Discharging
            readonly property real watts: devReady ? Math.abs(dev.changeRate) : 0
            readonly property real upowerHealth: Number(hardwareDetails.healthPercentage || 0)
            readonly property bool directHealthAvailable: devReady && dev.healthSupported && dev.healthPercentage > 0
            readonly property bool reportedHealthAvailable: directHealthAvailable || upowerHealth > 0
            readonly property real fullCapacityWh: devReady && dev.energyCapacity > 0
                ? dev.energyCapacity : Number(hardwareDetails.fullCapacityWh || 0)
            readonly property real remainingEnergyWh: devReady && dev.energy > 0 ? dev.energy : 0
            readonly property real reportedHealth: directHealthAvailable ? dev.healthPercentage : upowerHealth
            readonly property real designCapacityWh: Number(hardwareDetails.designCapacityWh || 0) > 0
                ? Number(hardwareDetails.designCapacityWh)
                : (reportedHealthAvailable && fullCapacityWh > 0
                    ? fullCapacityWh / (reportedHealth / 100) : 0)
            readonly property real healthPercent: reportedHealthAvailable
                ? Math.max(0, Math.min(100, reportedHealth))
                : (designCapacityWh > 0 && fullCapacityWh > 0
                    ? Math.max(0, Math.min(100, fullCapacityWh / designCapacityWh * 100)) : 0)
            readonly property bool healthAvailable: healthPercent > 0
            readonly property real wearPercent: healthAvailable ? Math.max(0, 100 - healthPercent) : 0
            readonly property string healthLabel: {
                if (!healthAvailable)
                    return "Not reported";
                if (healthPercent >= 80)
                    return "Good";
                if (healthPercent >= 60)
                    return "Reduced capacity";
                if (healthPercent >= 40)
                    return "Degraded";
                return "Heavily worn";
            }
            readonly property string modelName: {
                const manufacturer = String(hardwareDetails.manufacturer || "").trim();
                const model = String(hardwareDetails.model || (devReady ? dev.model : "") || "").trim();
                return manufacturer && model ? manufacturer + " · " + model : (model || manufacturer);
            }
            readonly property string hardwareSourceText: String(hardwareDetails.source || "").trim()
            readonly property string voltageText: Number(hardwareDetails.voltage) > 0
                ? Number(hardwareDetails.voltage).toFixed(2) + " V" : "—"
            readonly property string powerUsageLabel: charging ? "CHARGE RATE" : (discharging ? "POWER DRAW" : "POWER USAGE")
            readonly property string powerUsageText: devReady && Number.isFinite(watts)
                ? watts.toFixed(1) + " W" : "—"
            readonly property string timeRemainingLabel: charging ? "TIME TO FULL" : (discharging ? "TIME LEFT" : "TIME REMAINING")
            readonly property string timeRemainingText: {
                if (charging)
                    return fmtTime(devReady ? dev.timeToFull : 0);
                if (discharging)
                    return fmtTime(devReady ? dev.timeToEmpty : 0);
                if (st === UPowerDeviceState.FullyCharged)
                    return "Fully charged";
                return "—";
            }
            readonly property string stateText: {
                if (st === UPowerDeviceState.FullyCharged)
                    return "Fully charged";
                if (st === UPowerDeviceState.Empty)
                    return "Empty";
                if (st === UPowerDeviceState.PendingCharge || st === UPowerDeviceState.PendingDischarge)
                    return "Not charging";
                if (discharging)
                    return "On battery";
                return "Power status unavailable";
            }
            readonly property string batteryIcon: charging ? "pixel-battery-charging" : (discharging ? "pixel-battery-medium" : "pixel-battery-full")
            readonly property string chargeDetail: charging
                ? "AC power connected"
                : (discharging ? "Battery power" : stateText)

            function refreshHardwareDetails() {
                if (batteryHardwareProc.running)
                    batteryHardwareProc.running = false;
                batteryHardwareProc.running = true;
            }

            function fmtTime(sec) {
                if (!sec || sec <= 0)
                    return "Calculating...";
                let h = Math.floor(sec / 3600);
                let m = Math.round((sec % 3600) / 60);
                if (m === 60) {
                    h += 1;
                    m = 0;
                }
                return h > 0 ? (h + "h " + m + "m") : (m + " min");
            }

            Process {
                id: batteryHardwareProc

                command: ["python3", Quickshell.shellDir + "/Scripts/system/battery_details.py"]
                onExited: (exitCode) => {
                    if (exitCode !== 0) {
                        const errorText = batteryHardwareError.text.trim();
                        batteryPage.hardwareDetails = ({ available: false, error: errorText || ("Battery reader exited with code " + exitCode) });
                        console.warn("Veyra: battery hardware reader failed:", batteryPage.hardwareDetails.error);
                        return;
                    }
                    try {
                        const raw = batteryHardwareOutput.text.trim();
                        batteryPage.hardwareDetails = raw ? JSON.parse(raw) : ({ available: false, error: "Battery reader returned no data" });
                    } catch (error) {
                        batteryPage.hardwareDetails = ({ available: false, error: String(error) });
                        console.warn("Veyra: could not parse battery hardware details:", error);
                    }
                }

                stdout: StdioCollector {
                    id: batteryHardwareOutput
                }

                stderr: StdioCollector {
                    id: batteryHardwareError
                }
            }

            spacing: Constants.sizeSm
            width: parent.width
            height: parent.height
            x: root.activePageIndex === 3 ? 0 : parent.width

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
                    text: "Battery & power"
                    customSize: Constants.sizeLg
                    font.bold: true
                    Layout.fillWidth: true
                }

                SvgIconButton {
                    icon: "pixel-refresh"
                    crisp: true
                    iconSize: Constants.sizeMd
                    flat: true
                    disabled: batteryHardwareProc.running
                    onClicked: batteryPage.refreshHardwareDetails()
                }
            }

            // Compact 2-column Neo-Cartoon Bento dashboard for Charge, Health, Details & Protection
            ScrollView {
                id: batteryScroll

                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: availableWidth
                clip: true
                ScrollBar.vertical: VeyraScrollBar {}

                ColumnLayout {
                    id: batteryScrollContent

                    width: batteryScroll.availableWidth
                    spacing: 8

                    GridLayout {
                        id: batBentoGrid

                        Layout.fillWidth: true
                        columns: width >= 480 ? 2 : 1
                        columnSpacing: 8
                        rowSpacing: 8

                        // Left Bento Card: Current Charge
                        Card {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            Layout.fillHeight: batBentoGrid.columns > 1
                            cardRadius: Tokens.radiusLg
                            contentPadding: 10
                            backgroundColor: Tokens.surfaceAccentWarm
                            borderColor: Tokens.outlineActive

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Constants.sizeSm

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 0

                                        ThemedText {
                                            text: "CURRENT CHARGE"
                                            customSize: Constants.sizeXs + 1
                                            color: Tokens.textMuted
                                            font.bold: true
                                            font.letterSpacing: 0.7
                                        }

                                        ThemedText {
                                            text: Math.round(SystemInfoService.batteryLevel) + "%"
                                            customSize: Constants.size3Xl + 2
                                            font.bold: true
                                            color: Tokens.textPrimary
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 38
                                        Layout.preferredHeight: 38
                                        radius: Tokens.radiusMd
                                        color: Tokens.surfaceAccentStrong
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineActive

                                        SvgIcon {
                                            anchors.centerIn: parent
                                            icon: batteryPage.batteryIcon
                                            crisp: true
                                            iconSize: 20
                                            iconColor: Tokens.accent
                                            flat: true
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 8
                                    radius: 4
                                    color: Tokens.surface2
                                    border.width: 1
                                    border.color: Tokens.outlineSubtle
                                    clip: true
                                    visible: !Tokens.pixelMode

                                    Rectangle {
                                        width: parent.width * Math.max(0, Math.min(100, SystemInfoService.batteryLevel)) / 100
                                        height: parent.height
                                        radius: height / 2
                                        color: Tokens.accent

                                        Behavior on width {
                                            NumberAnimation {
                                                duration: Constants.animNormal
                                                easing.type: Easing.OutCubic
                                            }
                                        }
                                    }
                                }

                                Item {
                                    id: pixelBatteryBarHost

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 14
                                    visible: Tokens.pixelMode

                                    LazyLoader {
                                        id: pixelBatteryBarLoader

                                        active: Tokens.pixelMode

                                        component: Component {
                                            PixelSegmentedBar {
                                                parent: pixelBatteryBarHost
                                                anchors.fill: parent
                                                from: 0
                                                to: 100
                                                value: SystemInfoService.batteryLevel
                                                accentColor: Tokens.accent
                                                segments: 12
                                            }
                                        }
                                    }
                                }

                                Item {
                                    visible: batBentoGrid.columns > 1
                                    Layout.fillHeight: true
                                    implicitHeight: 0
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Constants.sizeXs

                                    Rectangle {
                                        Layout.preferredWidth: 7
                                        Layout.preferredHeight: 7
                                        radius: 4
                                        color: batteryPage.charging ? Tokens.accent : (batteryPage.discharging ? Tokens.accentComplementary : Tokens.textMuted)
                                        Layout.alignment: Qt.AlignVCenter
                                    }

                                    ThemedText {
                                        text: batteryPage.charging ? "Charging" : (batteryPage.discharging ? "On battery" : batteryPage.stateText)
                                        customSize: Constants.sizeXs + 2
                                        font.bold: true
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    ThemedText {
                                        text: batteryPage.chargeDetail
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textMuted
                                        elide: Text.ElideRight
                                        horizontalAlignment: Text.AlignRight
                                    }
                                }
                            }
                        }

                        // Right Bento Card: Battery Health
                        Card {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            Layout.fillHeight: batBentoGrid.columns > 1
                            cardRadius: Tokens.radiusLg
                            contentPadding: 10
                            backgroundColor: Tokens.surface1
                            borderColor: Tokens.outlineSubtle

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 5

                                    SvgIcon {
                                        icon: "pixel-power-health"
                                        crisp: true
                                        iconSize: 13
                                        flat: true
                                        iconColor: Tokens.accent
                                    }

                                    ThemedText {
                                        text: "BATTERY HEALTH"
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textMuted
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        implicitWidth: healthStatusLabel.implicitWidth + Constants.sizeSm * 2
                                        implicitHeight: 20
                                        radius: height / 2
                                        color: batteryPage.healthAvailable ? Tokens.surfaceAccentWarm : Tokens.surface2
                                        border.width: 1
                                        border.color: batteryPage.healthAvailable ? Tokens.outlineActive : Tokens.outlineSubtle

                                        ThemedText {
                                            id: healthStatusLabel
                                            anchors.centerIn: parent
                                            text: batteryPage.healthLabel
                                            customSize: Constants.sizeXs
                                            color: batteryPage.healthAvailable ? Tokens.accent : Tokens.textMuted
                                            font.bold: true
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Constants.sizeSm

                                    ThemedText {
                                        text: batteryPage.healthAvailable ? batteryPage.healthPercent.toFixed(1) + "%" : "N/A"
                                        customSize: Constants.size2Xl
                                        font.bold: true
                                        color: Tokens.textPrimary
                                    }

                                    Item { Layout.fillWidth: true }

                                    ColumnLayout {
                                        spacing: 0
                                        Layout.alignment: Qt.AlignVCenter | Qt.AlignRight

                                        ThemedText {
                                            text: batteryPage.healthAvailable ? batteryPage.wearPercent.toFixed(1) + "% wear" : "Unavailable"
                                            customSize: Constants.sizeXs + 2
                                            font.bold: true
                                            color: Tokens.textPrimary
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignRight
                                        }

                                        ThemedText {
                                            text: batteryPage.directHealthAvailable
                                                ? "Firmware"
                                                : (batteryPage.upowerHealth > 0
                                                    ? "UPower"
                                                    : (batteryPage.healthAvailable ? "Estimated" : "Not exposed"))
                                            customSize: Constants.sizeXs
                                            color: Tokens.textMuted
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignRight
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 7
                                    radius: height / 2
                                    color: Tokens.surface2
                                    border.width: 1
                                    border.color: Tokens.outlineSubtle
                                    clip: true

                                    Rectangle {
                                        width: parent.width * (batteryPage.healthAvailable ? batteryPage.healthPercent / 100 : 0)
                                        height: parent.height
                                        radius: height / 2
                                        color: batteryPage.healthPercent >= 80 ? Tokens.accent : Tokens.accentComplementary

                                        Behavior on width {
                                            NumberAnimation { duration: Constants.animNormal; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    rowSpacing: 6
                                    columnSpacing: 6

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 42
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 0

                                            ThemedText {
                                                text: "FULL"
                                                customSize: Constants.sizeXs
                                                color: Tokens.textMuted
                                                font.bold: true
                                            }

                                            ThemedText {
                                                text: batteryPage.fullCapacityWh > 0 ? batteryPage.fullCapacityWh.toFixed(1) + " Wh" : "—"
                                                customSize: Constants.sizeSm + 1
                                                font.bold: true
                                                color: Tokens.textPrimary
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 42
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 0

                                            ThemedText {
                                                text: "DESIGN"
                                                customSize: Constants.sizeXs
                                                color: Tokens.textMuted
                                                font.bold: true
                                            }

                                            ThemedText {
                                                text: batteryPage.designCapacityWh > 0 ? batteryPage.designCapacityWh.toFixed(1) + " Wh" : "—"
                                                customSize: Constants.sizeSm + 1
                                                font.bold: true
                                                color: Tokens.textPrimary
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Full-span Battery Details (4-column mini-tile row when wide, 2x2 narrow)
                        Card {
                            Layout.columnSpan: batBentoGrid.columns
                            Layout.fillWidth: true
                            cardRadius: Tokens.radiusLg
                            contentPadding: 10
                            backgroundColor: Tokens.surface1
                            borderColor: Tokens.outlineSubtle

                            ColumnLayout {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true

                                    ThemedText {
                                        text: "BATTERY DETAILS"
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textMuted
                                        font.bold: true
                                        font.letterSpacing: 0.7
                                        Layout.fillWidth: true
                                    }

                                    ThemedText {
                                        text: batteryPage.remainingEnergyWh > 0 ? batteryPage.remainingEnergyWh.toFixed(1) + " Wh left" : ""
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textMuted
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: width >= 440 ? 4 : 2
                                    rowSpacing: 6
                                    columnSpacing: 6

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 46
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 0
                                            ThemedText { text: "VOLTAGE"; customSize: Constants.sizeXs; color: Tokens.textMuted; font.bold: true }
                                            ThemedText { text: batteryPage.voltageText; customSize: Constants.sizeSm + 1; font.bold: true; color: Tokens.textPrimary; elide: Text.ElideRight; Layout.fillWidth: true }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 46
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 0
                                            ThemedText { text: batteryPage.powerUsageLabel; customSize: Constants.sizeXs; color: Tokens.textMuted; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                                            ThemedText { text: batteryPage.powerUsageText; customSize: Constants.sizeSm + 1; font.bold: true; color: Tokens.textPrimary; elide: Text.ElideRight; Layout.fillWidth: true }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 46
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 0
                                            ThemedText { text: batteryPage.timeRemainingLabel; customSize: Constants.sizeXs; color: Tokens.textMuted; font.bold: true; elide: Text.ElideRight; Layout.fillWidth: true }
                                            ThemedText { text: batteryPage.timeRemainingText; customSize: Constants.sizeSm + 1; font.bold: true; color: Tokens.textPrimary; elide: Text.ElideRight; Layout.fillWidth: true }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        Layout.preferredWidth: 1
                                        Layout.preferredHeight: 46
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ColumnLayout {
                                            anchors.fill: parent
                                            anchors.margins: 6
                                            spacing: 0
                                            ThemedText { text: "MODEL"; customSize: Constants.sizeXs; color: Tokens.textMuted; font.bold: true }
                                            ThemedText {
                                                text: batteryPage.modelName !== "" ? batteryPage.modelName : "—"
                                                customSize: Constants.sizeSm + 1
                                                font.bold: true
                                                color: Tokens.textPrimary
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                        }
                                    }
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    text: batteryHardwareProc.running
                                        ? "Refreshing hardware details…"
                                        : (batteryPage.hardwareSourceText !== ""
                                            ? "Data source · " + batteryPage.hardwareSourceText
                                            : (batteryPage.hardwareDetails.error || "Some details are not exposed by the battery firmware"))
                                    color: Tokens.textMuted
                                    customSize: Constants.sizeXs
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        // Full-span Battery Protection Card
                        Card {
                            Layout.columnSpan: batBentoGrid.columns
                            Layout.fillWidth: true
                            cardRadius: Tokens.radiusLg
                            contentPadding: 10
                            backgroundColor: batteryLimitBtn.isLimitActive ? Tokens.surfaceAccentWarm : Tokens.surface1
                            borderColor: batteryLimitBtn.isLimitActive ? Tokens.outlineActive : Tokens.outlineSubtle

                            RowLayout {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                spacing: Constants.sizeSm

                                Rectangle {
                                    Layout.preferredWidth: 36
                                    Layout.preferredHeight: 36
                                    radius: Tokens.radiusMd
                                    color: Tokens.surfaceAccentWarm
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineActive

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: "pixel-battery-shield"
                                        crisp: true
                                        iconSize: 18
                                        iconColor: Tokens.accent
                                        flat: true
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1

                                    ThemedText {
                                        text: batteryLimitBtn.disabled ? "Charge limit unavailable" : "Battery protection"
                                        customSize: Constants.sizeSm + 1
                                        font.bold: true
                                        color: Tokens.textPrimary
                                        Layout.fillWidth: true
                                    }

                                    ThemedText {
                                        text: batteryLimitBtn.disabled ? "Not supported on this device" : "Stop charging at 80%"
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textMuted
                                        Layout.fillWidth: true
                                    }
                                }

                                VeyraSwitch {
                                    compact: true
                                    checked: batteryLimitBtn.isLimitActive
                                    enabled: !batteryLimitBtn.disabled
                                    onToggled: batteryLimitBtn.clicked()
                                }
                            }
                        }
                    }
                }
            }

            Behavior on x {
                enabled: root.quickSettingsOpen
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }
            }
        }

        ColumnLayout {
            id: bluetoothPage

            spacing: Constants.sizeSm
            width: parent.width
            height: parent.height
            x: root.activePageIndex === 2 ? 0 : parent.width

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

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }

            }

        }

        ColumnLayout {
            id: shaderPage

            spacing: Constants.sizeSm
            width: parent.width
            height: parent.height
            x: root.activePageIndex === 6 ? 0 : parent.width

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
                    text: "Screen Shader"
                    customSize: Constants.sizeLg
                    font.bold: true
                    Layout.fillWidth: true
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: [
                        { id: "none", label: "Off", desc: "Clean native output" },
                        { id: "vibrance", label: "Vibrance", desc: "Boosted anime color pop" },
                        { id: "bloom", label: "Soft Bloom", desc: "Dreamy soft highlight glow" },
                        { id: "film-grain", label: "Film Grain", desc: "Monochrome analog texture" },
                        { id: "crt", label: "CRT", desc: "Retro scanlines & warmth" },
                        { id: "warm", label: "Warm", desc: "Cozy golden tint" }
                    ]

                    delegate: Item {
                        required property var modelData
                        readonly property bool selected: SettingsService.hyprScreenShader === modelData.id

                        Layout.fillWidth: true
                        Layout.preferredHeight: 62

                        Rectangle {
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: selected ? Tokens.surfaceAccentWarm : (shaderCardHover.hovered ? Tokens.surface2 : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: selected ? Tokens.outlineActive : (shaderCardHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 2

                                ThemedText {
                                    text: modelData.label
                                    customSize: Constants.sizeSm + 1
                                    font.bold: true
                                    color: selected ? Tokens.accent : Tokens.textPrimary
                                }

                                ThemedText {
                                    text: modelData.desc
                                    customSize: 10
                                    color: Tokens.textMuted
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            HoverHandler {
                                id: shaderCardHover
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.playUiSound("ui-tick");
                                    SettingsService.hyprScreenShader = modelData.id;
                                    IslandEventService.showEvent("shader", "Screen Shader", modelData.label, "sparkles", -1, 1450);
                                }
                            }
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            Behavior on x {
                enabled: root.quickSettingsOpen

                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }
            }
        }

    }

}
