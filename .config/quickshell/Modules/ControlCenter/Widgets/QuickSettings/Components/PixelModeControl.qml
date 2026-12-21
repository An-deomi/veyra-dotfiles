import QtQuick
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    isActive: SettingsService.pixelModeEnabled
    crispIcon: true
    icon: "pixel-window"
    label: "Pixel UI"
    pillLabel: "Pixel"
    subtitle: isActive ? "0px Crisp" : "Rounded"
    tooltipText: "Toggle Veyra Pixel UI Mode"
    onClicked: SettingsService.pixelModeEnabled = !SettingsService.pixelModeEnabled
}
