import QtQuick
import QtQuick.Layouts

// Native Veyra v2 Desktop Widget: Procedural Pixel Desk Lamp & Pomodoro Timer.
// Pure QtQuick + QtQuick.Layouts + Canvas; zero qs.Core imports, zero
// Qt5Compat.GraphicalEffects, and zero extra background daemons.
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var colors: pluginApi ? pluginApi.colors : null
    readonly property var theme: pluginApi ? pluginApi.theme : null
    readonly property var eco: pluginApi ? pluginApi.eco : null
    readonly property bool editMode: Boolean(pluginApi && pluginApi.editMode)
    readonly property bool ecoMax: Boolean(eco && eco.isMax)
    readonly property bool desktopCovered: Boolean(eco && eco.desktopCovered)
    readonly property var widgetData: (pluginApi && pluginApi.widgetData && typeof pluginApi.widgetData === "object")
        ? pluginApi.widgetData
        : ({})

    // Live Matugen / Veyra palette with safe pre-injection defaults
    readonly property color colSurface0: tokens ? tokens.surface0 : (colors ? colors.opaqueBg : "#111018")
    readonly property color colSurface1: tokens ? tokens.surface1 : (colors ? colors.bgSecondary : "#1b1826")
    readonly property color colSurface2: tokens ? tokens.surface2 : (colors ? colors.bgTertiary : "#252136")
    readonly property color colSurfaceAccent: tokens ? tokens.surfaceAccentWarm : (colors ? colors.bgAccent : "#31244a")
    readonly property color colText: tokens ? tokens.textPrimary : (colors ? colors.fg : "#e8e3f5")
    readonly property color colMuted: tokens ? tokens.textMuted : (colors ? colors.muted : "#9c95b0")
    readonly property color colAccent: tokens ? tokens.accent : (colors ? colors.accent : "#a77ef5")
    readonly property color colAccentAlt: tokens ? tokens.accentComplementary : (colors ? colors.accentComplementary : "#f57eb6")
    readonly property color colOutline: tokens ? tokens.outlineStrong : (colors ? colors.border : "#5c5375")
    readonly property color colOutlineContrast: tokens ? tokens.outlineContrast : "#0b0910"
    readonly property color colShadow: tokens ? tokens.hardShadowColor : "#b8000000"
    readonly property string fontDisplay: tokens ? tokens.displayFontFamily : "monospace"
    readonly property string fontBody: tokens ? tokens.fontFamily : "sans-serif"

    readonly property var presets: [
        { "key": "focus", "label": "25M", "seconds": 1500, "title": "FOCUS" },
        { "key": "break", "label": "5M", "seconds": 300, "title": "BREAK" },
        { "key": "long", "label": "15M", "seconds": 900, "title": "LONG" }
    ]

    property string activePreset: "focus"
    property int remainingSeconds: 1500
    property double endEpochMs: 0
    property bool isRunning: false
    property bool isCompleted: false
    property int completedSessions: 0
    property int animFrame: 0
    property bool _persisting: false
    property double _handledExpiredEpoch: 0

    readonly property int totalSeconds: root.presetDuration(root.activePreset)
    readonly property bool isLit: root.isRunning
    readonly property bool isBreakMode: root.activePreset !== "focus"
    readonly property bool isFocusing: root.isRunning && root.activePreset === "focus"
    readonly property color activeHighlightColor: root.isBreakMode ? root.colAccentAlt : root.colAccent
    readonly property real progress: root.totalSeconds > 0
        ? Math.max(0, Math.min(1, 1 - (root.remainingSeconds / root.totalSeconds)))
        : 0

    implicitWidth: 244
    implicitHeight: 268

    function presetDuration(key) {
        if (key === "break")
            return 300;
        if (key === "long")
            return 900;
        return 1500;
    }

    function formatClock(sec) {
        const s = Math.max(0, Math.floor(Number(sec) || 0));
        const m = Math.floor(s / 60);
        const rem = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (rem < 10 ? "0" : "") + rem;
    }

    function playSound(kind) {
        if (root.pluginApi && typeof root.pluginApi.playUiSound === "function")
            root.pluginApi.playUiSound(kind);
    }

    function persistData(patch) {
        if (root.pluginApi && typeof root.pluginApi.updateWidgetData === "function")
            root.pluginApi.updateWidgetData(patch);
    }

    function persistState() {
        root._persisting = true;
        try {
            root.persistData({
                "mode": root.activePreset,
                "preset": root.activePreset,
                "endEpochMs": root.isRunning ? root.endEpochMs : 0,
                "pausedRemainingSec": root.isRunning ? -1 : root.remainingSeconds,
                "sessionsCompleted": root.completedSessions
            });
        } finally {
            root._persisting = false;
        }
    }

    function completeSession(playChime) {
        root.endEpochMs = 0;
        root.remainingSeconds = 0;
        root.isRunning = false;
        root.isCompleted = true;
        if (root.activePreset === "focus")
            root.completedSessions += 1;
        root.persistState();
        if (playChime)
            root.playSound("timer-done");
        lampCanvas.requestPaint();
    }

    function statusText() {
        if (root.isCompleted)
            return "SESSION DONE";
        if (root.isRunning) {
            const label = root.activePreset === "break"
                ? "BREAK"
                : (root.activePreset === "long" ? "LONG" : "FOCUS");
            return root.ecoMax ? (label + " · ECO") : (label + " · LIT");
        }
        if (root.remainingSeconds < root.totalSeconds)
            return "LAMP · PAUSED";
        return "LAMP · IDLE";
    }

    function selectPreset(key) {
        if (key !== "focus" && key !== "break" && key !== "long")
            return;
        root.playSound("ui-tick");
        root.isRunning = false;
        root.isCompleted = false;
        root.endEpochMs = 0;
        root.activePreset = key;
        root.remainingSeconds = root.presetDuration(key);
        root.persistState();
        lampCanvas.requestPaint();
    }

    function toggleStartPause() {
        root.playSound("ui-tick");
        if (!root.isRunning) {
            if (root.isCompleted || root.remainingSeconds <= 0)
                root.remainingSeconds = root.totalSeconds;
            root.isCompleted = false;
            root.endEpochMs = Date.now() + root.remainingSeconds * 1000;
            root.isRunning = true;
            root.persistState();
        } else {
            const rem = root.endEpochMs > 0
                ? Math.max(0, Math.ceil((root.endEpochMs - Date.now()) / 1000))
                : root.remainingSeconds;
            if (rem <= 0) {
                root.completeSession(true);
                return;
            }
            root.remainingSeconds = rem;
            root.endEpochMs = 0;
            root.isRunning = false;
            root.persistState();
        }
        lampCanvas.requestPaint();
    }

    function resetTimer() {
        root.playSound("ui-tick");
        root.isRunning = false;
        root.isCompleted = false;
        root.endEpochMs = 0;
        root.remainingSeconds = root.totalSeconds;
        root.persistState();
        lampCanvas.requestPaint();
    }

    function syncFromWidgetData() {
        if (root._persisting)
            return;
        const wd = (root.pluginApi && root.pluginApi.widgetData && typeof root.pluginApi.widgetData === "object")
            ? root.pluginApi.widgetData
            : root.widgetData;
        if (!wd || typeof wd !== "object")
            return;

        const rawMode = (typeof wd.mode === "string" && wd.mode !== "")
            ? wd.mode
            : (typeof wd.preset === "string" ? wd.preset : "");
        if (rawMode !== "") {
            const k = rawMode.toLowerCase();
            if (k === "focus" || k === "break" || k === "long")
                root.activePreset = k;
        }

        if (wd.sessionsCompleted !== undefined) {
            const sc = Number(wd.sessionsCompleted);
            if (Number.isFinite(sc))
                root.completedSessions = Math.max(0, Math.floor(sc));
        }

        const rawEnd = Number(wd.endEpochMs);
        const rawPaused = Number(wd.pausedRemainingSec);

        if (Number.isFinite(rawEnd) && rawEnd > 0) {
            const rem = Math.max(0, Math.ceil((rawEnd - Date.now()) / 1000));
            if (rem > 0) {
                root.endEpochMs = rawEnd;
                root.remainingSeconds = rem;
                root.isRunning = true;
                root.isCompleted = false;
            } else {
                root.endEpochMs = 0;
                root.remainingSeconds = 0;
                root.isRunning = false;
                root.isCompleted = true;
                if (root._handledExpiredEpoch !== rawEnd) {
                    root._handledExpiredEpoch = rawEnd;
                    if (root.activePreset === "focus")
                        root.completedSessions += 1;
                    Qt.callLater(root.persistState);
                }
            }
        } else if (Number.isFinite(rawPaused) && rawPaused >= 0) {
            const clamped = Math.min(root.presetDuration(root.activePreset), Math.round(rawPaused));
            root.endEpochMs = 0;
            root.remainingSeconds = clamped;
            root.isRunning = false;
            root.isCompleted = (clamped === 0);
        } else {
            root.endEpochMs = 0;
            root.remainingSeconds = root.presetDuration(root.activePreset);
            root.isRunning = false;
            root.isCompleted = false;
        }
        lampCanvas.requestPaint();
    }

    onPluginApiChanged: root.syncFromWidgetData()
    onEcoMaxChanged: lampCanvas.requestPaint()

    Connections {
        target: root.pluginApi
        function onWidgetDataChanged() {
            root.syncFromWidgetData();
        }
    }

    Component.onCompleted: {
        root.syncFromWidgetData();
        lampCanvas.requestPaint();
    }

    // Epoch-based Pomodoro countdown timer (accurate across suspend/restart/workspace switches)
    Timer {
        id: countdownTimer

        interval: 500
        repeat: true
        running: root.isRunning
        onTriggered: {
            const rem = root.endEpochMs > 0
                ? Math.max(0, Math.ceil((root.endEpochMs - Date.now()) / 1000))
                : 0;
            if (rem > 0)
                root.remainingSeconds = rem;
            else
                root.completeSession(true);
        }
    }

    // Subtle warm lamp dust-mote / flicker timer, strictly paused when Eco Max is active or timer is paused.
    Timer {
        id: lampTimer

        interval: 220
        repeat: true
        running: root.visible && root.isRunning && !root.ecoMax && !root.desktopCovered
        onTriggered: {
            root.animFrame = (root.animFrame + 1) % 8;
            lampCanvas.requestPaint();
        }
    }

    HoverHandler {
        id: cardHover
    }

    // Hard-offset Neo-Cartoon shadow strictly inside declared 244x268 bounds
    Rectangle {
        x: 4
        y: 4
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colShadow
    }

    // Main Pomodoro Desk Lamp chassis
    Rectangle {
        id: chassis

        x: 0
        y: 0
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colSurface1
        border.width: 2
        border.color: root.isLit
            ? root.activeHighlightColor
            : (root.isCompleted ? root.colAccentAlt : root.colOutline)

        // Pixel corner rivets
        Rectangle { x: 5; y: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 5; y: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { x: 5; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 5; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 7

            // Top status bar
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 16
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 0
                    color: root.isLit
                        ? (root.isBreakMode ? root.colAccentAlt : "#ffd27a")
                        : (root.isCompleted ? root.colAccentAlt : root.colMuted)
                    border.width: 1
                    border.color: root.colOutlineContrast
                }

                Text {
                    text: root.statusText()
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: root.isLit || root.isCompleted ? root.colText : root.colMuted
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: sessLbl.implicitWidth + 8
                    implicitHeight: 15
                    radius: 0
                    color: root.isLit ? root.colSurfaceAccent : root.colSurface0
                    border.width: 1
                    border.color: root.isLit ? root.activeHighlightColor : root.colOutline

                    Text {
                        id: sessLbl

                        anchors.centerIn: parent
                        text: root.completedSessions > 0
                            ? ("×" + root.completedSessions + " " + root.activePreset.toUpperCase())
                            : root.activePreset.toUpperCase()
                        font.family: root.fontDisplay
                        font.pixelSize: 7
                        font.bold: true
                        color: root.isLit ? root.activeHighlightColor : root.colMuted
                    }
                }
            }

            // Procedural pixel-art desk lamp bay (108x56 scaled 2x -> 216x112 + 2px border)
            Rectangle {
                id: lampBay

                Layout.fillWidth: true
                Layout.preferredHeight: 116
                radius: 0
                color: root.colSurface0
                border.width: 2
                border.color: root.colOutlineContrast
                clip: true

                Canvas {
                    id: lampCanvas

                    x: 2
                    y: 2
                    width: 108
                    height: 56
                    transformOrigin: Item.TopLeft
                    scale: 2
                    smooth: false
                    antialiasing: false
                    renderTarget: Canvas.Image
                    renderStrategy: Canvas.Immediate

                    Connections {
                        target: root
                        function onColAccentChanged() { lampCanvas.requestPaint(); }
                        function onColAccentAltChanged() { lampCanvas.requestPaint(); }
                        function onColSurface0Changed() { lampCanvas.requestPaint(); }
                        function onColSurface1Changed() { lampCanvas.requestPaint(); }
                        function onIsRunningChanged() { lampCanvas.requestPaint(); }
                        function onActivePresetChanged() { lampCanvas.requestPaint(); }
                        function onIsCompletedChanged() { lampCanvas.requestPaint(); }
                    }

                    onAvailableChanged: {
                        if (available)
                            requestPaint();
                    }

                    onPaint: {
                        try {
                            const ctx = getContext("2d");
                            if (!ctx)
                                return;
                            const lit = root.isRunning;
                            const breakTint = root.isBreakMode;
                            const isDone = root.isCompleted;
                            const f = root.ecoMax ? 0 : root.animFrame;
                            const flick = lit && (f === 3 || f === 6);

                            // Background cozy studio wall
                            ctx.fillStyle = lit ? (breakTint ? "#211928" : "#221a24") : "#141622";
                            ctx.fillRect(0, 0, 108, 42);

                            // Subtle wallpaper horizontal pixel stripes
                            ctx.fillStyle = lit ? (breakTint ? "#281e30" : "#281f2a") : "#181b2a";
                            for (let wy = 4; wy < 42; wy += 6)
                                ctx.fillRect(0, wy, 108, 1);

                            // Night studio window on right
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(73, 7, 26, 26);
                            ctx.fillStyle = lit ? "#1d2742" : "#1a2845";
                            ctx.fillRect(75, 9, 22, 22);
                            // Tiny crescent moon & stars inside window
                            ctx.fillStyle = isDone ? root.colAccentAlt.toString() : "#fbeec4";
                            ctx.fillRect(88, 12, 4, 4);
                            ctx.fillStyle = lit ? "#1d2742" : "#1a2845";
                            ctx.fillRect(89, 12, 2, 2);
                            ctx.fillStyle = "#e8e3f5";
                            ctx.fillRect(79, 13, 1, 1);
                            ctx.fillRect(83, 18, 1, 1);
                            // Window muntins
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(85, 9, 2, 22);
                            ctx.fillRect(75, 19, 22, 2);

                            // Desk surface (wooden slab)
                            ctx.fillStyle = lit ? (breakTint ? "#4a3038" : "#4f3428") : "#241d21";
                            ctx.fillRect(0, 42, 108, 14);
                            ctx.fillStyle = lit ? (breakTint ? "#64424c" : "#6b4735") : "#30262b";
                            ctx.fillRect(0, 42, 108, 2);
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(0, 41, 108, 1);
                            ctx.fillRect(0, 50, 108, 1);

                            // Stepped pixel light cone while any timer preset is running
                            if (lit) {
                                // Outer soft wash (amber for focus, cozy rose/warm tint for break/long)
                                ctx.fillStyle = breakTint
                                    ? (flick ? "rgba(245, 150, 186, 0.13)" : "rgba(245, 150, 186, 0.18)")
                                    : (flick ? "rgba(255, 200, 102, 0.14)" : "rgba(255, 200, 102, 0.18)");
                                for (let y = 19; y < 44; y++) {
                                    const k = y - 19;
                                    const x0 = Math.max(4, Math.floor(28 - k * 0.65));
                                    const x1 = Math.min(84, Math.floor(42 + k * 1.15));
                                    ctx.fillRect(x0, y, x1 - x0, 1);
                                }
                                // Mid cone
                                ctx.fillStyle = breakTint
                                    ? (flick ? "rgba(250, 185, 208, 0.22)" : "rgba(250, 185, 208, 0.28)")
                                    : (flick ? "rgba(255, 220, 138, 0.24)" : "rgba(255, 220, 138, 0.30)");
                                for (let y = 19; y < 43; y++) {
                                    const k = y - 19;
                                    const x0 = Math.max(8, Math.floor(30 - k * 0.4));
                                    const x1 = Math.min(72, Math.floor(40 + k * 0.85));
                                    ctx.fillRect(x0, y, x1 - x0, 1);
                                }
                                // Elliptical desk puddle highlight
                                ctx.fillStyle = breakTint ? "rgba(255, 210, 226, 0.36)" : "rgba(255, 232, 168, 0.38)";
                                ctx.fillRect(16, 42, 46, 4);
                                ctx.fillStyle = breakTint ? "rgba(255, 226, 238, 0.46)" : "rgba(255, 238, 188, 0.48)";
                                ctx.fillRect(24, 42, 30, 2);
                            }

                            // Open pixel notebook under the lamp
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(36, 43, 28, 6);
                            ctx.fillStyle = lit ? "#fff1d0" : "#6c6978";
                            ctx.fillRect(37, 44, 12, 4);
                            ctx.fillRect(51, 44, 12, 4);
                            ctx.fillStyle = lit ? "#8b735c" : "#44424e";
                            ctx.fillRect(49, 44, 2, 4);
                            ctx.fillRect(39, 45, 7, 1);
                            ctx.fillRect(53, 45, 7, 1);
                            ctx.fillRect(39, 47, 5, 1);

                            // Small pixel coffee mug with rising steam
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(72, 39, 8, 8);
                            ctx.fillRect(80, 41, 2, 4);
                            ctx.fillStyle = root.colAccentAlt.toString();
                            ctx.fillRect(73, 40, 6, 6);
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(79, 42, 1, 2);
                            if (lit) {
                                // Stepped animated steam wisps
                                const sy = f % 2;
                                ctx.fillStyle = "rgba(255, 240, 210, 0.55)";
                                ctx.fillRect(74, 35 - sy, 1, 3);
                                ctx.fillRect(77, 34 - ((f + 1) % 2), 1, 3);
                            }

                            // Articulated vintage pixel desk lamp (left side)
                            // Heavy weighted base
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(9, 41, 20, 6);
                            ctx.fillStyle = root.colAccent.toString();
                            ctx.fillRect(10, 42, 18, 4);
                            ctx.fillStyle = Qt.lighter(root.colAccent, 1.25).toString();
                            ctx.fillRect(11, 42, 10, 1);

                            // Lower & upper articulated arms
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(15, 25, 4, 17);
                            ctx.fillRect(16, 17, 4, 10);
                            ctx.fillRect(18, 12, 14, 5);
                            ctx.fillStyle = "#d5cde6";
                            ctx.fillRect(16, 26, 2, 15);
                            ctx.fillRect(17, 18, 2, 9);
                            ctx.fillRect(19, 13, 12, 3);
                            // Brass elbow joint
                            ctx.fillStyle = "#e3b868";
                            ctx.fillRect(15, 23, 4, 4);
                            ctx.fillRect(16, 12, 4, 4);

                            // Angled lamp shade
                            ctx.fillStyle = "#0b0910";
                            ctx.fillRect(28, 10, 10, 4);
                            ctx.fillRect(25, 13, 16, 4);
                            ctx.fillRect(23, 16, 20, 4);
                            ctx.fillStyle = root.colAccent.toString();
                            ctx.fillRect(29, 11, 8, 3);
                            ctx.fillRect(26, 14, 14, 3);
                            ctx.fillRect(24, 17, 18, 2);
                            ctx.fillStyle = Qt.lighter(root.colAccent, 1.25).toString();
                            ctx.fillRect(26, 14, 5, 2);
                            ctx.fillRect(24, 17, 6, 1);

                            // Glowing bulb rim
                            ctx.fillStyle = lit
                                ? (breakTint
                                    ? (flick ? "#ffd6e6" : "#fff0f6")
                                    : (flick ? "#ffe5a1" : "#fff7d6"))
                                : (isDone ? root.colAccentAlt.toString() : "#595468");
                            ctx.fillRect(27, 19, 12, 2);

                            // Floating dust motes inside beam
                            if (lit) {
                                ctx.fillStyle = breakTint ? "rgba(255, 225, 238, 0.72)" : "rgba(255, 245, 200, 0.72)";
                                const dy1 = f % 4;
                                const dy2 = (f + 2) % 4;
                                ctx.fillRect(36, 24 + dy1, 1, 1);
                                ctx.fillRect(46, 30 + dy2, 1, 1);
                                ctx.fillRect(28, 34 + (f % 3), 1, 1);
                            }
                        } catch (err) {
                            console.warn("pixel-focus lamp onPaint error:", err);
                        }
                    }
                }

                // Hover-only preset pills (25M / 5M / 15M)
                Row {
                    id: presetPills

                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 5
                    anchors.rightMargin: 5
                    spacing: 3
                    z: 6
                    opacity: (cardHover.hovered && !root.editMode) ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        enabled: !root.ecoMax
                        NumberAnimation { duration: 120 }
                    }

                    Repeater {
                        model: root.presets

                        delegate: Rectangle {
                            id: presetBtn

                            required property var modelData
                            readonly property bool selected: root.activePreset === String(modelData.key)

                            implicitWidth: pLbl.implicitWidth + 8
                            implicitHeight: 17
                            radius: 0
                            color: presetBtn.selected
                                ? root.colAccent
                                : (presetMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0)
                            border.width: 1
                            border.color: presetBtn.selected ? root.colOutlineContrast : root.colOutline

                            Text {
                                id: pLbl

                                anchors.centerIn: parent
                                text: String(presetBtn.modelData.label)
                                font.family: root.fontDisplay
                                font.pixelSize: 7
                                font.bold: true
                                color: presetBtn.selected ? root.colSurface0 : root.colText
                            }

                            MouseArea {
                                id: presetMouse

                                anchors.fill: parent
                                enabled: !root.editMode && presetPills.opacity > 0.1
                                hoverEnabled: enabled
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: (mouse) => {
                                    void mouse;
                                    root.selectPreset(String(presetBtn.modelData.key));
                                }
                            }
                        }
                    }
                }
            }

            // Crisp MM:SS countdown readout
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: root.formatClock(root.remainingSeconds)
                font.family: root.fontDisplay
                font.pixelSize: 26
                font.bold: true
                color: root.isCompleted
                    ? root.colAccentAlt
                    : (root.isLit ? root.colText : root.colMuted)
            }

            // Stepped 14-segment pixel progress bar
            Rectangle {
                id: progressTrack

                readonly property int segmentCount: 14
                readonly property int litSegments: root.progress <= 0.001
                    ? 0
                    : Math.max(1, Math.min(segmentCount, Math.round(root.progress * segmentCount)))

                Layout.fillWidth: true
                Layout.preferredHeight: 13
                radius: 0
                color: root.colSurface0
                border.width: 2
                border.color: root.isLit ? root.activeHighlightColor : root.colOutlineContrast

                Item {
                    id: progInner

                    anchors.fill: parent
                    anchors.margins: 3

                    Repeater {
                        model: progressTrack.segmentCount

                        delegate: Rectangle {
                            required property int index
                            readonly property bool lit: index < progressTrack.litSegments
                            readonly property int colStart: Math.round((index * progInner.width) / progressTrack.segmentCount)
                            readonly property int colEnd: Math.round(((index + 1) * progInner.width) / progressTrack.segmentCount)

                            x: colStart
                            width: Math.max(2, colEnd - colStart - (index < progressTrack.segmentCount - 1 ? 2 : 0))
                            height: progInner.height
                            radius: 0
                            color: lit
                                ? (root.activePreset === "focus" && !root.isCompleted ? root.colAccent : root.colAccentAlt)
                                : root.colSurface2

                            Rectangle {
                                visible: lit
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 2
                                color: Qt.lighter(root.activePreset === "focus" && !root.isCompleted ? root.colAccent : root.colAccentAlt, 1.25)
                            }
                        }
                    }
                }
            }

            // Direct-click Neo-Cartoon Start/Pause & Reset buttons (disabled in editMode)
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 1
                spacing: 8

                // Start / Pause / Again button
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 33

                    Rectangle {
                        x: 0
                        y: 3
                        width: parent.width
                        height: 30
                        color: root.colShadow
                    }

                    Rectangle {
                        x: 0
                        y: startMouse.pressed ? 2 : 0
                        width: parent.width
                        height: 30
                        color: root.isRunning
                            ? root.colAccentAlt
                            : (startMouse.containsMouse ? root.colAccent : root.colSurface2)
                        border.width: 2
                        border.color: root.isRunning ? root.colOutlineContrast : root.colAccent

                        Text {
                            anchors.centerIn: parent
                            text: root.isRunning ? "PAUSE" : (root.isCompleted ? "AGAIN" : "START")
                            font.family: root.fontDisplay
                            font.pixelSize: 10
                            font.bold: true
                            color: root.isRunning || startMouse.containsMouse ? root.colSurface0 : root.colText
                        }
                    }

                    MouseArea {
                        id: startMouse

                        anchors.fill: parent
                        enabled: !root.editMode
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: (mouse) => {
                            void mouse;
                            root.toggleStartPause();
                        }
                    }
                }

                // Reset button
                Item {
                    Layout.preferredWidth: 66
                    Layout.preferredHeight: 33

                    Rectangle {
                        x: 0
                        y: 3
                        width: parent.width
                        height: 30
                        color: root.colShadow
                    }

                    Rectangle {
                        x: 0
                        y: resetMouse.pressed ? 2 : 0
                        width: parent.width
                        height: 30
                        color: resetMouse.containsMouse ? root.colSurfaceAccent : root.colSurface2
                        border.width: 2
                        border.color: resetMouse.containsMouse ? root.colAccent : root.colOutline

                        Text {
                            anchors.centerIn: parent
                            text: "RESET"
                            font.family: root.fontDisplay
                            font.pixelSize: 9
                            font.bold: true
                            color: root.colText
                        }
                    }

                    MouseArea {
                        id: resetMouse

                        anchors.fill: parent
                        enabled: !root.editMode
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: (mouse) => {
                            void mouse;
                            root.resetTimer();
                        }
                    }
                }
            }
        }
    }
}
