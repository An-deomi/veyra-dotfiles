import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Core
import qs.Core.Services

Item {
    id: root

    property string barAnchor: "island-right"
    property real barBottomY: 42
    property int spriteScale: 1
    property bool handleMouse: true

    readonly property int effectiveScale: Math.max(1, Math.min(3, Math.round(Number(root.spriteScale) || 1)))
    property real cpuPercent: 0
    property real ramPercent: 0
    property double _prevCpuTotal: -1
    property double _prevCpuIdle: -1
    property bool _blinking: false
    property int _animStep: 0
    property bool bubbleVisible: false
    property string bubbleText: ""

    readonly property bool mediaPlaying: {
        if (MprisService.isPlaying)
            return true;
        const players = Mpris.players && Mpris.players.values ? Mpris.players.values : [];
        for (let i = 0; i < players.length; i++) {
            const p = players[i];
            if (p && (p.playbackState === 1 || p.playbackState === MprisPlaybackState.Playing || String(p.playbackState).toLowerCase().includes("playing")))
                return true;
        }
        return false;
    }

    readonly property bool isRaining: {
        const w = AppState.weatherSnapshot;
        if (!w || w.code === undefined)
            return false;
        const code = Number(w.code);
        return (code >= 51 && code <= 67) || (code >= 80 && code <= 99);
    }

    readonly property bool isLateNight: {
        const h = SystemInfoService.currentTime.getHours();
        return h >= 2 && h < 5;
    }

    readonly property bool hasRecentArenaBadge: AppState.lastArenaExitMs > 0
        && (Date.now() - AppState.lastArenaExitMs) < 60000

    readonly property bool ecoMax: SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool isSleepy: SystemInfoService.effectivePowerProfile === "power-saver"
        || SystemInfoService.ecoVisualsActive
        || (SystemInfoService.hasBattery && SystemInfoService.batteryLevel <= 25 && SystemInfoService.batteryStatus !== "Charging")
        || root.isLateNight

    readonly property bool isStressed: root.cpuPercent > 85 || root.ramPercent > 85

    readonly property string moodState: {
        if (isStressed)
            return "stress";
        if (mediaPlaying)
            return "music";
        if (isSleepy)
            return "sleepy";
        return "idle";
    }

    readonly property int currentFrame: {
        switch (moodState) {
        case "stress":
            return 6 + (_animStep % 2);
        case "music":
            return 4 + (_animStep % 2);
        case "sleepy":
            return 2 + (_animStep % 2);
        default:
            return _blinking ? 1 : 0;
        }
    }

    function formatArenaLabel(totalSeconds) {
        const s = Math.max(1, Math.round(totalSeconds));
        if (s >= 3600)
            return Math.floor(s / 3600) + "h " + Math.floor((s % 3600) / 60) + "m";
        if (s >= 60)
            return Math.floor(s / 60) + "m " + (s % 60) + "s";
        return s + "s";
    }

    function poke() {
        SettingsService.playUiSound("shiero-chirp");
        const recentSec = (AppState.lastArenaExitMs > 0 && (Date.now() - AppState.lastArenaExitMs) < 3600000)
            ? AppState.lastArenaDurationSec
            : 0;
        const trackTitle = (MprisService.activePlayer && MprisService.isPlaying)
            ? String(MprisService.activePlayer.trackTitle || "")
            : "";
        root.bubbleText = QuoteService.nextContextualLine({
            "cpu": root.cpuPercent,
            "ram": root.ramPercent,
            "trackTitle": trackTitle,
            "isRaining": root.isRaining,
            "isLateNight": root.isLateNight,
            "recentArenaSec": recentSec,
            "recentArenaLabel": recentSec > 0 ? root.formatArenaLabel(recentSec) : "",
            "recentArenaGame": AppState.lastArenaGame,
            "pomoRunning": AppState.pomoRunning
        });
        root.bubbleVisible = true;
        bubbleHideTimer.restart();
    }

    function _parseProcStat(raw) {
        const line = String(raw || "").split("\n")[0] || "";
        const parts = line.trim().split(/\s+/);
        if (parts.length < 5 || parts[0] !== "cpu")
            return;
        let total = 0;
        for (let i = 1; i < Math.min(parts.length, 9); i++)
            total += Number(parts[i]) || 0;
        const idle = (Number(parts[4]) || 0) + (Number(parts[5]) || 0);
        if (root._prevCpuTotal >= 0 && total > root._prevCpuTotal) {
            const dt = total - root._prevCpuTotal;
            const di = Math.max(0, idle - root._prevCpuIdle);
            root.cpuPercent = Math.max(0, Math.min(100, Math.round(100 * (dt - di) / dt)));
        }
        root._prevCpuTotal = total;
        root._prevCpuIdle = idle;
    }

    function _parseProcMeminfo(raw) {
        let memTotal = 0;
        let memAvail = 0;
        const lines = String(raw || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.startsWith("MemTotal:"))
                memTotal = parseInt(line.replace(/[^0-9]/g, ""), 10) || 0;
            else if (line.startsWith("MemAvailable:"))
                memAvail = parseInt(line.replace(/[^0-9]/g, ""), 10) || 0;
            if (memTotal > 0 && memAvail > 0)
                break;
        }
        if (memTotal > 0)
            root.ramPercent = Math.max(0, Math.min(100, Math.round(100 * (memTotal - memAvail) / memTotal)));
    }

    implicitWidth: 24 * root.effectiveScale
    implicitHeight: 24 * root.effectiveScale
    width: 24 * root.effectiveScale
    height: 24 * root.effectiveScale

    Loader {
        active: root.handleMouse
        sourceComponent: Component {
            IpcHandler {
                target: "pixelShiero"

                function poke() {
                    root.poke();
                }
            }
        }
    }

    FileView {
        id: procStatView

        path: "/proc/stat"
        printErrors: false
        onLoaded: root._parseProcStat(text())
    }

    FileView {
        id: procMemView

        path: "/proc/meminfo"
        printErrors: false
        onLoaded: root._parseProcMeminfo(text())
    }

    Timer {
        id: telemetryTimer

        interval: (root.isSleepy || root.ecoMax) ? 12000 : 5000
        repeat: true
        running: root.visible && !AppState.screenLocked && !DisplayProfileService.gameModeActive
        triggeredOnStart: true
        onTriggered: {
            procStatView.reload();
            procMemView.reload();
        }
    }

    Timer {
        id: moodAnimTimer

        interval: root.moodState === "stress" ? 280 : (root.moodState === "music" ? 360 : 2500)
        repeat: true
        running: root.visible && root.moodState !== "idle" && !AppState.screenLocked && !DisplayProfileService.gameModeActive && !root.ecoMax
        onTriggered: root._animStep = (root._animStep + 1) % 2
    }

    Timer {
        id: blinkIntervalTimer

        interval: 3200
        repeat: true
        running: root.visible && root.moodState === "idle" && !AppState.screenLocked && !DisplayProfileService.gameModeActive && !root.ecoMax
        onTriggered: {
            root._blinking = true;
            blinkResetTimer.restart();
        }
    }

    Timer {
        id: blinkResetTimer

        interval: 180
        repeat: false
        onTriggered: root._blinking = false
    }

    Timer {
        id: bubbleHideTimer

        interval: 4800
        repeat: false
        onTriggered: root.bubbleVisible = false
    }

    Item {
        id: spriteViewport

        width: 24 * root.effectiveScale
        height: 24 * root.effectiveScale
        anchors.centerIn: parent
        clip: true
        scale: (root.handleMouse && shieroMouse.pressed) ? 0.92 : ((root.handleMouse && shieroMouse.containsMouse) ? 1.04 : 1.0)

        Behavior on scale {
            NumberAnimation {
                duration: 80
                easing.type: Easing.OutCubic
            }
        }

        Image {
            id: spriteSheet

            source: "file://" + Quickshell.shellDir + "/assets/pixel/shiero.png"
            width: 192 * root.effectiveScale
            height: 24 * root.effectiveScale
            x: -root.currentFrame * 24 * root.effectiveScale
            y: 0
            smooth: false
            mipmap: false
            cache: true
            asynchronous: false
        }
    }

    // Tiny crisp pixel umbrella overlay when local weather reports rain
    Item {
        visible: root.isRaining
        width: 14 * root.effectiveScale
        height: 10 * root.effectiveScale
        x: 11 * root.effectiveScale
        y: -4 * root.effectiveScale
        z: 2

        Rectangle { x: 4 * root.effectiveScale; y: 0; width: 6 * root.effectiveScale; height: 2 * root.effectiveScale; color: Theme.accent }
        Rectangle { x: 2 * root.effectiveScale; y: 2 * root.effectiveScale; width: 10 * root.effectiveScale; height: 2 * root.effectiveScale; color: Theme.accent }
        Rectangle { x: 0; y: 4 * root.effectiveScale; width: 14 * root.effectiveScale; height: 2 * root.effectiveScale; color: Theme.accent }
        Rectangle { x: 6 * root.effectiveScale; y: 6 * root.effectiveScale; width: 2 * root.effectiveScale; height: 4 * root.effectiveScale; color: Tokens.textPrimary }
    }

    // Brief pixel victory star badge for 60s after exiting the Boss Arena
    Item {
        visible: root.hasRecentArenaBadge
        width: 7 * root.effectiveScale
        height: 7 * root.effectiveScale
        x: 18 * root.effectiveScale
        y: -2 * root.effectiveScale
        z: 3

        Rectangle { x: 3 * root.effectiveScale; y: 0; width: root.effectiveScale; height: 7 * root.effectiveScale; color: Theme.accent }
        Rectangle { x: 0; y: 3 * root.effectiveScale; width: 7 * root.effectiveScale; height: root.effectiveScale; color: Theme.accent }
        Rectangle { x: 2 * root.effectiveScale; y: 2 * root.effectiveScale; width: 3 * root.effectiveScale; height: 3 * root.effectiveScale; color: Theme.accentComplementary }
    }

    MouseArea {
        id: shieroMouse

        anchors.fill: parent
        enabled: root.handleMouse
        visible: root.handleMouse
        hoverEnabled: root.handleMouse
        cursorShape: Qt.PointingHandCursor
        onClicked: root.poke()
    }

    LazyLoader {
        id: bubbleLoader

        active: root.bubbleVisible

        component: Component {
            PixelShieroBubbleWindow {
                text: root.bubbleText
                bubbleOpen: root.bubbleVisible
                barBottomY: root.barBottomY
                anchorCenterX: {
                    const pt = root.mapToItem(null, root.width / 2, 0);
                    return pt ? Math.round(pt.x) : 960;
                }
                onDismissed: {
                    bubbleHideTimer.stop();
                    root.bubbleVisible = false;
                }
            }
        }
    }
}
