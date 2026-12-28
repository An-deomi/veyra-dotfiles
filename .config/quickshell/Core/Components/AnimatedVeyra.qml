import QtQuick
import QtQuick.Effects
import qs.Core
import qs.Core.Services

Item {
    id: root

    property int iconSize: Constants.size3Xl
    property color iconColor: Theme.accent
    readonly property int scaledIconSize: Math.round(iconSize * SettingsService.fontScale)
    property bool enableIntroAnim: true
    property bool enableIntervalAnim: true
    property bool hovered: false

    readonly property color themeOpaqueBg: Theme.opaqueBg
    readonly property color inkColor: {
        var bg = root.themeOpaqueBg;
        var luma = bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114;
        return luma < 0.30 ? Qt.darker(bg, 1.8) : "#141820";
    }
    readonly property bool isHovered: root.hovered || hoverHandler.hovered
    readonly property bool animationsAllowed: root.visible
        && HyprlandService.enableAnimations
        && root.enableIntervalAnim
        && !DisplayProfileService.gameModeActive
        && !AppState.screenLocked
        && (SystemInfoService.effectivePowerProfile !== "power-saver")
        && !(SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max")

    property string idlePose: "idle"
    property int gestureStep: 0
    readonly property string currentPose: root.animationsAllowed ? (root.isHovered ? "hover" : root.idlePose) : "idle"

    width: scaledIconSize
    height: scaledIconSize
    implicitWidth: scaledIconSize
    implicitHeight: scaledIconSize
    layer.enabled: HyprlandService.hyprShadow && !DisplayProfileService.gameModeActive && (SystemInfoService.effectivePowerProfile !== "power-saver")
    layer.smooth: false

    function repaintSprite() {
        if (renCanvas.available)
            renCanvas.requestPaint();
    }

    onCurrentPoseChanged: root.repaintSprite()
    onIconColorChanged: root.repaintSprite()
    onInkColorChanged: root.repaintSprite()
    onScaledIconSizeChanged: root.repaintSprite()
    onAnimationsAllowedChanged: {
        if (!root.animationsAllowed) {
            gestureResetTimer.stop();
            root.idlePose = "idle";
        }
    }

    HoverHandler {
        id: hoverHandler

        enabled: root.visible
    }

    Canvas {
        id: renCanvas

        anchors.fill: parent
        antialiasing: false
        smooth: false
        transformOrigin: Item.Center

        function cssColor(c) {
            var r = Math.max(0, Math.min(255, Math.round(c.r * 255)));
            var g = Math.max(0, Math.min(255, Math.round(c.g * 255)));
            var b = Math.max(0, Math.min(255, Math.round(c.b * 255)));
            var a = Math.max(0, Math.min(1, c.a));
            return "rgba(" + r + "," + g + "," + b + "," + a + ")";
        }

        function rowsForPose(pose) {
            if (pose === "blink") {
                return [
                    "................",
                    ".oo..........oo.",
                    ".oddo......oddo.",
                    ".odwho....owhdo.",
                    ".obwhboooobhwbo.",
                    ".obwhbhhhhbhwbo.",
                    "..obbbbbbbbbbo..",
                    "..obbhbbbbhbbo..",
                    "..obbbbbbbbbbo..",
                    ".obbbbbbbbbbbbo.",
                    ".obkkkbbbbkkkbo.",
                    "owwwwbbkkbbwwwwo",
                    ".owwwwwwwwwwwwo.",
                    "..owwwmddmwwwo..",
                    "...omwwwwwwmo...",
                    "....oooooooo...."
                ];
            }
            if (pose === "twitch") {
                return [
                    "................",
                    ".oo.............",
                    ".oddo........oo.",
                    ".odwho.....ooddo",
                    ".obwhbooooowhdo.",
                    ".obwhbhhhhbhwbo.",
                    "..obbbbbbbbbbo..",
                    "..obbhbbbbhbbo..",
                    "..obwkbbbbwkbo..",
                    ".obbkkbbbbkkbbo.",
                    ".obbkebbbbkebbo.",
                    "owwwwbbkkbbwwwwo",
                    ".owwwwwwwwwwwwo.",
                    "..owwwmddmwwwo..",
                    "...omwwwwwwmo...",
                    "....oooooooo...."
                ];
            }
            if (pose === "hover") {
                return [
                    ".oo..........oo.",
                    ".oddo......oddo.",
                    ".odwho....owhdo.",
                    ".obwhboooobhwbo.",
                    ".obwhbhhhhbhwbo.",
                    "..obbbbbbbbbbo..",
                    "..obbhbbbbhbbo.w",
                    "..obbbbbbbbbbo..",
                    ".obbkbbbbbbkbbo.",
                    ".obkbkbbbbkbkbo.",
                    "owwwwbbkkbbwwwwo",
                    ".owwwwwwwwwwwwo.",
                    "..owwwmddmwwwo..",
                    "...omwwwwwwmo...",
                    "....oooooooo....",
                    "................"
                ];
            }
            return [
                "................",
                ".oo..........oo.",
                ".oddo......oddo.",
                ".odwho....owhdo.",
                ".obwhboooobhwbo.",
                ".obwhbhhhhbhwbo.",
                "..obbbbbbbbbbo..",
                "..obbhbbbbhbbo..",
                "..obwkbbbbwkbo..",
                ".obbkkbbbbkkbbo.",
                ".obbkebbbbkebbo.",
                "owwwwbbkkbbwwwwo",
                ".owwwwwwwwwwwwo.",
                "..owwwmddmwwwo..",
                "...omwwwwwwmo...",
                "....oooooooo...."
            ];
        }

        onAvailableChanged: {
            if (renCanvas.available)
                renCanvas.requestPaint();
        }

        onPaint: {
            var w = Math.floor(renCanvas.width);
            var h = Math.floor(renCanvas.height);
            if (w <= 0 || h <= 0)
                return;

            var ctx = getContext("2d");
            ctx.imageSmoothingEnabled = false;
            ctx.clearRect(0, 0, renCanvas.width, renCanvas.height);

            var base = root.iconColor;
            var palette = {
                "o": renCanvas.cssColor(root.inkColor),
                "k": "#10141C",
                "b": renCanvas.cssColor(base),
                "h": renCanvas.cssColor(Qt.lighter(base, 1.35)),
                "d": renCanvas.cssColor(Qt.darker(base, 1.45)),
                "e": renCanvas.cssColor(Qt.lighter(base, 1.25)),
                "w": "#F4F7FA",
                "m": renCanvas.cssColor(Qt.rgba(
                    0.957 * 0.78 + base.r * 0.22,
                    0.969 * 0.78 + base.g * 0.22,
                    0.980 * 0.78 + base.b * 0.22,
                    1.0
                ))
            };

            var xs = new Array(17);
            var ys = new Array(17);
            var i;
            var r;
            var row;
            var y0;
            var cellH;
            var c;
            var ch;
            var runEnd;
            var col;
            var x0;
            var spanW;
            for (i = 0; i <= 8; i++) {
                xs[i] = Math.round(i * w / 16);
                ys[i] = Math.round(i * h / 16);
            }
            for (i = 9; i <= 16; i++) {
                xs[i] = w - xs[16 - i];
                ys[i] = h - ys[16 - i];
            }

            var rows = renCanvas.rowsForPose(root.currentPose);
            for (r = 0; r < 16; r++) {
                row = rows[r];
                y0 = ys[r];
                cellH = ys[r + 1] - y0;
                if (cellH <= 0)
                    continue;

                c = 0;
                while (c < 16) {
                    ch = row.charAt(c);
                    runEnd = c + 1;
                    while (runEnd < 16 && row.charAt(runEnd) === ch)
                        runEnd++;

                    if (ch !== ".") {
                        col = palette[ch];
                        x0 = xs[c];
                        spanW = xs[runEnd] - x0;
                        if (col && spanW > 0) {
                            ctx.fillStyle = col;
                            ctx.fillRect(x0, y0, spanW, cellH);
                        }
                    }
                    c = runEnd;
                }
            }
        }
    }

    SequentialAnimation {
        id: introAnim

        running: HyprlandService.enableAnimations
            && root.enableIntroAnim
            && !DisplayProfileService.gameModeActive
            && !AppState.screenLocked
            && (SystemInfoService.effectivePowerProfile !== "power-saver")

        PropertyAction {
            target: renCanvas
            property: "scale"
            value: 0.75
        }

        NumberAnimation {
            target: renCanvas
            property: "scale"
            from: 0.75
            to: 1.0
            duration: Constants.animNormal
            easing.type: Easing.OutBack
            easing.overshoot: 1.3
        }
    }

    Timer {
        id: gestureScheduleTimer

        interval: 5800
        repeat: false
        running: root.animationsAllowed
            && !root.isHovered
            && !gestureResetTimer.running
            && !introAnim.running
        onTriggered: {
            var schedule = [
                { pose: "blink", hold: 130, next: 6200 },
                { pose: "blink", hold: 130, next: 3100 },
                { pose: "twitch", hold: 180, next: 6000 },
                { pose: "blink", hold: 130, next: 5600 },
                { pose: "twitch", hold: 180, next: 5900 }
            ];
            var step = schedule[root.gestureStep % schedule.length];
            root.gestureStep = (root.gestureStep + 1) % schedule.length;
            root.idlePose = step.pose;
            gestureScheduleTimer.interval = step.next;
            gestureResetTimer.interval = step.hold;
            gestureResetTimer.restart();
        }
    }

    Timer {
        id: gestureResetTimer

        interval: 130
        repeat: false
        onTriggered: root.idlePose = "idle"
    }

    layer.effect: MultiEffect {
        id: shadowEffect

        autoPaddingEnabled: true
        shadowEnabled: true
        shadowColor: root.iconColor
        shadowBlur: 0.35
        shadowOpacity: 0.55
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
    }
}
