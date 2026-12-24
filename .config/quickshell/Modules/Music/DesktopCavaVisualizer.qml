import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

PanelWindow {
    id: root

    property bool gameMode: false
    property bool onGamingWorkspace: false

    readonly property bool ecoVisualsMax: SystemInfoService.ecoVisualsActive
        && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool audioLive: MprisService.isPlaying
        || (SettingsService.desktopCavaAnyAudio && CavaService.hasAudioSignal)
    property real residualEnergy: 0
    readonly property bool shouldRender: SettingsService.settingsLoaded
        && SettingsService.desktopCavaEnabled
        && !gameMode
        && !onGamingWorkspace
        && !ecoVisualsMax
        && SystemInfoService.effectivePowerProfile !== "power-saver"

    visible: shouldRender && (audioLive || residualEnergy > 0.004)

    surfaceFormat.opaque: false
    color: "transparent"
    focusable: false
    implicitHeight: SettingsService.desktopCavaHeight + SettingsService.desktopCavaBottomMargin + 64

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "veyra-desktop-visualizer"

    anchors {
        bottom: true
        left: true
        right: true
    }

    // Draw the visualizer without intercepting desktop clicks.
    mask: Region {}

    Item {
        id: stateHolder

        property var smoothed: []
        property var peaks: []
        property var peakHold: []
        property real bassEnergy: 0

        function ensureArrays(count) {
            if (smoothed.length === count)
                return;

            const nextSmoothed = [];
            const nextPeaks = [];
            const nextHold = [];
            for (let i = 0; i < count; i++) {
                nextSmoothed.push(i < smoothed.length ? smoothed[i] : 0);
                nextPeaks.push(i < peaks.length ? peaks[i] : 0);
                nextHold.push(i < peakHold.length ? peakHold[i] : 0);
            }
            smoothed = nextSmoothed;
            peaks = nextPeaks;
            peakHold = nextHold;
        }

        function sampleBar(index, count, rawValues) {
            if (!rawValues || rawValues.length === 0)
                return 0;

            let normPos = 0;
            if (SettingsService.desktopCavaMirror) {
                const center = (count - 1) / 2;
                const dist = center > 0 ? Math.abs(index - center) / center : 0;
                normPos = Math.max(0, Math.min(1, dist));
            } else {
                normPos = count > 1 ? index / (count - 1) : 0;
            }

            const rawPos = normPos * Math.max(0, rawValues.length - 1);
            const lo = Math.floor(rawPos);
            const hi = Math.min(rawValues.length - 1, lo + 1);
            const frac = rawPos - lo;
            const vLo = Number(rawValues[lo]) || 0;
            const vHi = Number(rawValues[hi]) || 0;
            return Math.max(0, Math.min(1, (vLo * (1 - frac) + vHi * frac) / 100));
        }

        function stepFrame() {
            const count = Math.max(12, Math.min(72, SettingsService.desktopCavaBarCount));
            ensureArrays(count);

            const raw = root.audioLive ? CavaService.cavaData : null;
            const attack = 0.52;
            const release = 0.20;
            let energySum = 0;
            let bassSum = 0;
            const bassCount = raw && raw.length > 0 ? Math.min(6, raw.length) : 0;

            if (bassCount > 0) {
                for (let b = 0; b < bassCount; b++)
                    bassSum += (Number(raw[b]) || 0) / 100;
                bassEnergy = bassEnergy * 0.72 + (bassSum / bassCount) * 0.28;
            } else {
                bassEnergy = bassEnergy * 0.85;
            }

            for (let i = 0; i < count; i++) {
                const target = root.audioLive ? sampleBar(i, count, raw) : 0;
                const prev = smoothed[i];
                const coeff = target > prev ? attack : release;
                const val = prev + (target - prev) * coeff;
                smoothed[i] = val < 0.0005 ? 0 : val;
                energySum += smoothed[i];

                if (smoothed[i] >= peaks[i]) {
                    peaks[i] = smoothed[i];
                    peakHold[i] = 14;
                } else if (peakHold[i] > 0) {
                    peakHold[i] -= 1;
                } else {
                    peaks[i] = Math.max(smoothed[i], peaks[i] - 0.016);
                }
            }

            root.residualEnergy = count > 0 ? (energySum / count) : 0;
            canvas.requestPaint();
        }
    }

    Timer {
        id: frameTimer

        interval: 16
        repeat: true
        running: root.visible
        onTriggered: stateHolder.stepFrame()
    }

    onVisibleChanged: {
        if (!visible) {
            stateHolder.smoothed = [];
            stateHolder.peaks = [];
            stateHolder.peakHold = [];
            stateHolder.bassEnergy = 0;
        }
    }

    Canvas {
        id: canvas

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: SettingsService.desktopCavaBottomMargin
        width: Math.min(Math.max(120, parent.width - 24), SettingsService.desktopCavaWidth)
        height: SettingsService.desktopCavaHeight + 20
        antialiasing: SettingsService.desktopCavaStyle !== "pixel" && !Tokens.pixelMode
        opacity: root.audioLive
            ? SettingsService.desktopCavaOpacity
            : Math.min(SettingsService.desktopCavaOpacity, root.residualEnergy * 4)

        function colorAt(t, alpha) {
            const clamped = Math.max(0, Math.min(1, t));
            const a = alpha !== undefined ? alpha : 1.0;
            const mode = SettingsService.desktopCavaColorMode;
            let c;
            if (mode === "accent") {
                c = Tokens.accent;
            } else if (mode === "complementary") {
                c = Tokens.accentComplementary;
            } else if (mode === "rainbow") {
                const lum = ThemeService.isDark ? 0.64 : 0.48;
                c = Qt.hsla(clamped * 0.88, 0.78, lum, 1.0);
            } else {
                const c1 = Tokens.accent;
                const c2 = Tokens.accentComplementary;
                c = Qt.rgba(
                    c1.r * (1 - clamped) + c2.r * clamped,
                    c1.g * (1 - clamped) + c2.g * clamped,
                    c1.b * (1 - clamped) + c2.b * clamped,
                    1.0
                );
            }
            return Qt.rgba(c.r, c.g, c.b, a).toString();
        }

        function colorObjAt(t) {
            const clamped = Math.max(0, Math.min(1, t));
            const mode = SettingsService.desktopCavaColorMode;
            if (mode === "accent")
                return Tokens.accent;
            if (mode === "complementary")
                return Tokens.accentComplementary;
            if (mode === "rainbow") {
                const lum = ThemeService.isDark ? 0.64 : 0.48;
                return Qt.hsla(clamped * 0.88, 0.78, lum, 1.0);
            }
            const c1 = Tokens.accent;
            const c2 = Tokens.accentComplementary;
            return Qt.rgba(
                c1.r * (1 - clamped) + c2.r * clamped,
                c1.g * (1 - clamped) + c2.g * clamped,
                c1.b * (1 - clamped) + c2.b * clamped,
                1.0
            );
        }

        function createHorizontalGradient(ctx, x0, x1, alpha) {
            const grad = ctx.createLinearGradient(x0, 0, x1, 0);
            const stops = 6;
            for (let s = 0; s <= stops; s++) {
                const t = s / stops;
                grad.addColorStop(t, colorAt(t, alpha));
            }
            return grad;
        }

        function fillRoundedRect(ctx, x, y, w, h, r) {
            if (w <= 0 || h <= 0)
                return;
            const radius = Math.min(r, w / 2, h / 2);
            ctx.beginPath();
            ctx.moveTo(x + radius, y);
            ctx.lineTo(x + w - radius, y);
            ctx.quadraticCurveTo(x + w, y, x + w, y + radius);
            ctx.lineTo(x + w, y + h - radius);
            ctx.quadraticCurveTo(x + w, y + h, x + w - radius, y + h);
            ctx.lineTo(x + radius, y + h);
            ctx.quadraticCurveTo(x, y + h, x, y + h - radius);
            ctx.lineTo(x, y + radius);
            ctx.quadraticCurveTo(x, y, x + radius, y);
            ctx.closePath();
            ctx.fill();
        }

        function buildWavePath(ctx, pts) {
            ctx.beginPath();
            ctx.moveTo(pts[0].x, pts[0].y);
            for (let i = 0; i < pts.length - 1; i++) {
                const mx = (pts[i].x + pts[i + 1].x) * 0.5;
                const my = (pts[i].y + pts[i + 1].y) * 0.5;
                ctx.quadraticCurveTo(pts[i].x, pts[i].y, mx, my);
            }
            const last = pts[pts.length - 1];
            ctx.lineTo(last.x, last.y);
        }

        function paintWave(ctx, w, h, vals) {
            const padX = 8;
            const base = h - 8;
            const usableW = Math.max(10, w - padX * 2);
            const maxAmp = Math.max(16, h - 22);
            const n = vals.length;
            const pts = [];
            const echoPts = [];

            for (let i = 0; i < n; i++) {
                const t = n > 1 ? i / (n - 1) : 0.5;
                const x = padX + t * usableW;
                const amp = Math.max(0.015, vals[i]) * maxAmp;
                pts.push({ x: x, y: base - amp });
                echoPts.push({ x: x, y: base - amp * 0.62 - 4 });
            }

            // Ghost echo wave
            buildWavePath(ctx, echoPts);
            ctx.strokeStyle = createHorizontalGradient(ctx, padX, padX + usableW, 0.30);
            ctx.lineWidth = 2;
            ctx.lineCap = "round";
            ctx.stroke();

            // Filled gradient under primary wave
            buildWavePath(ctx, pts);
            ctx.lineTo(padX + usableW, base);
            ctx.lineTo(padX, base);
            ctx.closePath();

            const fillGrad = ctx.createLinearGradient(0, base - maxAmp, 0, base);
            const midColor = colorAt(0.5, 0.42);
            const topColor = colorAt(0.25, 0.55);
            fillGrad.addColorStop(0.0, topColor);
            fillGrad.addColorStop(0.55, midColor);
            fillGrad.addColorStop(1.0, colorAt(0.5, 0.02));
            ctx.fillStyle = fillGrad;
            ctx.fill();

            // Soft layered glow along top ridge
            if (SettingsService.desktopCavaGlow) {
                buildWavePath(ctx, pts);
                ctx.strokeStyle = createHorizontalGradient(ctx, padX, padX + usableW, 0.18 + stateHolder.bassEnergy * 0.18);
                ctx.lineWidth = 10;
                ctx.lineCap = "round";
                ctx.stroke();

                buildWavePath(ctx, pts);
                ctx.strokeStyle = createHorizontalGradient(ctx, padX, padX + usableW, 0.36);
                ctx.lineWidth = 5;
                ctx.stroke();
            }

            // Crisp top stroke
            buildWavePath(ctx, pts);
            ctx.strokeStyle = createHorizontalGradient(ctx, padX, padX + usableW, 0.96);
            ctx.lineWidth = 2.4;
            ctx.lineCap = "round";
            ctx.stroke();
        }

        function paintPixelBars(ctx, w, h, vals, peaks) {
            const count = vals.length;
            const padX = 8;
            const base = Math.floor(h - 8);
            const usableW = Math.max(10, w - padX * 2);
            const maxBarH = Math.max(14, h - 24);
            const maxGap = Math.max(0, Math.floor((usableW - count * 4) / Math.max(1, count - 1)));
            const gap = Math.max(1, Math.min(SettingsService.desktopCavaSpacing, maxGap));
            const barW = Math.max(4, Math.floor((usableW - gap * (count - 1)) / count));
            const totalW = count * barW + Math.max(0, count - 1) * gap;
            const startX = Math.floor((w - totalW) * 0.5);
            const segH = 5;
            const segGap = 2;
            const step = segH + segGap;
            const maxSegs = Math.max(2, Math.floor(maxBarH / step));
            const shadowColor = Tokens.hardShadowColor.toString();
            const outlineColor = Tokens.outlineContrast.toString();

            // Crisp Neo-Cartoon base rail
            ctx.fillStyle = shadowColor;
            ctx.fillRect(startX + 2, base + 2, totalW, 4);
            ctx.fillStyle = outlineColor;
            ctx.fillRect(startX, base, totalW, 4);
            ctx.fillStyle = Tokens.surface2.toString();
            ctx.fillRect(startX + 1, base + 1, Math.max(0, totalW - 2), 2);

            for (let i = 0; i < count; i++) {
                const t = count > 1 ? i / (count - 1) : 0.5;
                const x = startX + i * (barW + gap);
                const litSegs = vals[i] > 0.02
                    ? Math.max(1, Math.min(maxSegs, Math.round(vals[i] * maxSegs)))
                    : 0;
                const baseCol = colorObjAt(t);
                const fillStr = Qt.rgba(baseCol.r, baseCol.g, baseCol.b, 0.98).toString();
                const hlCol = Qt.lighter(baseCol, 1.28);
                const hlStr = Qt.rgba(hlCol.r, hlCol.g, hlCol.b, 1.0).toString();

                for (let s = 0; s < litSegs; s++) {
                    const segY = base - 2 - (s + 1) * step + segGap;

                    // 2px hard-offset Neo-Cartoon shadow
                    ctx.fillStyle = shadowColor;
                    ctx.fillRect(x + 2, segY + 2, barW, segH);

                    // Dark outline frame
                    ctx.fillStyle = outlineColor;
                    ctx.fillRect(x, segY, barW, segH);

                    // Segment fill + crisp top pixel highlight
                    const innerW = Math.max(1, barW - 2);
                    const innerH = Math.max(1, segH - 2);
                    ctx.fillStyle = fillStr;
                    ctx.fillRect(x + 1, segY + 1, innerW, innerH);
                    if (innerH >= 2) {
                        ctx.fillStyle = hlStr;
                        ctx.fillRect(x + 1, segY + 1, innerW, Math.min(2, innerH - 1));
                    }
                }

                if (SettingsService.desktopCavaPeakCaps && peaks && peaks.length > i && peaks[i] > 0.03) {
                    const peakSeg = Math.max(1, Math.min(maxSegs, Math.round(peaks[i] * maxSegs)));
                    const capY = Math.max(2, base - 2 - peakSeg * step - 4);
                    ctx.fillStyle = shadowColor;
                    ctx.fillRect(x + 2, capY + 2, barW, 4);
                    ctx.fillStyle = outlineColor;
                    ctx.fillRect(x, capY, barW, 4);
                    ctx.fillStyle = hlStr;
                    ctx.fillRect(x + 1, capY + 1, Math.max(1, barW - 2), 2);
                }
            }
        }

        function paintBars(ctx, w, h, vals, peaks) {
            const count = vals.length;
            const padX = 8;
            const base = h - 8;
            const usableW = Math.max(10, w - padX * 2);
            const maxBarH = Math.max(12, h - 22);
            const maxGap = Math.max(0, (usableW - count * 2) / Math.max(1, count - 1));
            const gap = Math.min(SettingsService.desktopCavaSpacing, maxGap);
            const barW = Math.max(2, (usableW - gap * (count - 1)) / count);
            const drawW = Math.min(10, Math.max(2, barW));
            const xOffset = (barW - drawW) * 0.5;
            const radius = Tokens.pixelMode ? 0 : Math.min(drawW * 0.5, 4);
            const crispOutline = Tokens.pixelMode;
            const shadowColor = Tokens.hardShadowColor.toString();
            const outlineColor = Tokens.outlineContrast.toString();

            for (let i = 0; i < count; i++) {
                const t = count > 1 ? i / (count - 1) : 0.5;
                const x = Math.round(padX + i * (barW + gap) + xOffset);
                const barH = Math.max(3, Math.round(vals[i] * maxBarH));
                const y = Math.round(base - barH);

                if (crispOutline) {
                    ctx.fillStyle = shadowColor;
                    ctx.fillRect(x + 2, y + 2, Math.round(drawW), barH);
                    ctx.fillStyle = outlineColor;
                    ctx.fillRect(x - 1, y - 1, Math.round(drawW) + 2, barH + 2);
                } else if (SettingsService.desktopCavaGlow && vals[i] > 0.05) {
                    ctx.fillStyle = colorAt(t, 0.18 + vals[i] * 0.16);
                    fillRoundedRect(ctx, x - 2, y - 2, drawW + 4, barH + 4, radius + 2);
                }

                ctx.fillStyle = colorAt(t, 0.94);
                if (crispOutline)
                    ctx.fillRect(x, y, Math.round(drawW), barH);
                else
                    fillRoundedRect(ctx, x, y, drawW, barH, radius);

                if (SettingsService.desktopCavaPeakCaps && peaks && peaks.length > i) {
                    const peakH = Math.max(3, Math.round(peaks[i] * maxBarH));
                    const capY = Math.max(4, Math.round(base - peakH - 5));
                    if (crispOutline) {
                        ctx.fillStyle = outlineColor;
                        ctx.fillRect(x - 1, capY - 1, Math.round(drawW) + 2, 5);
                        ctx.fillStyle = colorAt(t, 1.0);
                        ctx.fillRect(x, capY, Math.round(drawW), 3);
                    } else {
                        ctx.fillStyle = colorAt(t, 0.95);
                        fillRoundedRect(ctx, x, capY, drawW, 2.5, 1.25);
                    }
                }
            }
        }

        function paintMirror(ctx, w, h, vals) {
            const count = vals.length;
            const padX = 8;
            const usableW = Math.max(10, w - padX * 2);
            const axisY = h * 0.64;
            const upMax = Math.max(10, axisY - 10);
            const downMax = Math.max(6, (h - axisY - 6));
            const maxGap = Math.max(0, (usableW - count * 2) / Math.max(1, count - 1));
            const gap = Math.min(SettingsService.desktopCavaSpacing, maxGap);
            const barW = Math.max(2, (usableW - gap * (count - 1)) / count);
            const drawW = Math.min(10, Math.max(2, barW));
            const xOffset = (barW - drawW) * 0.5;
            const radius = Math.min(drawW * 0.5, 4);

            // Subtle glowing horizon line
            ctx.fillStyle = createHorizontalGradient(ctx, padX, padX + usableW, 0.35 + stateHolder.bassEnergy * 0.25);
            ctx.fillRect(padX, axisY - 0.75, usableW, 1.5);

            for (let i = 0; i < count; i++) {
                const t = count > 1 ? i / (count - 1) : 0.5;
                const x = padX + i * (barW + gap) + xOffset;
                const upH = Math.max(2.5, vals[i] * upMax);
                const downH = Math.max(2, Math.min(downMax, vals[i] * downMax * 0.92));

                if (SettingsService.desktopCavaGlow && vals[i] > 0.05) {
                    ctx.fillStyle = colorAt(t, 0.16 + vals[i] * 0.14);
                    fillRoundedRect(ctx, x - 2, axisY - upH - 2, drawW + 4, upH + 2, radius + 2);
                }

                ctx.fillStyle = colorAt(t, 0.94);
                fillRoundedRect(ctx, x, axisY - upH, drawW, upH, radius);

                ctx.fillStyle = colorAt(t, 0.32);
                fillRoundedRect(ctx, x, axisY + 2, drawW, downH, radius);
            }
        }

        function paintRadial(ctx, w, h, vals) {
            const cx = w * 0.5;
            const cy = h * 0.52;
            const baseR = Math.max(18, Math.min(w, h) * 0.25 + stateHolder.bassEnergy * 6);
            const maxSpan = Math.max(12, Math.min(w, h) * 0.23);
            const n = vals.length;
            const pts = [];

            for (let i = 0; i < n; i++) {
                const angle = (i / n) * Math.PI * 2 - Math.PI * 0.5;
                const r = baseR + vals[i] * maxSpan;
                pts.push({
                    x: cx + Math.cos(angle) * r,
                    y: cy + Math.sin(angle) * r,
                    t: i / n
                });
            }

            // Inner bass-reactive ring
            ctx.beginPath();
            ctx.arc(cx, cy, Math.max(10, baseR - 4), 0, Math.PI * 2);
            ctx.strokeStyle = colorAt(0.5, 0.22 + stateHolder.bassEnergy * 0.35);
            ctx.lineWidth = 1.5;
            ctx.stroke();

            if (pts.length < 3)
                return;

            // Closed smooth polar curve
            function traceClosed() {
                ctx.beginPath();
                const last = pts[pts.length - 1];
                const first = pts[0];
                ctx.moveTo((last.x + first.x) * 0.5, (last.y + first.y) * 0.5);
                for (let i = 0; i < pts.length; i++) {
                    const curr = pts[i];
                    const next = pts[(i + 1) % pts.length];
                    ctx.quadraticCurveTo(curr.x, curr.y, (curr.x + next.x) * 0.5, (curr.y + next.y) * 0.5);
                }
                ctx.closePath();
            }

            traceClosed();
            ctx.fillStyle = colorAt(0.35, 0.16 + stateHolder.bassEnergy * 0.14);
            ctx.fill();

            if (SettingsService.desktopCavaGlow) {
                traceClosed();
                ctx.strokeStyle = colorAt(0.5, 0.25);
                ctx.lineWidth = 8;
                ctx.stroke();
            }

            // Segmented colored perimeter stroke
            for (let i = 0; i < pts.length; i++) {
                const prev = pts[(i - 1 + pts.length) % pts.length];
                const curr = pts[i];
                const next = pts[(i + 1) % pts.length];
                ctx.beginPath();
                ctx.moveTo((prev.x + curr.x) * 0.5, (prev.y + curr.y) * 0.5);
                ctx.quadraticCurveTo(curr.x, curr.y, (curr.x + next.x) * 0.5, (curr.y + next.y) * 0.5);
                ctx.strokeStyle = colorAt(curr.t, 0.95);
                ctx.lineWidth = 2.4;
                ctx.lineCap = "round";
                ctx.stroke();
            }
        }

        onPaint: {
            const ctx = getContext("2d");
            const w = width;
            const h = height;
            ctx.clearRect(0, 0, w, h);

            const vals = stateHolder.smoothed;
            if (!vals || vals.length === 0)
                return;

            const style = SettingsService.desktopCavaStyle;
            if (style === "pixel")
                paintPixelBars(ctx, w, h, vals, stateHolder.peaks);
            else if (style === "bars")
                paintBars(ctx, w, h, vals, stateHolder.peaks);
            else if (style === "mirror")
                paintMirror(ctx, w, h, vals);
            else if (style === "radial")
                paintRadial(ctx, w, h, vals);
            else
                paintWave(ctx, w, h, vals);
        }
    }

    // Subtle floating synced-lyrics pill centered above Desktop CAVA
    Item {
        id: floatingLyricPill

        visible: SettingsService.lyricsEnabled && LyricsService.currentLine !== "" && root.audioLive
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: SettingsService.desktopCavaHeight + SettingsService.desktopCavaBottomMargin + 12
        width: Math.min(parent.width - 64, lyricPillText.implicitWidth + 24)
        height: 28

        Rectangle {
            x: 3
            y: 3
            width: parent.width
            height: parent.height
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            anchors.fill: parent
            radius: Tokens.radiusSm
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineActive

            ThemedText {
                id: lyricPillText

                anchors.centerIn: parent
                width: Math.min(implicitWidth, floatingLyricPill.width - 20)
                text: LyricsService.currentLine
                customSize: 12
                font.bold: true
                color: Tokens.textPrimary
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }
    }
}
