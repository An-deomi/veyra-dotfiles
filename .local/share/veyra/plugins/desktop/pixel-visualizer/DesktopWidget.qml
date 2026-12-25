import QtQuick
import QtQuick.Layouts

// Native Veyra v2 Desktop Widget: Neo-Cartoon + Pixel Art Audio Visualizer.
// Pure QtQuick + Canvas consuming Veyra's shared CavaService feed via pluginApi.audio
// (zero duplicate cava processes, zero idle repaint loops, Eco Max safe).
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var colors: pluginApi ? pluginApi.colors : null
    readonly property var theme: pluginApi ? pluginApi.theme : null
    readonly property var audio: pluginApi ? pluginApi.audio : null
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

    // Persisted widget modes
    property string vizMode: "bars"    // "bars" | "mirror" | "wave"
    property string frameMode: "card"  // "card" | "float"

    readonly property bool isCard: root.frameMode !== "float"
    readonly property int barCount: 24
    readonly property bool audioLive: Boolean(root.audio && root.audio.active && (root.audio.hasSignal || root.audio.isPlaying))
    readonly property bool isLive: root.audioLive && !root.ecoMax
    property bool hasResidualEnergy: false
    property var lastSubscribedAudio: null

    implicitWidth: 320
    implicitHeight: 112

    QtObject {
        id: physics

        property var raw: []
        property var smoothed: []
        property var peaks: []
        property var peakVel: []
        property var peakHold: []

        function ensureSize(n) {
            if (raw.length === n)
                return;
            raw = new Array(n);
            smoothed = new Array(n);
            peaks = new Array(n);
            peakVel = new Array(n);
            peakHold = new Array(n);
            for (let i = 0; i < n; i++) {
                raw[i] = 0;
                smoothed[i] = 0;
                peaks[i] = 0;
                peakVel[i] = 0;
                peakHold[i] = 0;
            }
        }

        function reset() {
            ensureSize(root.barCount);
            for (let i = 0; i < root.barCount; i++) {
                raw[i] = 0;
                smoothed[i] = 0;
                peaks[i] = 0;
                peakVel[i] = 0;
                peakHold[i] = 0;
            }
        }
    }

    function modeLabel() {
        if (root.vizMode === "mirror")
            return "MIRROR";
        if (root.vizMode === "wave")
            return "WAVE";
        return "LED BARS";
    }

    function playTick() {
        if (root.pluginApi && typeof root.pluginApi.playUiSound === "function")
            root.pluginApi.playUiSound("ui-tick");
    }

    function persistData(patch) {
        if (root.pluginApi && typeof root.pluginApi.updateWidgetData === "function")
            root.pluginApi.updateWidgetData(patch);
    }

    function syncSubscription() {
        const nextAudio = root.audio;
        if (root.lastSubscribedAudio && root.lastSubscribedAudio !== nextAudio) {
            if (typeof root.lastSubscribedAudio.setSubscribed === "function")
                root.lastSubscribedAudio.setSubscribed(false);
        }
        root.lastSubscribedAudio = nextAudio;
        if (nextAudio && typeof nextAudio.setSubscribed === "function")
            nextAudio.setSubscribed(!root.desktopCovered && !root.ecoMax);
    }

    function syncFromWidgetData() {
        const wd = (root.pluginApi && root.pluginApi.widgetData && typeof root.pluginApi.widgetData === "object")
            ? root.pluginApi.widgetData
            : root.widgetData;
        if (!wd || typeof wd !== "object")
            return;
        if (typeof wd.mode === "string") {
            const m = wd.mode.toLowerCase();
            if (m === "bars" || m === "mirror" || m === "wave")
                root.vizMode = m;
        }
        if (typeof wd.frame === "string") {
            const f = wd.frame.toLowerCase();
            if (f === "card" || f === "float")
                root.frameMode = f;
        }
    }

    function cycleMode() {
        root.playTick();
        const next = root.vizMode === "bars" ? "mirror" : (root.vizMode === "mirror" ? "wave" : "bars");
        root.vizMode = next;
        root.persistData({ "mode": next });
        vizCanvas.requestPaint();
    }

    function toggleFrame() {
        root.playTick();
        const next = root.frameMode === "card" ? "float" : "card";
        root.frameMode = next;
        root.persistData({ "frame": next });
        vizCanvas.requestPaint();
    }

    function sampleBarsFromAudio() {
        physics.ensureSize(root.barCount);
        const src = (root.audio && Array.isArray(root.audio.bars)) ? root.audio.bars : [];
        if (root.ecoMax || src.length === 0) {
            for (let i = 0; i < root.barCount; i++)
                physics.raw[i] = 0;
            return;
        }

        const n = root.barCount;
        const srcLen = src.length;
        let maxVal = 0;
        for (let i = 0; i < n; i++) {
            const start = Math.floor((i * srcLen) / n);
            const end = Math.max(start + 1, Math.floor(((i + 1) * srcLen) / n));
            let peak = 0;
            for (let k = start; k < end && k < srcLen; k++) {
                const v = Number(src[k]);
                if (Number.isFinite(v) && v > peak)
                    peak = v;
            }
            const norm = Math.max(0, Math.min(1, peak / 100.0));
            physics.raw[i] = norm;
            if (norm > maxVal)
                maxVal = norm;
        }

        if (maxVal > 0.01 || root.audioLive)
            root.hasResidualEnergy = true;
    }

    onPluginApiChanged: {
        root.syncSubscription();
        root.syncFromWidgetData();
        root.sampleBarsFromAudio();
        vizCanvas.requestPaint();
    }

    onWidgetDataChanged: {
        root.syncFromWidgetData();
        vizCanvas.requestPaint();
    }

    onDesktopCoveredChanged: {
        root.syncSubscription();
        if (root.desktopCovered) {
            physics.reset();
            root.hasResidualEnergy = false;
        }
        vizCanvas.requestPaint();
    }

    onEcoMaxChanged: {
        root.syncSubscription();
        if (root.ecoMax) {
            physics.reset();
            root.hasResidualEnergy = false;
        }
        vizCanvas.requestPaint();
    }

    onAudioLiveChanged: {
        if (root.audioLive && !root.ecoMax) {
            root.hasResidualEnergy = true;
            root.sampleBarsFromAudio();
        }
        vizCanvas.requestPaint();
    }

    Connections {
        target: root.pluginApi
        function onWidgetDataChanged() {
            root.syncFromWidgetData();
            vizCanvas.requestPaint();
        }
    }

    Connections {
        target: root.audio
        function onBarsChanged() {
            root.sampleBarsFromAudio();
        }
    }

    Component.onCompleted: {
        physics.reset();
        root.syncSubscription();
        root.syncFromWidgetData();
        root.sampleBarsFromAudio();
        vizCanvas.requestPaint();
    }

    Component.onDestruction: {
        if (root.lastSubscribedAudio && typeof root.lastSubscribedAudio.setSubscribed === "function")
            root.lastSubscribedAudio.setSubscribed(false);
        root.lastSubscribedAudio = null;
    }

    // Physics + falling peak-hold gravity loop. Automatically stops when silent
    // and bars/peaks settle to zero (zero idle wakeups).
    Timer {
        id: physicsTimer

        interval: 42
        repeat: true
        running: root.visible && !root.ecoMax && !root.desktopCovered && (root.audioLive || root.hasResidualEnergy)
        onTriggered: {
            physics.ensureSize(root.barCount);
            const n = root.barCount;
            let maxEnergy = 0;

            for (let i = 0; i < n; i++) {
                const target = root.audioLive ? physics.raw[i] : 0;
                const prev = physics.smoothed[i];
                const next = target > prev
                    ? (prev + (target - prev) * 0.55)
                    : (prev + (target - prev) * 0.22);
                const clean = next < 0.002 ? 0 : next;
                physics.smoothed[i] = clean;

                if (clean >= physics.peaks[i]) {
                    physics.peaks[i] = clean;
                    physics.peakVel[i] = 0;
                    physics.peakHold[i] = 7;
                } else if (physics.peakHold[i] > 0) {
                    physics.peakHold[i] -= 1;
                } else {
                    physics.peakVel[i] += 0.0045;
                    const fell = physics.peaks[i] - physics.peakVel[i];
                    physics.peaks[i] = fell > clean ? fell : clean;
                    if (physics.peaks[i] < 0.002) {
                        physics.peaks[i] = 0;
                        physics.peakVel[i] = 0;
                    }
                }

                if (clean > maxEnergy)
                    maxEnergy = clean;
                if (physics.peaks[i] > maxEnergy)
                    maxEnergy = physics.peaks[i];
            }

            if (!root.audioLive && maxEnergy < 0.004) {
                physics.reset();
                root.hasResidualEnergy = false;
            }
            vizCanvas.requestPaint();
        }
    }

    HoverHandler {
        id: cardHover
    }

    // Hard-offset Neo-Cartoon shadow (CARD mode only, strictly inside 320x112 bounds)
    Rectangle {
        visible: root.isCard
        x: 4
        y: 4
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colShadow
    }

    // Main Neo-Cartoon chassis (transparent in FLOAT mode)
    Rectangle {
        id: chassis

        x: 0
        y: 0
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.isCard ? root.colSurface1 : "transparent"
        border.width: root.isCard ? 2 : 0
        border.color: root.isLive ? root.colAccent : root.colOutline

        // Pixel corner rivets (CARD mode only)
        Rectangle { visible: root.isCard; x: 4; y: 4; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { visible: root.isCard; anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { visible: root.isCard; x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { visible: root.isCard; anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }

        // Recessed LED meter bay (transparent & borderless in FLOAT mode)
        Rectangle {
            id: meterBay

            anchors.fill: parent
            anchors.margins: root.isCard ? 8 : 2
            radius: 0
            color: root.isCard ? root.colSurface0 : "transparent"
            border.width: root.isCard ? 2 : 0
            border.color: root.colOutlineContrast

            Canvas {
                id: vizCanvas

                property bool loggedFirstPaint: false

                anchors.fill: parent
                anchors.margins: root.isCard ? 6 : 4
                smooth: false
                antialiasing: false
                renderTarget: Canvas.Image
                renderStrategy: Canvas.Immediate

                Connections {
                    target: root
                    function onColAccentChanged() { vizCanvas.requestPaint(); }
                    function onColAccentAltChanged() { vizCanvas.requestPaint(); }
                    function onColSurface0Changed() { vizCanvas.requestPaint(); }
                    function onColSurface2Changed() { vizCanvas.requestPaint(); }
                    function onColTextChanged() { vizCanvas.requestPaint(); }
                    function onColOutlineContrastChanged() { vizCanvas.requestPaint(); }
                    function onVizModeChanged() { vizCanvas.requestPaint(); }
                    function onFrameModeChanged() { vizCanvas.requestPaint(); }
                }

                onAvailableChanged: {
                    if (available)
                        requestPaint();
                }

                onWidthChanged: if (available) requestPaint()
                onHeightChanged: if (available) requestPaint()

                onPaint: {
                    try {
                        const ctx = getContext("2d");
                        if (!ctx)
                            return;
                        const w = Math.floor(width);
                        const h = Math.floor(height);
                        if (w <= 0 || h <= 0)
                            return;

                        ctx.clearRect(0, 0, width, height);
                        physics.ensureSize(root.barCount);

                        const n = root.barCount;
                        const gapX = 2;
                        const colW = Math.max(4, Math.floor((w - (n - 1) * gapX) / n));
                        const totalW = n * colW + (n - 1) * gapX;
                        const offsetX = Math.floor((w - totalW) / 2);

                        const acc = root.colAccent.toString();
                        const accLight = Qt.lighter(root.colAccent, 1.28).toString();
                        const alt = root.colAccentAlt.toString();
                        const altLight = Qt.lighter(root.colAccentAlt, 1.22).toString();
                        const txt = root.colText.toString();
                        const shadow = root.colOutlineContrast.toString();
                        const slotBase = Qt.rgba(root.colSurface2.r, root.colSurface2.g, root.colSurface2.b, 0.32).toString();
                        const floatBase = Qt.rgba(root.colMuted.r, root.colMuted.g, root.colMuted.b, 0.45).toString();
                        const isCard = root.isCard;
                        const mode = root.vizMode;

                        if (mode === "bars") {
                            const segH = 4;
                            const gapY = 2;
                            const pitchY = segH + gapY;
                            const maxRows = Math.max(3, Math.floor((h + gapY) / pitchY));
                            const bottomY = h - segH;

                            for (let i = 0; i < n; i++) {
                                const bx = offsetX + i * (colW + gapX);
                                const val = physics.smoothed[i] || 0;
                                const peak = physics.peaks[i] || 0;
                                const litRows = val > 0.004 ? Math.max(1, Math.min(maxRows, Math.round(val * maxRows))) : 0;
                                const peakRow = peak > 0.01 ? Math.max(0, Math.min(maxRows - 1, Math.round(peak * maxRows) - 1)) : -1;

                                if (isCard) {
                                    ctx.fillStyle = slotBase;
                                    for (let r = 0; r < maxRows; r++) {
                                        const ry = bottomY - r * pitchY;
                                        ctx.fillRect(bx, ry, colW, segH);
                                    }
                                }

                                // Idle flat baseline LED row
                                if (litRows === 0) {
                                    if (!isCard) {
                                        ctx.fillStyle = shadow;
                                        ctx.fillRect(bx + 1, bottomY + 3, colW, 2);
                                    }
                                    ctx.fillStyle = isCard ? acc : floatBase;
                                    ctx.fillRect(bx, bottomY + 2, colW, 2);
                                }

                                for (let r = 0; r < litRows; r++) {
                                    const ry = bottomY - r * pitchY;
                                    const hot = r >= Math.floor(maxRows * 0.6);
                                    if (!isCard) {
                                        ctx.fillStyle = shadow;
                                        ctx.fillRect(bx + 1, ry + 1, colW, segH);
                                    }
                                    ctx.fillStyle = hot ? alt : acc;
                                    ctx.fillRect(bx, ry, colW, segH);
                                    ctx.fillStyle = hot ? altLight : accLight;
                                    ctx.fillRect(bx, ry, colW, 1);
                                }

                                if (peakRow >= 0 && (peakRow >= litRows || peak > val + 0.04)) {
                                    const py = bottomY - peakRow * pitchY;
                                    if (!isCard) {
                                        ctx.fillStyle = shadow;
                                        ctx.fillRect(bx + 1, py + 1, colW, segH);
                                    }
                                    ctx.fillStyle = txt;
                                    ctx.fillRect(bx, py, colW, segH);
                                }
                            }
                        } else if (mode === "mirror") {
                            const segH = 4;
                            const gapY = 2;
                            const pitchY = segH + gapY;
                            const midY = Math.floor(h / 2) - 1;
                            const halfRows = Math.max(2, Math.floor((midY - 2) / pitchY));

                            // Subtle center spine
                            if (!isCard) {
                                ctx.fillStyle = shadow;
                                ctx.fillRect(offsetX + 1, midY + 1, totalW, 2);
                            }
                            ctx.fillStyle = isCard ? slotBase : floatBase;
                            ctx.fillRect(offsetX, midY, totalW, 2);

                            for (let i = 0; i < n; i++) {
                                // Bass toward center, highs outward symmetrically
                                const distCenter = Math.abs((i + 0.5) - n / 2) / (n / 2);
                                const srcIdx = Math.min(n - 1, Math.floor(distCenter * n));
                                const bx = offsetX + i * (colW + gapX);
                                const val = physics.smoothed[srcIdx] || 0;
                                const peak = physics.peaks[srcIdx] || 0;
                                const litRows = val > 0.004 ? Math.max(1, Math.min(halfRows, Math.round(val * halfRows))) : 0;
                                const peakRow = peak > 0.01 ? Math.max(0, Math.min(halfRows - 1, Math.round(peak * halfRows) - 1)) : -1;

                                if (litRows === 0) {
                                    ctx.fillStyle = isCard ? acc : floatBase;
                                    ctx.fillRect(bx, midY, colW, 2);
                                } else {
                                    for (let r = 0; r < litRows; r++) {
                                        const hot = r >= Math.floor(halfRows * 0.58);
                                        const upY = midY - 2 - segH - r * pitchY;
                                        const dnY = midY + 4 + r * pitchY;
                                        if (!isCard) {
                                            ctx.fillStyle = shadow;
                                            if (upY >= 0) ctx.fillRect(bx + 1, upY + 1, colW, segH);
                                            if (dnY + segH <= h) ctx.fillRect(bx + 1, dnY + 1, colW, segH);
                                        }
                                        ctx.fillStyle = hot ? alt : acc;
                                        if (upY >= 0) {
                                            ctx.fillRect(bx, upY, colW, segH);
                                            ctx.fillStyle = hot ? altLight : accLight;
                                            ctx.fillRect(bx, upY, colW, 1);
                                            ctx.fillStyle = hot ? alt : acc;
                                        }
                                        if (dnY + segH <= h)
                                            ctx.fillRect(bx, dnY, colW, segH);
                                    }
                                    ctx.fillStyle = accLight;
                                    ctx.fillRect(bx, midY, colW, 2);
                                }

                                if (peakRow >= 0 && (peakRow >= litRows || peak > val + 0.04)) {
                                    const pUpY = midY - 2 - segH - peakRow * pitchY;
                                    const pDnY = midY + 4 + peakRow * pitchY;
                                    ctx.fillStyle = txt;
                                    if (pUpY >= 0) {
                                        if (!isCard) {
                                            ctx.fillStyle = shadow;
                                            ctx.fillRect(bx + 1, pUpY + 1, colW, segH);
                                            ctx.fillStyle = txt;
                                        }
                                        ctx.fillRect(bx, pUpY, colW, segH);
                                    }
                                    if (pDnY + segH <= h) {
                                        if (!isCard) {
                                            ctx.fillStyle = shadow;
                                            ctx.fillRect(bx + 1, pDnY + 1, colW, segH);
                                            ctx.fillStyle = txt;
                                        }
                                        ctx.fillRect(bx, pDnY, colW, segH);
                                    }
                                }
                            }
                        } else {
                            // WAVE: stepped retro pixel oscilloscope quantized to discrete 4px rows
                            const cell = 4;
                            const midY = Math.floor(h / 2 / cell) * cell;
                            const maxAmp = Math.max(cell, midY - cell);
                            const echoCol = Qt.rgba(root.colAccentAlt.r, root.colAccentAlt.g, root.colAccentAlt.b, 0.45).toString();

                            // Faint horizontal center baseline grid
                            ctx.fillStyle = isCard ? slotBase : floatBase;
                            for (let gx = offsetX; gx < offsetX + totalW; gx += 6)
                                ctx.fillRect(gx, midY, 4, 2);

                            let prevY = midY;
                            for (let i = 0; i < n; i++) {
                                const bx = offsetX + i * (colW + gapX);
                                const val = physics.smoothed[i] || 0;
                                const peak = physics.peaks[i] || 0;
                                const sign = (i % 2 === 0) ? -1 : 1;
                                const stepY = val > 0.004
                                    ? midY + sign * Math.round((val * maxAmp) / cell) * cell
                                    : midY;
                                const clampedY = Math.max(0, Math.min(h - cell, stepY));

                                // Vertical pixel connector from previous step
                                if (i > 0 && clampedY !== prevY) {
                                    const yTop = Math.min(prevY, clampedY);
                                    const ySpan = Math.abs(clampedY - prevY) + cell;
                                    if (!isCard) {
                                        ctx.fillStyle = shadow;
                                        ctx.fillRect(bx - gapX + 1, yTop + 1, gapX + 1, ySpan);
                                    }
                                    ctx.fillStyle = acc;
                                    ctx.fillRect(bx - gapX, yTop, gapX + 1, ySpan);
                                }

                                // Stepped oscilloscope echo + main pixel bar
                                if (val > 0.004) {
                                    ctx.fillStyle = echoCol;
                                    const echoY = Math.max(0, Math.min(h - cell, midY - (clampedY - midY)));
                                    ctx.fillRect(bx, echoY, colW, cell);
                                }
                                if (!isCard) {
                                    ctx.fillStyle = shadow;
                                    ctx.fillRect(bx + 1, clampedY + 1, colW, cell);
                                }
                                ctx.fillStyle = acc;
                                ctx.fillRect(bx, clampedY, colW, cell);
                                ctx.fillStyle = accLight;
                                ctx.fillRect(bx, clampedY, colW, 1);

                                // Peak crest pip
                                if (peak > 0.05) {
                                    const py = Math.max(0, Math.min(h - 3, midY + sign * Math.round((peak * maxAmp) / cell) * cell));
                                    ctx.fillStyle = alt;
                                    ctx.fillRect(bx, py, colW, 3);
                                }

                                prevY = clampedY;
                            }
                        }

                        if (!vizCanvas.loggedFirstPaint) {
                            vizCanvas.loggedFirstPaint = true;
                            console.log("pixel-visualizer: first frame painted", w + "x" + h, "mode=" + mode, "frame=" + root.frameMode);
                        }
                    } catch (err) {
                        console.warn("pixel-visualizer onPaint error:", err);
                    }
                }
            }

            // Tiny IDLE / ECO pill inside CARD mode when silent (hidden on hover)
            Rectangle {
                visible: root.isCard && !cardHover.hovered && (root.ecoMax || (!root.isLive && !root.hasResidualEnergy))
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.topMargin: 5
                anchors.leftMargin: 5
                implicitWidth: statusLbl.implicitWidth + 8
                implicitHeight: 15
                radius: 0
                color: root.colSurface1
                border.width: 1
                border.color: root.ecoMax ? root.colAccentAlt : root.colOutline

                Text {
                    id: statusLbl

                    anchors.centerIn: parent
                    text: root.ecoMax ? "ECO" : "IDLE"
                    font.family: root.fontDisplay
                    font.pixelSize: 8
                    font.bold: true
                    color: root.ecoMax ? root.colAccentAlt : root.colMuted
                }
            }
        }
    }

    // Hover-only quick pills (strictly hidden when not hovered or during Edit Mode)
    Row {
        id: hoverPills

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: root.isCard ? 12 : 6
        anchors.rightMargin: root.isCard ? 16 : 10
        spacing: 4
        z: 10
        opacity: (cardHover.hovered && !root.editMode) ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            enabled: !root.ecoMax
            NumberAnimation { duration: 120 }
        }

        // Mode toggle pill (LED BARS / MIRROR / WAVE)
        Rectangle {
            implicitWidth: modeLbl.implicitWidth + 10
            implicitHeight: 19
            radius: 0
            color: modeMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
            border.width: 1
            border.color: modeMouse.containsMouse ? root.colAccent : root.colOutline

            Text {
                id: modeLbl

                anchors.centerIn: parent
                text: root.modeLabel()
                font.family: root.fontDisplay
                font.pixelSize: 8
                font.bold: true
                color: root.colAccent
            }

            MouseArea {
                id: modeMouse

                anchors.fill: parent
                enabled: !root.editMode && hoverPills.opacity > 0.1
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: (mouse) => {
                    void mouse;
                    root.cycleMode();
                }
            }
        }

        // Frame toggle pill (CARD / FLOAT)
        Rectangle {
            implicitWidth: frameLbl.implicitWidth + 10
            implicitHeight: 19
            radius: 0
            color: frameMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
            border.width: 1
            border.color: frameMouse.containsMouse ? root.colAccent : root.colOutline

            Text {
                id: frameLbl

                anchors.centerIn: parent
                text: root.isCard ? "CARD" : "FLOAT"
                font.family: root.fontDisplay
                font.pixelSize: 8
                font.bold: true
                color: root.colText
            }

            MouseArea {
                id: frameMouse

                anchors.fill: parent
                enabled: !root.editMode && hoverPills.opacity > 0.1
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: (mouse) => {
                    void mouse;
                    root.toggleFrame();
                }
            }
        }
    }
}
