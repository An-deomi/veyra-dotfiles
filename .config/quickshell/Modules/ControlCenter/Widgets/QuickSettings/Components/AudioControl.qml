import QtQuick
import Quickshell.Services.Pipewire
import qs.Core
import qs.Core.Components
import qs.Core.Services

QuickSettingsTile {
    id: root

    property var sink: Pipewire.defaultAudioSink
    readonly property bool hasSink: !!(sink && sink.audio)
    readonly property int volumePercent: hasSink ? Math.round(sink.audio.volume * 100) : 0
    readonly property bool muted: hasSink ? sink.audio.muted : true
    readonly property string deviceLabel: {
        if (!hasSink)
            return "No output";
        const raw = sink.nickname || sink.description || sink.name || "Speakers";
        const trimmed = String(raw).trim();
        return trimmed.length > 0 ? trimmed : "Speakers";
    }

    isActive: root.hasSink && !root.muted
    hasMenu: true
    crispIcon: true
    icon: (!root.hasSink || root.muted || root.volumePercent === 0) ? "pixel-volume-off" : "pixel-volume"
    label: "Audio"
    subtitle: !root.hasSink
        ? "No output"
        : (root.muted ? "Muted" : (root.volumePercent + "% · " + root.deviceLabel))
    tooltipText: !root.hasSink
        ? "No audio output device"
        : (root.deviceLabel + " (" + (root.muted ? "Muted" : root.volumePercent + "%") + ") — click to mute, › for Audio Center")
    tileDisabled: !root.hasSink

    onClicked: {
        if (root.hasSink)
            root.sink.audio.muted = !root.sink.audio.muted;
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink]
    }
}
