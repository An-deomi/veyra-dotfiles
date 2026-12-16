import QtQuick
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    readonly property bool isPowerSaver: SystemInfoService.effectivePowerProfile === "power-saver"
        || (!SystemInfoService.hasPerformanceProfile && SystemInfoService.ecoVisualsActive)

    isActive: isPowerSaver
    hasMenu: false
    icon: root.isPowerSaver
        ? "pixel-power-eco"
        : (SystemInfoService.effectivePowerProfile === "performance" ? "pixel-power-perf" : "pixel-power-balanced")
    crispIcon: true
    label: "Power Saver"
    subtitle: isActive
        ? "Eco Zzz"
        : (SystemInfoService.effectivePowerProfile === "performance" ? "Performance" : "Balanced")
    onClicked: {
        if (SystemInfoService.hasPerformanceProfile || XdgPaths.safeTestMode)
            SystemInfoService.applyProfile(root.isActive ? "balanced" : "power-saver");
        else
            SystemInfoService.setEcoVisuals(!SystemInfoService.ecoVisualsActive, false);
    }
}
