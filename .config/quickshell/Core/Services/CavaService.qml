import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core.Services
pragma Singleton

Item {
    id: root

    property var cavaData: []
    property bool hasAudioSignal: false
    property int pluginConsumerCount: 0
    readonly property bool hasPluginConsumer: pluginConsumerCount > 0
    readonly property bool ecoVisualsMax: SystemInfoService.ecoVisualsActive
        && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool isCavaActive: (MprisService.isPlaying
            || (root.hasPluginConsumer && SettingsService.desktopCavaAnyAudio))
        && SystemInfoService.effectivePowerProfile !== "power-saver"
        && !root.ecoVisualsMax
        && !DisplayProfileService.gameModeActive
        && (SettingsService.barMediaVisualizerEnabled
            || root.hasPluginConsumer
            || AppState.isWidgetOpen("music"))

    Timer {
        id: silenceTimer

        interval: 1200
        repeat: false
        onTriggered: root.hasAudioSignal = false
    }

    Timer {
        id: watchdog

        interval: 1000
        repeat: true
        running: root.isCavaActive
        onTriggered: {
            if (root.isCavaActive && !cavaProc.running)
                cavaProc.running = true;

        }
    }

    Component.onCompleted: cavaProc.running = root.isCavaActive

    Connections {
        target: root
        function onIsCavaActiveChanged() {
            cavaProc.running = root.isCavaActive;
        }
    }

    Process {
        id: cavaProc

        command: ["cava", "-p", Quickshell.shellDir + "/Modules/Music/cava.conf"]
        running: false
        onRunningChanged: {
            if (!running) {
                root.cavaData = [];
                root.hasAudioSignal = false;
                silenceTimer.stop();
            }
        }

        stdout: SplitParser {
            onRead: (data) => {
                let trimmed = data.trim();
                if (!trimmed)
                    return ;

                let parts = trimmed.split(";");
                let vals = [];
                let maxVal = 0;
                for (let i = 0; i < 48 && i < parts.length; i++) {
                    let val = parseInt(parts[i]);
                    let cleanVal = isNaN(val) ? 0 : val;
                    if (cleanVal > maxVal)
                        maxVal = cleanVal;
                    vals.push(cleanVal);
                }
                if (maxVal > 1) {
                    root.hasAudioSignal = true;
                    silenceTimer.restart();
                }
                if (vals.length > 0)
                    root.cavaData = vals;

            }
        }

    }

}
