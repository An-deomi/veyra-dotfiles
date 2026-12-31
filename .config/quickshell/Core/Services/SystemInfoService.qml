import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.Core
pragma Singleton

Item {
    id: systemInfoService

    property string powerProfile: "balanced"
    property string systemProfile: ""
    readonly property string effectivePowerProfile: systemProfile !== "" ? systemProfile : powerProfile
    property bool hasPerformanceProfile: false
    property date currentTime: systemClock.date
    property string osId: "arch"
    readonly property string osName: {
        switch (osId) {
        case "endeavouros":
            return "EndeavourOS";
        case "manjaro":
        case "manjaro-arm":
            return "Manjaro";
        case "garuda":
            return "Garuda Linux";
        case "arcolinux":
            return "ArcoLinux";
        case "cachyos":
            return "CachyOS";
        case "artix":
            return "Artix Linux";
        default:
            return "Arch Linux";
        }
    }
    property bool hasBattery: true
    property int batteryLevel: 100
    property bool lastOnBatteryState: UPower.onBattery
    property bool batteryRulesInitialized: false
    property bool ecoVisualsActive: false
    readonly property string batteryPercentage: batteryLevel + "%"
    property string batteryStatus: ""
    property string batteryEstimation: {
        if (!hasBattery)
            return "Continuous power supply active";

        if (batteryStatus === "Charging")
            return "Charging";
        else if (batteryStatus === "Discharging")
            return "Discharging";
        else if (batteryStatus === "Full")
            return "Fully Charged";
        else if (batteryStatus === "Not charging")
            return "Not charging";
        else
            return "Stationary";
    }
    property bool batteryLimitActive: false
    property bool batteryLimitDisabled: false
    readonly property bool batteryLimitBusy: batteryLimitToggleProc.running
    property var batteryHardwareDetails: ({})
    readonly property bool batteryHardwareBusy: batteryHardwareProc.running
    property bool _batteryLimitPendingAnnounce: false
    property bool _batteryLimitPrevActive: false

    function refreshBatteryHardwareDetails() {
        if (batteryHardwareProc.running)
            batteryHardwareProc.running = false;
        batteryHardwareProc.running = true;
    }

    function refreshBatteryLimitStatus() {
        if (!batteryLimitToggleProc.running && !batteryLimitStatusProc.running)
            batteryLimitStatusProc.running = true;
    }

    function toggleBatteryLimit() {
        if (batteryLimitDisabled || batteryLimitToggleProc.running)
            return;
        if (XdgPaths.safeTestMode) {
            batteryLimitActive = !batteryLimitActive;
            return;
        }
        _batteryLimitPrevActive = batteryLimitActive;
        _batteryLimitPendingAnnounce = true;
        batteryLimitToggleProc.running = true;
    }

    function applyProfile(profile) {
        const targetProfile = String(profile || "");
        if (!["power-saver", "balanced", "performance"].includes(targetProfile)) {
            console.warn("Veyra: ignoring unsupported power profile:", targetProfile);
            return;
        }

        if (XdgPaths.safeTestMode) {
            systemInfoService.powerProfile = targetProfile;
            systemInfoService.systemProfile = targetProfile;
            console.info("Veyra safe test: skipped system power-profile changes.");
            return;
        }

        const prevProfile = systemInfoService.effectivePowerProfile;
        systemInfoService.powerProfile = targetProfile;
        setPowerProfileProc.command = ["powerprofilesctl", "set", targetProfile];
        setPowerProfileProc.running = false;
        setPowerProfileProc.running = true;

        // Battery mode trims expensive decoration effects (blur/shadows) but
        // keeps compositor animations enabled. Animations are a visual
        // preference, not a power switch, and forcing them off here used to
        // persist `animations:enabled = false` into userprefs.lua.
        if (targetProfile === "power-saver") {
            if (SettingsService.settingsLoaded)
                HyprlandService.setPowerSaverMode(true);
            DisplayProfileService.caffeineActive = false;
        } else {
            if (SettingsService.settingsLoaded)
                HyprlandService.setPowerSaverMode(false);
        }

        if (SettingsService.settingsLoaded) {
            SettingsService.saveSettings();
            if (prevProfile !== "" && targetProfile !== prevProfile) {
                const modeLabel = targetProfile === "power-saver"
                    ? "Eco"
                    : (targetProfile === "performance" ? "Performance" : "Balanced");
                const modeIcon = targetProfile === "power-saver"
                    ? "pixel-power-eco"
                    : (targetProfile === "performance" ? "pixel-power-perf" : "pixel-power-balanced");
                IslandEventService.showEvent("power", "Power profile", modeLabel, modeIcon, -1, 1600);
            }
        }
    }

    // Adaptive policy: save power on battery and return to balanced on AC.
    // Game Mode temporarily owns the profile and applies its own restoration.
    function syncAdaptiveProfile() {
        if (XdgPaths.safeTestMode
                || !SettingsService.settingsLoaded
                || !SettingsService.adaptivePowerEnabled
                || !systemInfoService.hasPerformanceProfile
                || !systemInfoService.hasBattery
                || DisplayProfileService.gameModeActive)
            return;

        const targetProfile = UPower.onBattery ? "power-saver" : "balanced";
        if (systemInfoService.effectivePowerProfile === targetProfile)
            return;
        if (setPowerProfileProc.running && systemInfoService.powerProfile === targetProfile)
            return;

        systemInfoService.applyProfile(targetProfile);
    }

    SystemClock {
        id: systemClock

        precision: (SettingsService.clockSeconds || (AppState.screenLocked && SettingsService.lockScreenShowSeconds))
            ? SystemClock.Seconds
            : SystemClock.Minutes
    }

    Process {
        id: setPowerProfileProc

        onExited: (exitCode) => {
            if (exitCode === 0) {
                // Reflect the acknowledged change immediately; PowerProfiles
                // signals remain authoritative for changes made outside Veyra.
                systemInfoService.systemProfile = systemInfoService.powerProfile;
                systemInfoService.syncPowerProfileFromUPower();
            } else {
                console.warn("Veyra: power profile change failed with exit code", exitCode);
            }
        }
    }

    function profileEnumToString(p) {
        if (p === PowerProfile.PowerSaver)
            return "power-saver";
        if (p === PowerProfile.Performance)
            return "performance";
        return "balanced";
    }

    function syncPowerProfileFromUPower() {
        systemInfoService.hasPerformanceProfile = Boolean(PowerProfiles.hasPerformanceProfile);
        const next = systemInfoService.profileEnumToString(PowerProfiles.profile);
        if (next !== "" && next !== systemInfoService.systemProfile) {
            systemInfoService.systemProfile = next;
            Qt.callLater(systemInfoService.syncAdaptiveProfile);
        }
    }

    Connections {
        target: PowerProfiles

        function onProfileChanged() {
            systemInfoService.syncPowerProfileFromUPower();
        }

        function onHasPerformanceProfileChanged() {
            systemInfoService.hasPerformanceProfile = Boolean(PowerProfiles.hasPerformanceProfile);
        }
    }

    Process {
        id: osReleaseProc

        command: ["sh", "-c", "grep '^ID=' /etc/os-release | cut -d '=' -f 2 | tr -d '\"'"]
        running: true
        onExited: (exitCode) => {
            if (exitCode === 0) {
                let id = osOutput.text.trim();
                if (id !== "")
                    systemInfoService.osId = id;

            }
        }

        stdout: StdioCollector {
            id: osOutput
        }

    }


    // Event-driven battery updates via UPower.
    // No recurring shell process or battery polling timer.
    function syncBatteryFromUPower() {
        const dev = UPower.displayDevice;

        if (!dev || !dev.ready)
            return;

        if (dev.type !== UPowerDeviceType.Battery) {
            systemInfoService.hasBattery = false;
            systemInfoService.batteryStatus = "No battery";
            systemInfoService.batteryLevel = 0;
            return;
        }

        const percentage = dev.percentage;
        const level = percentage <= 1
            ? percentage * 100
            : percentage;

        systemInfoService.hasBattery = true;
        systemInfoService.batteryLevel =
            Math.max(0, Math.min(100, Math.round(level)));

        switch (dev.state) {
        case UPowerDeviceState.Charging:
            systemInfoService.batteryStatus = "Charging";
            break;
        case UPowerDeviceState.Discharging:
        case UPowerDeviceState.Empty:
            systemInfoService.batteryStatus = "Discharging";
            break;
        case UPowerDeviceState.FullyCharged:
            systemInfoService.batteryStatus = "Full";
            break;
        case UPowerDeviceState.PendingCharge:
        case UPowerDeviceState.PendingDischarge:
            systemInfoService.batteryStatus = "Not charging";
            break;
        default:
            systemInfoService.batteryStatus = "Unknown";
        }

        Qt.callLater(systemInfoService.syncAdaptiveProfile);
        if (!systemInfoService.batteryRulesInitialized) {
            systemInfoService.lastOnBatteryState = UPower.onBattery;
            systemInfoService.batteryRulesInitialized = true;
            if (SettingsService.settingsLoaded && UPower.onBattery && SettingsService.autoBatteryEyeCandy)
                systemInfoService.setEcoVisuals(true, false);
        }
    }

    function ecoVisualsLuaSnippet() {
        const level = SettingsService.autoBatteryEcoLevel || "balanced";
        const stopSpin = "hl.animation({ leaf = 'borderangle', enabled = false, speed = 60, bezier = 'linear', style = 'loop' })";
        if (level === "light")
            return "hl.config({ decoration = { blur = { passes = 1, variant = 0 }, screen_shader = '' } }); " + stopSpin;
        if (level === "max")
            return "hl.config({ decoration = { blur = { enabled = false, variant = 0 }, shadow = { enabled = false }, dim_inactive = false, screen_shader = '' } }); " + stopSpin;
        return "hl.config({ decoration = { blur = { enabled = false, variant = 0 }, screen_shader = '' } }); " + stopSpin;
    }

    function setEcoVisuals(enabled, reloadFirst) {
        if (XdgPaths.safeTestMode || DisplayProfileService.gameModeActive)
            return;

        const nextEnabled = Boolean(enabled);
        systemInfoService.ecoVisualsActive = nextEnabled;
        if (nextEnabled) {
            const snippet = ecoVisualsLuaSnippet();
            if (reloadFirst) {
                ecoVisualsProc.command = ["sh", "-c", 'hyprctl reload >/dev/null && exec hyprctl eval "$1"', "eco-eval", snippet];
            } else {
                ecoVisualsProc.command = ["hyprctl", "eval", snippet];
            }
        } else {
            ecoVisualsProc.command = ["hyprctl", "reload"];
        }
        ecoVisualsProc.running = false;
        ecoVisualsProc.running = true;
    }

    function applyBatteryEcoRules(onBattery, announce) {
        if (XdgPaths.safeTestMode || !SettingsService.settingsLoaded || !systemInfoService.hasBattery || DisplayProfileService.gameModeActive)
            return;

        if (SettingsService.autoBatteryEyeCandy)
            systemInfoService.setEcoVisuals(onBattery, false);

        if (SettingsService.autoBatteryDim) {
            if (onBattery) {
                ecoDimProc.command = [
                    "sh", "-c",
                    'brightnessctl -s && cur=$(brightnessctl -m | awk -F, \'{gsub(/%/,"",$4); print $4}\'); if [ -n "$cur" ] && [ "$cur" -gt 45 ]; then brightnessctl set 20%-; fi'
                ];
            } else {
                ecoDimProc.command = ["brightnessctl", "-r"];
            }
            ecoDimProc.running = false;
            ecoDimProc.running = true;
        }

        if (announce) {
            SettingsService.playUiSound(onBattery ? "power-unplug" : "power-plug");
            IslandEventService.showEvent(
                "power",
                onBattery ? "On Battery" : "Plugged In",
                onBattery ? "Eco visuals active" : "Full visuals restored",
                onBattery ? "pixel-battery-medium" : "pixel-battery-charging",
                systemInfoService.batteryLevel,
                2000
            );
        }
    }

    Process {
        id: ecoVisualsProc
        running: false
    }

    Process {
        id: ecoDimProc
        running: false
    }

    Process {
        id: batteryLimitStatusProc

        command: [Quickshell.shellDir + "/Scripts/system/toggle_battery_limit.sh", "status"]
        onRunningChanged: {
            if (!running && systemInfoService._batteryLimitPendingAnnounce)
                systemInfoService._batteryLimitPendingAnnounce = false;
        }

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;

                const val = data.trim();
                let nextActive = systemInfoService.batteryLimitActive;
                if (val === "1") {
                    nextActive = true;
                    systemInfoService.batteryLimitDisabled = false;
                } else if (val === "0") {
                    nextActive = false;
                    systemInfoService.batteryLimitDisabled = false;
                } else if (val === "unsupported") {
                    nextActive = false;
                    systemInfoService.batteryLimitDisabled = true;
                } else {
                    return;
                }

                systemInfoService.batteryLimitActive = nextActive;
                if (systemInfoService._batteryLimitPendingAnnounce) {
                    systemInfoService._batteryLimitPendingAnnounce = false;
                    if (nextActive !== systemInfoService._batteryLimitPrevActive) {
                        IslandEventService.showEvent(
                            "power",
                            "Battery protection",
                            nextActive ? "Limit 80% enabled" : "Full 100% charging",
                            "pixel-battery-shield",
                            systemInfoService.batteryLevel,
                            2000
                        );
                    }
                }
            }
        }
    }

    Process {
        id: batteryLimitToggleProc

        command: [Quickshell.shellDir + "/Scripts/system/toggle_battery_limit.sh", "toggle"]
        onRunningChanged: {
            if (!running)
                systemInfoService.refreshBatteryLimitStatus();
        }
    }

    Process {
        id: batteryHardwareProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/battery_details.py"]
        onExited: (exitCode) => {
            if (exitCode !== 0) {
                const errorText = batteryHardwareError.text.trim();
                systemInfoService.batteryHardwareDetails = ({ available: false, error: errorText || ("Battery reader exited with code " + exitCode) });
                console.warn("Veyra: battery hardware reader failed:", systemInfoService.batteryHardwareDetails.error);
                return;
            }
            try {
                const raw = batteryHardwareOutput.text.trim();
                systemInfoService.batteryHardwareDetails = raw ? JSON.parse(raw) : ({ available: false, error: "Battery reader returned no data" });
            } catch (error) {
                systemInfoService.batteryHardwareDetails = ({ available: false, error: String(error) });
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

    Connections {
        target: UPower.displayDevice

        function onReadyChanged() {
            systemInfoService.syncBatteryFromUPower();
        }

        function onStateChanged() {
            systemInfoService.syncBatteryFromUPower();
        }

        function onPercentageChanged() {
            systemInfoService.syncBatteryFromUPower();
        }
    }

    Connections {
        target: UPower

        function onOnBatteryChanged() {
            systemInfoService.syncBatteryFromUPower();
            if (systemInfoService.batteryRulesInitialized && UPower.onBattery !== systemInfoService.lastOnBatteryState) {
                systemInfoService.lastOnBatteryState = UPower.onBattery;
                systemInfoService.applyBatteryEcoRules(UPower.onBattery, true);
            }
        }
    }

    Connections {
        target: SettingsService

        function onSettingsLoadedChanged() {
            if (SettingsService.settingsLoaded && systemInfoService.hasBattery && UPower.onBattery
                    && SettingsService.autoBatteryEyeCandy && !systemInfoService.ecoVisualsActive) {
                systemInfoService.setEcoVisuals(true, false);
            }
        }

        function onAutoBatteryEcoLevelChanged() {
            if (systemInfoService.ecoVisualsActive)
                systemInfoService.setEcoVisuals(true, true);
        }
    }

    Component.onCompleted: {
        Qt.callLater(syncPowerProfileFromUPower);
        Qt.callLater(syncBatteryFromUPower);
        Qt.callLater(refreshBatteryLimitStatus);
    }

}
