import QtQuick
import qs.Core
import qs.Core.Services

// Reusable Cava audio visualizer bar strip.
Item {
    id: root

    property var cavaData: CavaService.cavaData
    property int barCount: 4
    property real barWidth: Tokens.space3Xs
    property real spacing: 2
    property real maxBarHeight: Tokens.spaceLg
    property real minBarHeight: Tokens.space3Xs + 1
    property real barRadius: Math.max(1, barWidth / 2)
    property color barColor: Tokens.accent
    property bool useGradient: false
    property color barSecondaryColor: Tokens.accentComplementary
    property bool isPlaying: MprisService.isPlaying
    property int animDuration: Tokens.animUltraFast

    function getBandValue(bandIdx) {
        if (!root.cavaData || root.cavaData.length === 0)
            return 0;

        const total = root.cavaData.length;
        if (root.barCount < total) {
            const bucketSize = Math.max(1, Math.floor(total / root.barCount));
            const start = bandIdx * bucketSize;
            const end = (bandIdx === root.barCount - 1) ? total : Math.min(total, start + bucketSize);
            let maxVal = 0;
            let sum = 0;
            for (let i = start; i < end; i++) {
                const v = root.cavaData[i] || 0;
                if (v > maxVal)
                    maxVal = v;
                sum += v;
            }
            const count = end - start;
            const avg = count > 0 ? (sum / count) : 0;
            return Math.round(maxVal * 0.7 + avg * 0.3);
        }

        const maxIdx = Math.max(0, total - 1);
        const sampleIdx = Math.min(maxIdx, Math.floor(bandIdx * maxIdx / Math.max(1, root.barCount - 1)));
        return root.cavaData[sampleIdx] || 0;
    }

    implicitWidth: barRow.implicitWidth
    implicitHeight: maxBarHeight
    width: implicitWidth
    height: implicitHeight

    Row {
        id: barRow

        anchors.centerIn: parent
        spacing: root.spacing
        height: root.maxBarHeight

        Repeater {
            model: root.barCount

            Item {
                required property int index

                width: root.barWidth
                height: root.maxBarHeight

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (parent.height - height) / 2
                    width: root.barWidth
                    height: {
                        if (!root.isPlaying || SystemInfoService.effectivePowerProfile === "power-saver")
                            return root.minBarHeight;

                        const v = root.getBandValue(index);
                        return Math.max(root.minBarHeight, Math.min(root.maxBarHeight, root.minBarHeight + (v / 100) * (root.maxBarHeight - root.minBarHeight)));
                    }
                    radius: root.barRadius
                    color: root.barColor
                    gradient: root.useGradient ? barGrad : null

                    Gradient {
                        id: barGrad
                        GradientStop { position: 0.0; color: root.barColor }
                        GradientStop { position: 1.0; color: root.barSecondaryColor }
                    }

                    Behavior on height {
                        NumberAnimation {
                            duration: root.animDuration
                            easing.type: Easing.OutQuad
                        }
                    }
                }
            }
        }
    }
}
