import QtQuick
import qs.Core
import qs.Core.Components

Rectangle {
    id: levelBarTrack

    property var notifData

    height: 10
    radius: height / 2
    color: Tokens.surface1
    visible: notifData && (notifData.summary === "Volume" || notifData.summary === "Brightness" || notifData.summary === "Microphone")

    Rectangle {
        id: levelBar

        height: parent.height
        radius: parent.radius
        color: Tokens.accent
        width: {
            if (!notifData)
                return 0;

            let val = parseInt(notifData.body);
            if (isNaN(val))
                val = 0;

            return parent.width * (Math.min(100, Math.max(0, val)) / 100);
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
