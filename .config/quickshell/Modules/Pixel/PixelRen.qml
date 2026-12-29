import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Services
import "RenFrames.js" as RenFrames

// Compact live Pixel Ren companion for the Veyra Top Island / Convex Bar.
// Watches $XDG_RUNTIME_DIR/veyra-ren-pet.json event-driven (zero idle polling when present).
// Pauses ONLY on ecoMax or screen lock — never on desktopCovered — so Ren stays
// live while Antigravity or any other window is open.
Item {
    id: root

    property string barAnchor: "island-right"
    property real barBottomY: 42
    property int spriteScale: 1
    property bool handleMouse: true

    readonly property int effectiveScale: Math.max(1, Math.min(3, Math.round(Number(root.spriteScale) || 1)))
    readonly property int viewportH: root.effectiveScale > 1 ? 36 : 32

    // Live agent hook state
    property string hookStatus: "idle"
    property int subagentCount: 0
    property double lastEventMs: Date.now()
    property bool isSleeping: false
    property string overrideState: ""
    property bool stateFileMissing: false

    // Animation state
    property int animFrame: 0
    property int bobStep: 0
    property real orbitAngle: 0.0

    // Pause ONLY on ecoMax (or screen locked / hidden), NOT on desktopCovered
    readonly property bool ecoMax: SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool animPaused: !root.visible || root.ecoMax || AppState.screenLocked

    readonly property string displayState: {
        if (root.overrideState !== "")
            return root.overrideState;
        if (root.hookStatus === "celebrate")
            return "celebrate";
        if (root.hookStatus === "error")
            return "error";
        if (root.isSleeping)
            return "sleep";
        if (root.subagentCount > 0 && (root.hookStatus === "idle" || root.hookStatus === "thinking"))
            return "supervising";
        return root.hookStatus;
    }

    readonly property int stateRow: {
        const r = RenFrames.STATE_ROWS[root.displayState];
        return r !== undefined ? r : 0;
    }

    readonly property int frameIntervalMs: {
        switch (root.displayState) {
        case "sleep":
            return 900;
        case "idle":
        case "error":
            return 700;
        case "terminal":
        case "editing":
            return 260;
        case "celebrate":
        case "wave":
            return 210;
        default:
            return 420;
        }
    }

    readonly property int bobOffsetY: {
        if (root.animPaused || root.displayState === "sleep")
            return 0;
        if (root.displayState === "celebrate") {
            const hops = [0, -2, 0, -1];
            return hops[root.animFrame % 4];
        }
        const wave = [0, -1, -2, -1];
        return wave[root.bobStep % 4];
    }

    readonly property int cropTopY: {
        if (root.displayState === "celebrate")
            return 4;
        if (root.displayState === "sleep")
            return 6;
        if (root.displayState === "error" || root.displayState === "thinking")
            return 4;
        return 6;
    }

    readonly property bool showSubagents: root.subagentCount > 0 && root.displayState !== "sleep"

    implicitWidth: 40 * root.effectiveScale
    implicitHeight: root.viewportH * root.effectiveScale
    width: 40 * root.effectiveScale
    height: root.viewportH * root.effectiveScale

    function sanitizeStatus(raw) {
        const s = String(raw || "idle").trim().toLowerCase();
        const allowed = {
            "idle": true,
            "thinking": true,
            "terminal": true,
            "editing": true,
            "reading": true,
            "browsing": true,
            "supervising": true,
            "celebrate": true,
            "error": true,
            "sleep": true
        };
        return allowed[s] ? s : "idle";
    }

    function scheduleSleepFrom(timestampMs) {
        const elapsed = Math.max(0, Date.now() - timestampMs);
        const remaining = 300000 - elapsed;
        if (remaining <= 0) {
            sleepTimer.stop();
            root.isSleeping = true;
        } else {
            root.isSleeping = false;
            sleepTimer.interval = Math.max(100, Math.round(remaining));
            sleepTimer.restart();
        }
    }

    function applyStateJson(rawText) {
        const trimmed = String(rawText || "").trim();
        if (trimmed === "")
            return;
        let data = null;
        try {
            data = JSON.parse(trimmed);
        } catch (err) {
            return;
        }
        if (!data || typeof data !== "object")
            return;

        const incomingStatus = root.sanitizeStatus(data.status);
        const rawCount = Number(data.subagent_count);
        const nextCount = Number.isFinite(rawCount)
            ? Math.max(0, Math.min(5, Math.round(rawCount)))
            : 0;
        const rawTs = Number(data.timestamp);
        const eventMs = (Number.isFinite(rawTs) && rawTs > 0)
            ? (rawTs > 100000000000 ? rawTs : rawTs * 1000)
            : Date.now();
        const elapsedMs = Math.max(0, Date.now() - eventMs);

        root.stateFileMissing = false;
        root.lastEventMs = eventMs;
        root.subagentCount = nextCount;

        celebrateTimer.stop();
        errorTimer.stop();

        if (incomingStatus === "celebrate") {
            if (elapsedMs < 3000) {
                root.overrideState = "";
                root.isSleeping = false;
                root.hookStatus = "celebrate";
                root.animFrame = 0;
                celebrateTimer.interval = Math.max(100, Math.round(3000 - elapsedMs));
                celebrateTimer.restart();
                root.scheduleSleepFrom(eventMs);
            } else {
                root.hookStatus = "idle";
                root.scheduleSleepFrom(eventMs);
            }
        } else if (incomingStatus === "error") {
            if (elapsedMs < 8000) {
                root.overrideState = "";
                root.isSleeping = false;
                root.hookStatus = "error";
                errorTimer.interval = Math.max(100, Math.round(8000 - elapsedMs));
                errorTimer.restart();
                root.scheduleSleepFrom(eventMs);
            } else {
                root.hookStatus = "idle";
                root.scheduleSleepFrom(eventMs);
            }
        } else if (incomingStatus === "sleep") {
            root.overrideState = "";
            root.hookStatus = "idle";
            root.isSleeping = true;
            sleepTimer.stop();
        } else {
            root.overrideState = "";
            root.hookStatus = incomingStatus;
            root.scheduleSleepFrom(eventMs);
        }
    }

    function triggerClick() {
        SettingsService.playUiSound("ui-tick");
        root.animFrame = 0;
        if (root.isSleeping) {
            root.isSleeping = false;
            root.hookStatus = "idle";
            root.overrideState = "idle_coffee";
            overrideEndTimer.interval = 4500;
            overrideEndTimer.restart();
        } else {
            root.overrideState = "wave";
            overrideEndTimer.interval = 2200;
            overrideEndTimer.restart();
        }
        root.lastEventMs = Date.now();
        sleepTimer.interval = 300000;
        sleepTimer.restart();
    }

    onDisplayStateChanged: root.animFrame = 0

    Component.onCompleted: root.scheduleSleepFrom(root.lastEventMs)

    Loader {
        active: root.handleMouse
        sourceComponent: Component {
            IpcHandler {
                target: "pixelRen"

                function poke() {
                    root.triggerClick();
                }
            }
        }
    }

    // Event-driven watcher on $XDG_RUNTIME_DIR/veyra-ren-pet.json (active even when desktop is covered)
    FileView {
        id: stateFile

        path: XdgPaths.runtimeDir + "/veyra-ren-pet.json"
        watchChanges: true
        printErrors: false
        onLoaded: {
            root.stateFileMissing = false;
            root.applyStateJson(text());
        }
        onLoadFailed: root.stateFileMissing = true
        onFileChanged: reload()
    }

    // Fallback retry ONLY while the state file does not exist yet
    Timer {
        id: missingFileRetryTimer

        interval: 15000
        repeat: true
        running: root.stateFileMissing && !root.animPaused
        onTriggered: stateFile.reload()
    }

    Timer {
        id: frameTimer

        interval: root.frameIntervalMs
        repeat: true
        running: !root.animPaused
        onTriggered: root.animFrame = (root.animFrame + 1) % 4
    }

    Timer {
        id: bobTimer

        interval: 460
        repeat: true
        running: !root.animPaused && root.displayState !== "sleep" && root.displayState !== "celebrate"
        onTriggered: root.bobStep = (root.bobStep + 1) % 4
    }

    Timer {
        id: orbitTimer

        interval: 140
        repeat: true
        running: !root.animPaused && root.showSubagents
        onTriggered: root.orbitAngle = (root.orbitAngle + 0.14) % (Math.PI * 2)
    }

    Timer {
        id: coffeeQuirkTimer

        interval: 40000
        repeat: true
        running: !root.animPaused && root.displayState === "idle" && !root.isSleeping
        onTriggered: {
            root.overrideState = "idle_coffee";
            root.animFrame = 0;
            overrideEndTimer.interval = 4800;
            overrideEndTimer.restart();
        }
    }

    Timer {
        id: overrideEndTimer

        repeat: false
        onTriggered: {
            root.overrideState = "";
            root.animFrame = 0;
        }
    }

    Timer {
        id: celebrateTimer

        interval: 3000
        repeat: false
        onTriggered: {
            root.hookStatus = "idle";
            root.animFrame = 0;
        }
    }

    Timer {
        id: errorTimer

        interval: 8000
        repeat: false
        onTriggered: {
            if (root.hookStatus === "error") {
                root.hookStatus = "idle";
                root.animFrame = 0;
            }
        }
    }

    Timer {
        id: sleepTimer

        interval: 300000
        repeat: false
        onTriggered: {
            if (root.hookStatus === "idle" && root.overrideState === "") {
                root.isSleeping = true;
                root.animFrame = 0;
            }
        }
    }

    Item {
        id: spriteViewport

        width: 40 * root.effectiveScale
        height: root.viewportH * root.effectiveScale
        anchors.centerIn: parent
        clip: true
        scale: (root.handleMouse && renMouse.pressed) ? 0.92 : ((root.handleMouse && renMouse.containsMouse) ? 1.04 : 1.0)

        Behavior on scale {
            enabled: !root.ecoMax
            NumberAnimation {
                duration: 80
                easing.type: Easing.OutCubic
            }
        }

        Image {
            id: spriteSheet

            source: "file://" + Quickshell.shellDir + "/assets/pixel/ren_sheet.png"
            width: RenFrames.FRAME_W * 4 * root.effectiveScale
            height: RenFrames.FRAME_H * 12 * root.effectiveScale
            x: -(root.animFrame % 4) * RenFrames.FRAME_W * root.effectiveScale
            y: (-root.stateRow * RenFrames.FRAME_H - root.cropTopY + root.bobOffsetY) * root.effectiveScale
            smooth: false
            mipmap: false
            cache: true
            asynchronous: false
        }
    }

    // Subtle orbiting mini star badge when subagents are active
    Item {
        id: starBadge

        visible: root.showSubagents
        width: 12 * root.effectiveScale
        height: 12 * root.effectiveScale
        x: Math.round(root.width / 2 + Math.cos(root.orbitAngle) * (14 * root.effectiveScale) - width / 2)
        y: Math.round(root.height / 2 + Math.sin(root.orbitAngle) * (9 * root.effectiveScale) - height / 2)
        z: Math.sin(root.orbitAngle) < 0 ? -1 : 4
        clip: true

        Image {
            source: "file://" + Quickshell.shellDir + "/assets/pixel/star_subagent.png"
            width: 24 * root.effectiveScale
            height: 12 * root.effectiveScale
            x: -(root.animFrame % 2) * (12 * root.effectiveScale)
            y: 0
            smooth: false
            mipmap: false
            cache: true
        }
    }

    // Tiny numeric badge when supervising 2+ subagents
    Rectangle {
        visible: root.showSubagents && root.subagentCount > 1
        x: root.width - (11 * root.effectiveScale)
        y: root.effectiveScale
        width: 11 * root.effectiveScale
        height: 11 * root.effectiveScale
        radius: Math.min(4, 2 * root.effectiveScale)
        z: 6
        color: "#141521"
        border.width: root.effectiveScale > 1 ? 2 : 1
        border.color: "#38BDF8"

        Text {
            anchors.centerIn: parent
            text: String(root.subagentCount)
            font.family: Tokens.displayFontFamily
            font.pixelSize: Math.max(7, 7 * root.effectiveScale)
            font.bold: true
            color: "#C4F6FF"
        }
    }

    MouseArea {
        id: renMouse

        anchors.fill: parent
        enabled: root.handleMouse
        visible: root.handleMouse
        hoverEnabled: root.handleMouse
        cursorShape: Qt.PointingHandCursor
        onClicked: root.triggerClick()
    }
}
