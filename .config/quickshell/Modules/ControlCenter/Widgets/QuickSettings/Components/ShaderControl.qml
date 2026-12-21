import QtQuick
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    readonly property var shaderLabels: ({
        "none": "Off",
        "vibrance": "Vibrance",
        "bloom": "Bloom",
        "film-grain": "Grain",
        "crt": "CRT",
        "warm": "Warm"
    })
    readonly property string currentLabel: shaderLabels[SettingsService.hyprScreenShader] || "Off"

    isActive: SettingsService.hyprScreenShader !== "none"
    crispIcon: true
    icon: "pixel-sparkles"
    label: "Shader"
    pillLabel: isActive ? currentLabel : "Shader"
    subtitle: currentLabel
    hasMenu: true
    tooltipText: "Screen Shader: " + currentLabel + " (click to cycle, arrow for picker)"
    onClicked: SettingsService.cycleScreenShader()
}
