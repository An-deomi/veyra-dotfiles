import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    property bool isLimitActive: SystemInfoService.batteryLimitActive
    property bool isVisible: true
    property bool disabled: SystemInfoService.batteryLimitDisabled
    readonly property string batteryStateText: {
        if (!SystemInfoService.hasBattery)
            return "No battery";

        let status = SystemInfoService.batteryStatus;
        if (!status || status === "Unknown")
            return SystemInfoService.batteryPercentage;

        return SystemInfoService.batteryPercentage + " • " + status;
    }

    isActive: root.isLimitActive
    icon: root.isLimitActive
        ? "pixel-battery-shield"
        : (SystemInfoService.batteryStatus === "Charging" ? "pixel-battery-charging" : "pixel-battery")
    crispIcon: true
    label: "Battery"
    pillLabel: root.isLimitActive ? "80% On" : "Battery"
    tileDisabled: root.disabled
    tooltipText: (root.disabled
        ? "Battery Limit unavailable"
        : (root.isLimitActive ? "Battery Limit 80% active" : "Battery Limit off"))
        + " · " + root.batteryStateText + " (› for details)"
    subtitle: root.batteryStateText
    hasMenu: true
    onClicked: {
        if (!SystemInfoService.batteryLimitDisabled && !SystemInfoService.batteryLimitBusy) {
            AppState.closeWidget("controlCenter");
            SystemInfoService.toggleBatteryLimit();
        }
    }

    Rectangle {
        id: chargeRing

        visible: root.tileStyle === "tile" && SystemInfoService.batteryStatus === "Charging"
        x: Constants.sizeXs - (width - Constants.size3Xl) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: Constants.size3Xl + 6
        height: width
        radius: width / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.accent
        opacity: 0

        ParallelAnimation {
            running: chargeRing.visible
            loops: Animation.Infinite

            NumberAnimation {
                target: chargeRing
                property: "scale"
                from: 1
                to: 1.35
                duration: 1500
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                target: chargeRing
                property: "opacity"
                from: 0.7
                to: 0
                duration: 1500
                easing.type: Easing.OutCubic
            }

        }

    }

    Timer {
        id: updateTimer

        interval: 5000
        running: root.isVisible
        repeat: true
        triggeredOnStart: true
        onTriggered: SystemInfoService.refreshBatteryLimitStatus()
    }

}
