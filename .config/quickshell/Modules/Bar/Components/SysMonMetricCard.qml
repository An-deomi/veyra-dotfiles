import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    property string label: ""
    property string iconName: "pixel-cpu"
    property string valueText: "–"
    property string detailText: ""
    property real fraction: 0
    property var history: []

    implicitWidth: 164
    implicitHeight: Tokens.pixelMode ? 122 : 119

    onHistoryChanged: trend.requestPaint()

    function safeFraction() {
        const value = Number(root.fraction);
        return isFinite(value) ? Math.max(0, Math.min(1, value)) : 0;
    }

    // Hard-offset Neo-Cartoon shadow
    Rectangle {
        x: 0
        y: 3
        width: parent.width
        height: Math.max(0, parent.height - 3)
        radius: Tokens.radiusMd
        color: Tokens.hardShadowColor
    }

    Rectangle {
        x: 0
        y: 0
        width: parent.width
        height: Math.max(0, parent.height - 3)
        radius: Tokens.radiusMd
        color: Tokens.surface1
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineSubtle

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 5

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                SvgIcon {
                    icon: root.iconName
                    iconSize: 14
                    iconColor: Tokens.accent
                    flat: true
                    Layout.alignment: Qt.AlignVCenter
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: root.label
                    customSize: 10
                    color: Tokens.textMuted
                    font.bold: true
                    elide: Text.ElideRight
                }
            }

            ThemedText {
                Layout.fillWidth: true
                text: root.valueText
                customSize: 17
                font.bold: true
                color: Tokens.textPrimary
                elide: Text.ElideRight
            }

            ThemedText {
                Layout.fillWidth: true
                text: root.detailText
                customSize: 9
                color: Tokens.textMuted
                elide: Text.ElideRight
            }

            PixelSegmentedBar {
                visible: Tokens.pixelMode
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 11
                from: 0
                to: 1
                value: root.safeFraction()
                segments: 10
                accentColor: Tokens.accent
            }

            Rectangle {
                visible: !Tokens.pixelMode
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 8
                radius: Tokens.radiusPill
                color: Tokens.surface2
                clip: true

                Rectangle {
                    width: parent.width * root.safeFraction()
                    height: parent.height
                    radius: parent.radius
                    color: Tokens.accent

                    Behavior on width {
                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                    }
                }

                Rectangle {
                    z: 2
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle
                }
            }

            Canvas {
                id: trend
                Layout.fillWidth: true
                Layout.preferredHeight: 13
                antialiasing: true

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const values = root.history || [];
                    if (values.length < 2)
                        return;
                    ctx.beginPath();
                    ctx.lineWidth = 1.6;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.strokeStyle = Tokens.accent.toString();
                    for (let i = 0; i < values.length; i++) {
                        const x = 1 + (width - 2) * i / (values.length - 1);
                        const v = Math.max(0, Math.min(1, Number(values[i]) || 0));
                        const y = height - 1 - v * (height - 2);
                        if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                    }
                    ctx.stroke();
                }

                Component.onCompleted: requestPaint()
            }
        }
    }
}
