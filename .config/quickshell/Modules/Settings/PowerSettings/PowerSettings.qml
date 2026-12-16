import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Power & Battery"
    pageDescription: "Choose a performance profile and check your battery status."
    pageIcon: "pixel-power-eco"

    SettingsBentoGrid {
        id: powerGrid

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Performance Profile"
            icon: "pixel-power-perf"
            summary: SystemInfoService.hasPerformanceProfile
                ? SystemInfoService.effectivePowerProfile + (SettingsService.adaptivePowerEnabled ? " · Adaptive" : "")
                : "Unavailable"
            badge: SystemInfoService.hasPerformanceProfile
                ? SystemInfoService.effectivePowerProfile
                : "Unavailable"

            SettingToggle {
                label: "Adaptive Power"
                description: "Use Power Saver on battery and Balanced on AC. Game Mode temporarily overrides this."
                checked: SettingsService.adaptivePowerEnabled
                enabled: SystemInfoService.hasPerformanceProfile && SystemInfoService.hasBattery
                onToggled: (checked) => SettingsService.adaptivePowerEnabled = checked
            }

            SettingSegmented {
                label: "Power Mode"
                description: "Balances responsiveness, energy use and system cooling"
                enabled: SystemInfoService.hasPerformanceProfile
                model: [
                    { "text": "Saver", "value": "power-saver" },
                    { "text": "Balanced", "value": "balanced" },
                    { "text": "Performance", "value": "performance" }
                ]
                currentValue: SystemInfoService.effectivePowerProfile
                onActivated: (value) => {
                    SettingsService.adaptivePowerEnabled = false;
                    SystemInfoService.applyProfile(value);
                }
            }

            ThemedText {
                Layout.fillWidth: true
                visible: !SystemInfoService.hasPerformanceProfile
                text: "powerprofilesctl is not installed or is unavailable. Install and enable power-profiles-daemon to manage performance profiles here."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Battery"
            icon: "pixel-battery-full"
            summary: SystemInfoService.hasBattery
                ? SystemInfoService.batteryPercentage + (SystemInfoService.batteryStatus ? " · " + SystemInfoService.batteryStatus : "")
                : "AC Desktop"
            badge: SystemInfoService.hasBattery
                ? SystemInfoService.batteryPercentage : "Desktop"

            InfoRow {
                label: "Charge"
                value: SystemInfoService.hasBattery ? SystemInfoService.batteryPercentage : "No battery detected"
            }

            InfoRow {
                label: "Status"
                value: SystemInfoService.hasBattery
                    ? (SystemInfoService.batteryStatus || "Checking…")
                    : "Connected to external power"
            }

            InfoRow {
                label: "Power estimate"
                value: SystemInfoService.batteryEstimation
            }
        }

        AppGroup {
            Layout.columnSpan: powerGrid.columns
            Layout.fillWidth: true
            collapsible: true
            title: "Automatic Power Saving"
            icon: "pixel-power-eco"
            summary: (SystemInfoService.ecoVisualsActive ? "Eco Active" : (SettingsService.autoBatteryEyeCandy ? "On Battery (" + SettingsService.autoBatteryEcoLevel + ")" : "Manual"))

            SettingToggle {
                label: "Eco Visuals on Battery"
                description: "Automatically reduce heavy compositor effects when unplugged and restore full eye-candy on AC."
                enabled: SystemInfoService.hasBattery
                onToggled: (value) => SettingsService.autoBatteryEyeCandy = value
                Binding on checked { value: SettingsService.autoBatteryEyeCandy }
            }

            SettingSegmented {
                label: "Eco Visuals Level"
                description: "Choose how aggressively GPU effects are trimmed when Eco Visuals is active."
                visible: SettingsService.autoBatteryEyeCandy || SystemInfoService.ecoVisualsActive
                model: [
                    { "text": "Light", "value": "light" },
                    { "text": "Blur Off", "value": "balanced" },
                    { "text": "Max Eco", "value": "max" }
                ]
                currentValue: SettingsService.autoBatteryEcoLevel
                defaultValue: "balanced"
                onActivated: (value) => SettingsService.autoBatteryEcoLevel = value
            }

            SettingToggle {
                label: "Eco Visuals Active Now"
                description: "Toggle lightweight Intel/laptop visuals right now without changing your saved Hyprland config."
                onToggled: (value) => SystemInfoService.setEcoVisuals(value, false)
                Binding on checked { value: SystemInfoService.ecoVisualsActive }
            }

            SettingToggle {
                label: "Auto-Dim Display on Battery"
                description: "Slightly lower screen brightness when unplugging and restore your previous brightness when plugged back in."
                enabled: SystemInfoService.hasBattery
                onToggled: (value) => SettingsService.autoBatteryDim = value
                Binding on checked { value: SettingsService.autoBatteryDim }
            }

            ThemedText {
                Layout.fillWidth: true
                text: "Display blanking, locking and suspend timers are configured in Lock Screen settings so that idle behavior stays in one place."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }
    }
}
