import QtQuick
import qs.Core

// RPG-style segmented pixel progress bar for volume, brightness, battery, and OSDs.
Item {
    id: root

    property real value: 0
    property real from: 0
    property real to: 100
    property int segments: 12
    property color accentColor: Theme.accent
    property bool enabled: true

    readonly property real ratio: root.to > root.from
        ? Math.max(0, Math.min(1, (root.value - root.from) / (root.to - root.from)))
        : 0
    readonly property int activeCount: {
        if (ratio <= 0.001)
            return 0;
        return Math.max(1, Math.min(root.segments, Math.round(ratio * root.segments)));
    }

    implicitHeight: 14

    Rectangle {
        anchors.fill: parent
        radius: 0
        color: Tokens.surface0
        border.width: 2
        border.color: root.enabled ? Tokens.outlineStrong : Tokens.outlineSubtle

        Row {
            id: segRow

            anchors.fill: parent
            anchors.margins: 3
            spacing: 2

            Repeater {
                model: root.segments

                delegate: Rectangle {
                    required property int index
                    readonly property bool lit: index < root.activeCount
                    readonly property color baseColor: root.enabled ? root.accentColor : Tokens.textMuted

                    width: Math.max(2, Math.floor((segRow.width - Math.max(0, root.segments - 1) * segRow.spacing) / root.segments))
                    height: segRow.height
                    radius: 0
                    color: lit ? baseColor : Tokens.surface2

                    Rectangle {
                        visible: lit
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 2
                        color: Qt.lighter(baseColor, 1.25)
                    }
                }
            }
        }
    }
}
