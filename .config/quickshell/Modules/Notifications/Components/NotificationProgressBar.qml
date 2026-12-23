import QtQuick
import qs.Core
import qs.Core.Components

Rectangle {
    id: progressTrack

    property var notifData

    height: 5
    radius: Tokens.radiusPill
    color: Tokens.surface1
    visible: notifData && notifData.summary !== "Volume" && notifData.summary !== "Brightness" && notifData.summary !== "Microphone"

    Rectangle {
        id: progressBar

        height: parent.height
        radius: Tokens.radiusPill
        color: Tokens.accent
        // Notification progress arrives from untrusted IPC and can be NaN or
        // out of range; NaN would otherwise propagate into the width.
        width: {
            if (!notifData)
                return 0;

            const value = Number(notifData.progress);
            return parent.width * (Number.isFinite(value) ? Math.max(0, Math.min(1, value)) : 0);
        }

        Behavior on width {
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutQuad
            }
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
