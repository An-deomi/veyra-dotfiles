import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool enableShadow: true
    property color color: Theme.bg
    property color borderColor: "transparent"
    property real borderWidth: 0
    property bool useGradientBorder: false
    property real borderAngle: 0.785398
    property real flareWidth: Constants.sizeLg + 2
    property real flareHeight: Constants.sizeLg
    property real bottomRadius: Constants.sizeLg
    property real centerBottomRadius: bottomRadius
    property real topBezel: Constants.sizeXs
    property real baseHeight: 44
    property real leftW: 0
    property real centerX: 0
    property real centerW: 0
    property real rightW: 0
    property real centerHeight: height
    property real borderInsetX: 0

    readonly property bool ecoVisualsMax: SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool softShadowActive: !Tokens.pixelMode
        && root.enableShadow
        && HyprlandService.hyprShadow
        && !DisplayProfileService.gameModeActive
        && (SystemInfoService.effectivePowerProfile !== "power-saver")
        && root.opacity > 0.001
    readonly property bool pixelShadowActive: Tokens.pixelMode
        && root.enableShadow
        && HyprlandService.hyprShadow
        && !DisplayProfileService.gameModeActive
        && (SystemInfoService.effectivePowerProfile !== "power-saver")
        && root.opacity > 0.001
    readonly property bool spinBorderActive: root.visible
        && !Tokens.pixelMode
        && root.useGradientBorder
        && root.borderWidth > 0
        && SettingsService.hyprAnimBorderSpin
        && HyprlandService.enableAnimations
        && !DisplayProfileService.gameModeActive
        && !HyprlandService.isTrueFullscreen
        && !AppState.screenLocked
        && !SystemInfoService.ecoVisualsActive
        && (SystemInfoService.effectivePowerProfile !== "power-saver")

    Timer {
        id: borderSpinTimer

        interval: 150
        repeat: true
        running: root.spinBorderActive
        onTriggered: {
            const periodMs = Math.max(1500, SettingsService.hyprAnimBorderSpeed * 90);
            const step = (Math.PI * 2) * (150 / periodMs);
            root.borderAngle = (root.borderAngle + step) % (Math.PI * 2);
        }
    }

    function resolvePixelSteps(avail, maxStep) {
        const r = Math.floor(Math.max(0, avail));
        if (r < 2)
            return { step: 0, steps: 0 };
        if (r >= maxStep * 2)
            return { step: maxStep, steps: 2 };
        if (r >= 4)
            return { step: Math.floor(r / 2), steps: 2 };
        return { step: r, steps: 1 };
    }

    // Self-dual orthogonal staircase around 90-degree corner (cx, cy),
    // entering along unit vector (ax, ay) and exiting along unit vector (bx, by).
    function pixelStepCorner(cx, cy, ax, ay, bx, by, step, steps) {
        if (steps <= 0 || step <= 0)
            return `L ${cx} ${cy} `;
        let p = "";
        for (let i = 0; i < steps; i++) {
            const xA = cx - (steps - i) * ax * step + i * bx * step;
            const yA = cy - (steps - i) * ay * step + i * by * step;
            const xB = xA + bx * step;
            const yB = yA + by * step;
            p += `L ${xA} ${yA} L ${xB} ${yB} `;
        }
        p += `L ${cx + steps * bx * step} ${cy + steps * by * step} `;
        return p;
    }

    function getInnerContour(w, h, lW, cX, cW, rW, tb, fw, fh, br, cH, baseH, cbr, pixelMode, endXOverride) {
        if (w <= 0 || h <= 0)
            return "";

        let bh = baseH > 0 ? baseH : h;
        let centerR = (cbr !== undefined && cbr > 0) ? cbr : br;
        let sideSpan = Math.max(0, bh - tb);
        let sideScale = (br + fh > sideSpan && (br + fh) > 0) ? (sideSpan / (br + fh)) : 1;
        let sBr = br * sideScale;
        let sFh = fh * sideScale;

        let centerSpan = Math.max(0, cH - tb);
        let centerScale = (centerR + fh > centerSpan && (centerR + fh) > 0) ? (centerSpan / (centerR + fh)) : 1;
        let cBr = centerR * centerScale;
        let cFh = fh * centerScale;

        let rX = w - rW;

        if (pixelMode) {
            let W = Math.round(w);
            let bhI = Math.round(bh);
            let tbI = Math.round(tb);
            let cHI = Math.round(cH);
            let lWall = Math.round(lW - fw);
            let cLeftWall = Math.round(cX + fw);
            let cRightWall = Math.round(cX + cW - fw);
            let rWall = Math.round(rX + fw);

            let bridge1Half = Math.max(0, (cLeftWall - lWall) / 2);
            let bridge2Half = Math.max(0, (rWall - cRightWall) / 2);
            let centerHalf = Math.max(0, (cRightWall - cLeftWall) / 2);

            let sLBot = resolvePixelSteps(Math.min(sBr, Math.max(0, lWall)), 4);
            let sLTop = resolvePixelSteps(Math.min(sFh, fw, bridge1Half), 4);
            let sCLTop = resolvePixelSteps(Math.min(cFh, fw, bridge1Half), 4);
            let sCBot = resolvePixelSteps(Math.min(cBr, centerHalf), 4);
            let sCRTop = resolvePixelSteps(Math.min(cFh, fw, bridge2Half), 4);
            let sRTop = resolvePixelSteps(Math.min(sFh, fw, bridge2Half), 4);
            let sRBot = resolvePixelSteps(Math.min(sBr, Math.max(0, W - rWall)), 4);

            let endX = (endXOverride !== undefined) ? endXOverride : W;
            let p = pixelStepCorner(lWall, bhI, 1, 0, 0, -1, sLBot.step, sLBot.steps);
            p += pixelStepCorner(lWall, tbI, 0, -1, 1, 0, sLTop.step, sLTop.steps);
            p += pixelStepCorner(cLeftWall, tbI, 1, 0, 0, 1, sCLTop.step, sCLTop.steps);
            p += pixelStepCorner(cLeftWall, cHI, 0, 1, 1, 0, sCBot.step, sCBot.steps);
            p += pixelStepCorner(cRightWall, cHI, 1, 0, 0, -1, sCBot.step, sCBot.steps);
            p += pixelStepCorner(cRightWall, tbI, 0, -1, 1, 0, sCRTop.step, sCRTop.steps);
            p += pixelStepCorner(rWall, tbI, 1, 0, 0, 1, sRTop.step, sRTop.steps);
            p += pixelStepCorner(rWall, bhI, 0, 1, 1, 0, sRBot.step, sRBot.steps);
            p += `L ${endX} ${bhI} `;
            return p;
        }

        let p = `L ${lW - fw - sBr} ${bh} `;
        p += `C ${lW - fw - sBr * 0.45} ${bh}, ${lW - fw} ${bh - sBr * 0.45}, ${lW - fw} ${bh - sBr} `;
        if (bh - sBr > sFh + tb + 0.01)
            p += `L ${lW - fw} ${sFh + tb} `;

        p += `C ${lW - fw} ${sFh * 0.45 + tb}, ${lW - fw * 0.55} ${tb}, ${lW} ${tb} `;
        // 2. Bridge 1
        p += `L ${cX} ${tb} `;
        // 3. Flare into center notch
        p += `C ${cX + fw * 0.55} ${tb}, ${cX + fw} ${cFh * 0.45 + tb}, ${cX + fw} ${cFh + tb} `;
        if (cH - cBr > cFh + tb + 0.01)
            p += `L ${cX + fw} ${cH - cBr} `;

        p += `C ${cX + fw} ${cH - cBr * 0.45}, ${cX + fw + cBr * 0.45} ${cH}, ${cX + fw + cBr} ${cH} `;
        // 4. Center notch bottom
        p += `L ${cX + cW - fw - cBr} ${cH} `;
        p += `C ${cX + cW - fw - cBr * 0.45} ${cH}, ${cX + cW - fw} ${cH - cBr * 0.45}, ${cX + cW - fw} ${cH - cBr} `;
        if (cH - cBr > cFh + tb + 0.01)
            p += `L ${cX + cW - fw} ${cFh + tb} `;

        p += `C ${cX + cW - fw} ${cFh * 0.45 + tb}, ${cX + cW - fw * 0.55} ${tb}, ${cX + cW} ${tb} `;
        // 5. Bridge 2
        p += `L ${rX} ${tb} `;
        // 6. Flare into right notch
        p += `C ${rX + fw * 0.55} ${tb}, ${rX + fw} ${sFh * 0.45 + tb}, ${rX + fw} ${sFh + tb} `;
        if (bh - sBr > sFh + tb + 0.01)
            p += `L ${rX + fw} ${bh - sBr} `;

        p += `C ${rX + fw} ${bh - sBr * 0.45}, ${rX + fw + sBr * 0.45} ${bh}, ${rX + fw + sBr} ${bh} `;
        p += `L ${w} ${bh} `;
        return p;
    }

    function getPath(w, h, lW, cX, cW, rW, tb, fw, fh, br, cH, baseH, cbr, pixelMode) {
        if (w <= 0 || h <= 0)
            return "";

        let bh = baseH > 0 ? baseH : h;
        let W = pixelMode ? Math.round(w) : w;
        let bhOut = pixelMode ? Math.round(bh) : bh;
        let contour = getInnerContour(w, h, lW, cX, cW, rW, tb, fw, fh, br, cH, baseH, cbr, pixelMode);
        return `M 0 0 L 0 ${bhOut} ` + contour + `L ${W} 0 Z`;
    }

    function getBorderPath(w, h, lW, cX, cW, rW, tb, fw, fh, br, cH, baseH, cbr, pixelMode, insetX) {
        if (w <= 0 || h <= 0)
            return "";

        let bh = baseH > 0 ? baseH : h;
        if (!pixelMode) {
            let contour = getInnerContour(w, h, lW, cX, cW, rW, tb, fw, fh, br, cH, baseH, cbr, false);
            return `M 0 ${bh} ` + contour;
        }

        let W = Math.round(w);
        let bhI = Math.round(bh);
        let sideSpan = Math.max(0, bh - tb);
        let sideScale = (br + fh > sideSpan && (br + fh) > 0) ? (sideSpan / (br + fh)) : 1;
        let sBr = br * sideScale;
        let lWall = Math.round(lW - fw);
        let rWall = Math.round((w - rW) + fw);
        let sLBot = resolvePixelSteps(Math.min(sBr, Math.max(0, lWall)), 4);
        let sRBot = resolvePixelSteps(Math.min(sBr, Math.max(0, W - rWall)), 4);
        let sLBotSpan = sLBot.step * sLBot.steps;
        let sRBotSpan = sRBot.step * sRBot.steps;

        let ins = Math.round(Math.max(0, insetX || 0));
        let startX = Math.min(ins, Math.max(0, lWall - sLBotSpan));
        let endX = Math.max(W - ins, Math.min(W, rWall + sRBotSpan));
        let contour = getInnerContour(w, h, lW, cX, cW, rW, tb, fw, fh, br, cH, baseH, cbr, true, endX);
        return `M ${startX} ${bhI} ` + contour;
    }

    // Crisp hard pixel offset shadow in pixel mode (zero blur)
    Loader {
        id: pixelShadowLoader

        anchors.fill: parent
        active: root.pixelShadowActive

        sourceComponent: Component {
            Shape {
                x: 0
                y: 3
                width: root.width
                height: root.height
                antialiasing: false
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: Tokens.hardShadowColor

                    PathSvg {
                        path: root.getPath(root.width, root.height, root.leftW, root.centerX, root.centerW, root.rightW, root.topBezel, root.flareWidth, root.flareHeight, root.bottomRadius, root.centerHeight, root.baseHeight, root.centerBottomRadius, true)
                    }
                }
            }
        }
    }

    Shape {
        id: visibleShape

        anchors.fill: parent
        antialiasing: !Tokens.pixelMode
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: root.softShadowActive
        layer.smooth: !Tokens.pixelMode

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.color

            PathSvg {
                path: root.getPath(root.width, root.height, root.leftW, root.centerX, root.centerW, root.rightW, root.topBezel, root.flareWidth, root.flareHeight, root.bottomRadius, root.centerHeight, root.baseHeight, root.centerBottomRadius, Tokens.pixelMode)
            }

        }

        layer.effect: MultiEffect {
            shadowEnabled: root.softShadowActive
            shadowColor: Qt.rgba(Theme.shadow.r, Theme.shadow.g, Theme.shadow.b, Theme.isDark ? 1 : Math.min(1, Theme.shadow.a * 1.6))
            blurMax: HyprlandService.hyprShadowRange
            shadowBlur: 1
            shadowVerticalOffset: 0
            shadowHorizontalOffset: 0
        }

    }

    Shape {
        id: borderShape

        readonly property real cx: width / 2
        readonly property real cy: height / 2
        readonly property real dx: Math.cos(root.borderAngle) * cx
        readonly property real dy: Math.sin(root.borderAngle) * cy
        readonly property LinearGradient borderGrad: LinearGradient {
            x1: borderShape.cx - borderShape.dx
            y1: borderShape.cy - borderShape.dy
            x2: borderShape.cx + borderShape.dx
            y2: borderShape.cy + borderShape.dy

            GradientStop {
                position: 0.0
                color: Theme.accent
            }

            GradientStop {
                position: 1.0
                color: Theme.accentComplementary
            }
        }

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: parent.height + 6
        visible: Tokens.pixelMode || root.borderWidth > 0
        antialiasing: !Tokens.pixelMode
        layer.smooth: !Tokens.pixelMode
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: Tokens.pixelMode ? 2 : root.borderWidth
            strokeColor: Tokens.pixelMode ? Theme.accent : root.borderColor
            strokeGradient: (!Tokens.pixelMode && root.useGradientBorder) ? borderShape.borderGrad : null
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: Tokens.pixelMode ? ShapePath.MiterJoin : ShapePath.RoundJoin

            PathSvg {
                path: root.getBorderPath(root.width, root.height, root.leftW, root.centerX, root.centerW, root.rightW, root.topBezel, root.flareWidth, root.flareHeight, root.bottomRadius, root.centerHeight, root.baseHeight, root.centerBottomRadius, Tokens.pixelMode, root.borderInsetX)
            }
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animNormal
        }

    }

}
