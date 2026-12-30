import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs.Core
import qs.Core.Services

Item {
    id: root

    property string catVariant: SettingsService.companionType === "kuro" ? "kuro" : "shiero"
    property string barAnchor: "island-right"
    property real barBottomY: 42
    property int spriteScale: 1
    property bool handleMouse: true

    readonly property int effectiveScale: Math.max(1, Math.min(3, Math.round(Number(root.spriteScale) || 1)))
    readonly property int totalFrames: 16
    property real cpuPercent: 0
    property real ramPercent: 0
    property double _prevCpuTotal: -1
    property double _prevCpuIdle: -1
    property bool _blinking: false
    property int _animStep: 0
    property string interactionMode: "" // "", "purr", "play", "treat", "stretch", "groom"
    property bool manualNap: false
    property int petStreak: 0
    property double _lastPetMs: 0
    property double _lastTreatWheelMs: 0
    property real hopOffsetY: 0
    property bool particleBurstActive: false
    property string particleStyle: "heart" // "heart" | "sparkle"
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
        if (root.interactionMode !== "")
            return root.interactionMode;
        if (root.manualNap)
            return "sleepy";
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
        case "purr":
            return 8 + (_animStep % 2);
        case "stretch":
            return (_animStep % 2 === 0) ? 10 : 11;
        case "play":
            return 12 + (_animStep % 2);
        case "groom":
            return (_animStep % 2 === 0) ? 14 : 1;
        case "treat":
            return (_animStep % 2 === 0) ? 15 : 8;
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

    function showBubble(text, durationMs) {
        root.bubbleText = String(text || "");
        root.bubbleVisible = root.bubbleText !== "";
        if (root.bubbleVisible) {
            bubbleHideTimer.interval = durationMs || 4600;
            bubbleHideTimer.restart();
        }
    }

    function triggerHop() {
        hopAnim.restart();
    }

    function triggerParticles(style) {
        root.particleStyle = style || "heart";
        root.particleBurstActive = false;
        root.particleBurstActive = true;
        particleAnim.restart();
    }

    function startInteraction(mode, durationMs) {
        root._animStep = 0;
        root.interactionMode = mode;
        interactionResetTimer.interval = durationMs;
        interactionResetTimer.restart();
    }

    function poke() {
        SettingsService.playUiSound("shiero-chirp");
        root.triggerHop();
        if (root.manualNap) {
            root.manualNap = false;
            root.startInteraction("stretch", 2600);
            root.showBubble(QuoteService.nextCatInteractionLine(root.catVariant, "wake", 0), 3800);
            return;
        }
        const recentSec = (AppState.lastArenaExitMs > 0 && (Date.now() - AppState.lastArenaExitMs) < 3600000)
            ? AppState.lastArenaDurationSec
            : 0;
        const trackTitle = (MprisService.activePlayer && MprisService.isPlaying)
            ? String(MprisService.activePlayer.trackTitle || "")
            : "";
        root.showBubble(QuoteService.nextContextualLine({
            "catVariant": root.catVariant,
            "cpu": root.cpuPercent,
            "ram": root.ramPercent,
            "trackTitle": trackTitle,
            "isRaining": root.isRaining,
            "isLateNight": root.isLateNight,
            "recentArenaSec": recentSec,
            "recentArenaLabel": recentSec > 0 ? root.formatArenaLabel(recentSec) : "",
            "recentArenaGame": AppState.lastArenaGame,
            "pomoRunning": AppState.pomoRunning
        }), 4800);
    }

    function pet() {
        const now = Date.now();
        if (now - root._lastPetMs < 12000)
            root.petStreak += 1;
        else
            root.petStreak = 1;
        root._lastPetMs = now;
        root.manualNap = false;
        SettingsService.playUiSound("fav-heart");
        root.triggerHop();
        root.triggerParticles("heart");
        root.startInteraction("purr", 3600);
        root.showBubble(QuoteService.nextCatInteractionLine(root.catVariant, "pet", root.petStreak), 4200);
    }

    function playYarn() {
        root.manualNap = false;
        SettingsService.playUiSound("shiero-chirp");
        root.triggerHop();
        root.triggerParticles("sparkle");
        root.startInteraction("play", 4200);
        root.showBubble(QuoteService.nextCatInteractionLine(root.catVariant, "play", 0), 4200);
    }

    function giveTreat() {
        root.manualNap = false;
        SettingsService.playUiSound("fav-heart");
        root.triggerHop();
        root.triggerParticles("sparkle");
        root.startInteraction("treat", 3600);
        root.showBubble(QuoteService.nextCatInteractionLine(root.catVariant, "treat", 0), 4200);
    }

    function toggleNap() {
        SettingsService.playUiSound("ui-tick");
        if (root.manualNap) {
            root.manualNap = false;
            root.startInteraction("stretch", 2600);
            root.showBubble(QuoteService.nextCatInteractionLine(root.catVariant, "wake", 0), 3800);
        } else {
            root.interactionMode = "";
            interactionResetTimer.stop();
            root.manualNap = true;
            root.showBubble(QuoteService.nextCatInteractionLine(root.catVariant, "nap", 0), 3800);
        }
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

                function pet() {
                    root.pet();
                }

                function play() {
                    root.playYarn();
                }

                function treat() {
                    root.giveTreat();
                }

                function toggleNap() {
                    root.toggleNap();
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

        interval: {
            switch (root.moodState) {
            case "stress":
            case "play":
                return 260;
            case "purr":
            case "treat":
                return 340;
            case "music":
                return 360;
            case "stretch":
                return 1250;
            case "groom":
                return 600;
            default:
                return 2400;
            }
        }
        repeat: true
        running: root.visible && root.moodState !== "idle" && !AppState.screenLocked && !DisplayProfileService.gameModeActive && !root.ecoMax
        onTriggered: root._animStep = (root._animStep + 1) % 2
    }

    Timer {
        id: interactionResetTimer

        interval: 3600
        repeat: false
        onTriggered: root.interactionMode = ""
    }

    // Autonomous cozy idle micro-animations (groom, stretch+yawn, quick yarn bat)
    Timer {
        id: idleLifeTimer

        interval: 21000
        repeat: true
        running: root.visible && root.moodState === "idle" && !AppState.screenLocked && !DisplayProfileService.gameModeActive && !root.ecoMax
        onTriggered: {
            const r = Math.random();
            if (r < 0.40)
                root.startInteraction("groom", 2400);
            else if (r < 0.78)
                root.startInteraction("stretch", 2600);
            else
                root.startInteraction("play", 2000);
            interval = 18000 + Math.round(Math.random() * 14000);
        }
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
        id: singleClickTimer

        interval: 210
        repeat: false
        onTriggered: root.poke()
    }

    Timer {
        id: bubbleHideTimer

        interval: 4800
        repeat: false
        onTriggered: root.bubbleVisible = false
    }

    SequentialAnimation {
        id: hopAnim

        NumberAnimation {
            target: root
            property: "hopOffsetY"
            to: -4 * root.effectiveScale
            duration: 95
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "hopOffsetY"
            to: 0
            duration: 150
            easing.type: Easing.OutBounce
        }
    }

    Item {
        id: spriteViewport

        width: 24 * root.effectiveScale
        height: 24 * root.effectiveScale
        anchors.centerIn: parent
        anchors.verticalCenterOffset: Math.round(root.hopOffsetY)
        clip: true
        scale: (root.handleMouse && shieroMouse.pressed) ? 0.90 : ((root.handleMouse && shieroMouse.containsMouse) ? 1.06 : 1.0)

        Behavior on scale {
            NumberAnimation {
                duration: 90
                easing.type: Easing.OutCubic
            }
        }

        Image {
            id: spriteSheet

            source: "file://" + Quickshell.shellDir + "/assets/pixel/" + (root.catVariant === "kuro" ? "kuro.png" : "shiero.png")
            width: 24 * root.totalFrames * root.effectiveScale
            height: 24 * root.effectiveScale
            x: -root.currentFrame * 24 * root.effectiveScale
            y: 0
            smooth: false
            mipmap: false
            cache: true
            asynchronous: false
        }
    }

    // Floating pixel particle burst on pet / play / treat
    Item {
        id: particleLayer

        property real progress: 0

        visible: root.particleBurstActive
        anchors.fill: parent
        z: 4

        NumberAnimation {
            id: particleAnim

            target: particleLayer
            property: "progress"
            from: 0
            to: 1
            duration: 750
            easing.type: Easing.OutQuad
            onFinished: root.particleBurstActive = false
        }

        Repeater {
            model: [
                { dx: -6, dy: -10, delay: 0.0 },
                { dx: 0,  dy: -14, delay: 0.1 },
                { dx: 7,  dy: -9,  delay: 0.15 }
            ]

            delegate: Rectangle {
                required property var modelData
                readonly property real p: Math.max(0, Math.min(1, (particleLayer.progress - modelData.delay) / Math.max(0.2, 1 - modelData.delay)))
                readonly property int px: Math.max(2, 2 * root.effectiveScale)

                x: Math.round(parent.width / 2 + modelData.dx * root.effectiveScale * p - width / 2)
                y: Math.round(parent.height * 0.25 + modelData.dy * root.effectiveScale * p)
                width: px
                height: px
                radius: 0
                opacity: p > 0 ? (1 - p) : 0
                color: root.particleStyle === "heart"
                    ? (root.catVariant === "kuro" ? "#ff6ca8" : "#f55c86")
                    : "#ffe870"
            }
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
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                singleClickTimer.stop();
                root.toggleNap();
            } else if (mouse.button === Qt.MiddleButton) {
                singleClickTimer.stop();
                root.playYarn();
            } else {
                singleClickTimer.restart();
            }
        }
        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                singleClickTimer.stop();
                root.pet();
            }
        }
        onWheel: (wheel) => {
            const now = Date.now();
            if (now - root._lastTreatWheelMs > 900) {
                root._lastTreatWheelMs = now;
                root.giveTreat();
            }
            wheel.accepted = true;
        }
    }

    LazyLoader {
        id: bubbleLoader

        active: root.bubbleVisible

        component: Component {
            PixelShieroBubbleWindow {
                text: root.bubbleText
                speakerName: root.catVariant === "kuro" ? "KURO" : "SHIERO"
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
