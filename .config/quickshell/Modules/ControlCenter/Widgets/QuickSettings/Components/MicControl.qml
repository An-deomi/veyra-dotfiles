import QtQuick
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    readonly property bool hasMic: AudioService.hasPhysicalMic
    readonly property bool micActive: hasMic && !AudioService.micMuted

    isActive: root.micActive
    crispIcon: true
    icon: root.micActive ? "pixel-mic" : "pixel-mic-off"
    label: "Mic"
    pillLabel: !root.hasMic ? "No Mic" : (AudioService.micMuted ? "Mic Off" : "Mic")
    subtitle: !root.hasMic ? "No input" : (AudioService.micMuted ? "Muted" : (AudioService.micVolume + "%"))
    tileDisabled: !root.hasMic
    hasMenu: true
    tooltipText: !root.hasMic
        ? "No microphone detected"
        : ("Microphone " + (AudioService.micMuted ? "muted" : AudioService.micVolume + "%") + " — click to mute, › for Input")

    onClicked: {
        if (root.hasMic)
            AudioService.setMicMuted(!AudioService.micMuted);
    }
}
