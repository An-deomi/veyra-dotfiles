import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Core
import qs.Core.Services

Item {
    id: root

    property bool enableShadow: false
    property color color: Theme.bg
    property color borderColor: "transparent"
    property int borderWidth: 0
    property real cornerRadius: Constants.size2Xl
    property int edge: Qt.BottomEdge // Qt.TopEdge, Qt.BottomEdge, Qt.RightEdge, Qt.LeftEdge
    readonly property real rx: cornerRadius
    readonly property real ry: Math.max(0.1, Math.min(cornerRadius, height / 2.1))
    readonly property real w: width
    readonly property real h: height
    readonly property bool softShadowActive: !Tokens.pixelMode
        && root.enableShadow
        && HyprlandService.hyprShadow
        && !DisplayProfileService.gameModeActive
        && (SystemInfoService.effectivePowerProfile !== "power-saver")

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

    function getSmoothPath(w, h, rx, ry, edge) {
        if (w <= 0 || h <= 0)
            return "";

        if (edge === Qt.RightEdge) {
            let pRight = `M 0 0 `;
            pRight += `A ${rx} ${ry} 0 0 1 ${rx} ${ry} `;
            pRight += `L ${rx} ${Math.max(0, h - ry)} `;
            pRight += `A ${rx} ${ry} 0 0 1 0 ${h} `;
            pRight += `L ${Math.max(0, w - rx)} ${h} `;
            pRight += `A ${rx} ${ry} 0 0 0 ${w} ${Math.max(0, h - ry)} `;
            pRight += `L ${w} ${ry} `;
            pRight += `A ${rx} ${ry} 0 0 0 ${Math.max(0, w - rx)} 0 `;
            pRight += `Z`;
            return pRight;
        } else if (edge === Qt.BottomEdge) {
            return `M 0 ${h} ` + `A ${rx} ${ry} 0 0 0 ${rx} ${Math.max(0, h - ry)} ` + `L ${rx} ${ry} ` + `A ${rx} ${ry} 0 0 1 ${2 * rx} 0 ` + `L ${Math.max(2 * rx, w - 2 * rx)} 0 ` + `A ${rx} ${ry} 0 0 1 ${Math.max(rx, w - rx)} ${ry} ` + `L ${Math.max(rx, w - rx)} ${Math.max(0, h - ry)} ` + `A ${rx} ${ry} 0 0 0 ${w} ${h} Z`;
        } else if (edge === Qt.TopEdge) {
            let pTop = `M 0 0 `;
            pTop += `A ${rx} ${ry} 0 0 1 ${rx} ${ry} `;
            pTop += `L ${rx} ${Math.max(0, h - ry)} `;
            pTop += `A ${rx} ${ry} 0 0 0 ${2 * rx} ${h} `;
            pTop += `L ${Math.max(2 * rx, w - 2 * rx)} ${h} `;
            pTop += `A ${rx} ${ry} 0 0 0 ${Math.max(rx, w - rx)} ${Math.max(0, h - ry)} `;
            pTop += `L ${Math.max(rx, w - rx)} ${ry} `;
            pTop += `A ${rx} ${ry} 0 0 1 ${w} 0 Z`;
            return pTop;
        } else if (edge === Qt.LeftEdge) {
            let pLeft = `M ${w} 0 `;
            pLeft += `A ${rx} ${ry} 0 0 0 ${w - rx} ${ry} `;
            pLeft += `L ${w - rx} ${Math.max(0, h - ry)} `;
            pLeft += `A ${rx} ${ry} 0 0 0 ${w} ${h} `;
            pLeft += `L ${rx} ${h} `;
            pLeft += `A ${rx} ${ry} 0 0 1 0 ${Math.max(0, h - ry)} `;
            pLeft += `L 0 ${ry} `;
            pLeft += `A ${rx} ${ry} 0 0 1 ${rx} 0 `;
            pLeft += `Z`;
            return pLeft;
        }
        return "";
    }

    function getPixelFillPath(w, h, rx, ry, edge) {
        let W = Math.round(w);
        let H = Math.round(h);
        if (W <= 0 || H <= 0)
            return "";

        if (edge === Qt.BottomEdge) {
            let wallL = Math.round(Math.min(rx, W / 4));
            let wallR = W - wallL;
            let ryI = Math.round(Math.min(ry, H / 2));
            let sFlare = resolvePixelSteps(Math.min(wallL, ryI), 4);
            let sTop = resolvePixelSteps(Math.min(wallL, ryI, Math.max(0, (wallR - wallL) / 2)), 4);
            let fSpan = sFlare.step * sFlare.steps;
            let p = `M ${wallL - fSpan} ${H} `;
            p += pixelStepCorner(wallL, H, 1, 0, 0, -1, sFlare.step, sFlare.steps);
            p += pixelStepCorner(wallL, 0, 0, -1, 1, 0, sTop.step, sTop.steps);
            p += pixelStepCorner(wallR, 0, 1, 0, 0, 1, sTop.step, sTop.steps);
            p += pixelStepCorner(wallR, H, 0, 1, 1, 0, sFlare.step, sFlare.steps);
            p += `Z`;
            return p;
        } else if (edge === Qt.TopEdge) {
            let wallL = Math.round(Math.min(rx, W / 4));
            let wallR = W - wallL;
            let ryI = Math.round(Math.min(ry, H / 2));
            let sFlare = resolvePixelSteps(Math.min(wallL, ryI), 4);
            let sTop = resolvePixelSteps(Math.min(wallL, ryI, Math.max(0, (wallR - wallL) / 2)), 4);
            let fSpan = sFlare.step * sFlare.steps;
            let p = `M ${wallL - fSpan} 0 `;
            p += pixelStepCorner(wallL, 0, 1, 0, 0, 1, sFlare.step, sFlare.steps);
            p += pixelStepCorner(wallL, H, 0, 1, 1, 0, sTop.step, sTop.steps);
            p += pixelStepCorner(wallR, H, 1, 0, 0, -1, sTop.step, sTop.steps);
            p += pixelStepCorner(wallR, 0, 0, -1, 1, 0, sFlare.step, sFlare.steps);
            p += `Z`;
            return p;
        } else if (edge === Qt.RightEdge || edge === Qt.LeftEdge) {
            let sC = resolvePixelSteps(Math.min(rx, ry, W / 2, H / 2), 4);
            let sp = sC.step * sC.steps;
            let p = `M ${sp} 0 `;
            p += pixelStepCorner(W, 0, 1, 0, 0, 1, sC.step, sC.steps);
            p += pixelStepCorner(W, H, 0, 1, -1, 0, sC.step, sC.steps);
            p += pixelStepCorner(0, H, -1, 0, 0, -1, sC.step, sC.steps);
            p += pixelStepCorner(0, 0, 0, -1, 1, 0, sC.step, sC.steps);
            p += `Z`;
            return p;
        }
        return "";
    }

    function getPixelBorderPath(w, h, rx, ry, edge) {
        let W = Math.round(w);
        let H = Math.round(h);
        if (W <= 2 || H <= 2)
            return "";

        if (edge === Qt.BottomEdge) {
            let wallL = Math.round(Math.min(rx, W / 4));
            let wallR = W - wallL;
            let ryI = Math.round(Math.min(ry, H / 2));
            let sFlare = resolvePixelSteps(Math.min(wallL, ryI), 4);
            let sTop = resolvePixelSteps(Math.min(wallL, ryI, Math.max(0, (wallR - wallL - 2) / 2)), 4);
            let fSpan = sFlare.step * sFlare.steps;

            let p = `M ${wallL - fSpan + 1} ${H} `;
            if (sFlare.steps > 0 && sFlare.step > 0) {
                for (let i = 0; i < sFlare.steps; i++) {
                    const xA = (wallL + 1) - (sFlare.steps - i) * sFlare.step;
                    const yA = (H + 1) - i * sFlare.step;
                    if (i > 0)
                        p += `L ${xA} ${yA} `;
                    p += `L ${xA} ${yA - sFlare.step} `;
                }
                p += `L ${wallL + 1} ${H + 1 - fSpan} `;
            } else {
                p += `L ${wallL + 1} ${H} `;
            }
            p += pixelStepCorner(wallL + 1, 1, 0, -1, 1, 0, sTop.step, sTop.steps);
            p += pixelStepCorner(wallR - 1, 1, 1, 0, 0, 1, sTop.step, sTop.steps);
            if (sFlare.steps > 0 && sFlare.step > 0) {
                for (let i = 0; i < sFlare.steps; i++) {
                    const xA = (wallR - 1) + i * sFlare.step;
                    const yA = (H + 1) - (sFlare.steps - i) * sFlare.step;
                    p += `L ${xA} ${yA} L ${xA + sFlare.step} ${yA} `;
                }
                p += `L ${wallR + fSpan - 1} ${H}`;
            } else {
                p += `L ${wallR - 1} ${H}`;
            }
            return p;
        } else if (edge === Qt.TopEdge) {
            let wallL = Math.round(Math.min(rx, W / 4));
            let wallR = W - wallL;
            let ryI = Math.round(Math.min(ry, H / 2));
            let sFlare = resolvePixelSteps(Math.min(wallL, ryI), 4);
            let sTop = resolvePixelSteps(Math.min(wallL, ryI, Math.max(0, (wallR - wallL - 2) / 2)), 4);
            let fSpan = sFlare.step * sFlare.steps;

            let p = `M ${wallL - fSpan + 1} 0 `;
            if (sFlare.steps > 0 && sFlare.step > 0) {
                for (let i = 0; i < sFlare.steps; i++) {
                    const xA = (wallL + 1) - (sFlare.steps - i) * sFlare.step;
                    const yA = -1 + i * sFlare.step;
                    if (i > 0)
                        p += `L ${xA} ${yA} `;
                    p += `L ${xA} ${yA + sFlare.step} `;
                }
                p += `L ${wallL + 1} ${fSpan - 1} `;
            } else {
                p += `L ${wallL + 1} 0 `;
            }
            p += pixelStepCorner(wallL + 1, H - 1, 0, 1, 1, 0, sTop.step, sTop.steps);
            p += pixelStepCorner(wallR - 1, H - 1, 1, 0, 0, -1, sTop.step, sTop.steps);
            if (sFlare.steps > 0 && sFlare.step > 0) {
                for (let i = 0; i < sFlare.steps; i++) {
                    const xA = (wallR - 1) + i * sFlare.step;
                    const yA = -1 + (sFlare.steps - i) * sFlare.step;
                    p += `L ${xA} ${yA} L ${xA + sFlare.step} ${yA} `;
                }
                p += `L ${wallR + fSpan - 1} 0`;
            } else {
                p += `L ${wallR - 1} 0`;
            }
            return p;
        } else if (edge === Qt.RightEdge || edge === Qt.LeftEdge) {
            let sC = resolvePixelSteps(Math.min(rx, ry, (W - 2) / 2, (H - 2) / 2), 4);
            let sp = sC.step * sC.steps;
            let p = `M ${1 + sp} 1 `;
            p += pixelStepCorner(W - 1, 1, 1, 0, 0, 1, sC.step, sC.steps);
            p += pixelStepCorner(W - 1, H - 1, 0, 1, -1, 0, sC.step, sC.steps);
            p += pixelStepCorner(1, H - 1, -1, 0, 0, -1, sC.step, sC.steps);
            p += pixelStepCorner(1, 1, 0, -1, 1, 0, sC.step, sC.steps);
            p += `Z`;
            return p;
        }
        return "";
    }

    Shape {
        anchors.fill: parent
        antialiasing: !Tokens.pixelMode
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: root.softShadowActive
        layer.smooth: !Tokens.pixelMode

        ShapePath {
            strokeWidth: Tokens.pixelMode ? 0 : root.borderWidth
            strokeColor: Tokens.pixelMode ? "transparent" : root.borderColor
            fillColor: root.color

            PathSvg {
                path: Tokens.pixelMode
                    ? root.getPixelFillPath(root.w, root.h, root.rx, root.ry, root.edge)
                    : root.getSmoothPath(root.w, root.h, root.rx, root.ry, root.edge)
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
        anchors.fill: parent
        visible: Tokens.pixelMode
        antialiasing: false
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: root.borderWidth > 0 ? root.borderWidth : 2
            strokeColor: (root.borderWidth > 0 && root.borderColor.a > 0.01) ? root.borderColor : Theme.accent
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin

            PathSvg {
                path: Tokens.pixelMode ? root.getPixelBorderPath(root.w, root.h, root.rx, root.ry, root.edge) : ""
            }
        }
    }

}
