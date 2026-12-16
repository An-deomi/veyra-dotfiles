import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Core.Components

Item {
    id: root

    property var notifData
    property int iconSize: Constants.size3Xl
    property color iconColor: Tokens.accent
    property color bgColor: Tokens.surface1
    property bool primaryImageFailed: false
    readonly property string primaryImageSource: (notifData && notifData.image && !primaryImageFailed) ? String(notifData.image) : ""
    readonly property string fallbackAppIconSource: {
        if (!notifData || !notifData.appIcon || notifData.appIcon === "")
            return "";
        if (notifData.appIcon.startsWith("file://"))
            return notifData.appIcon;
        if (notifData.appIcon.startsWith("/"))
            return "file://" + notifData.appIcon;
        return "image://icon/" + notifData.appIcon;
    }
    readonly property string resolvedImageSource: primaryImageSource !== "" ? primaryImageSource : fallbackAppIconSource
    property bool hasAppIcon: resolvedImageSource !== "" && appImage.status !== Image.Error
    property bool isUrgencyIcon: !hasAppIcon
    readonly property string osdPixelIcon: {
        if (!notifData || root.hasAppIcon)
            return "";
        const sum = String(notifData.summary || "");
        const body = String(notifData.body || "");
        const muted = body === "Muted" || parseInt(body, 10) === 0;
        if (sum === "Volume")
            return muted ? "pixel-volume-off" : "pixel-volume";
        if (sum === "Brightness")
            return "pixel-sun";
        if (sum === "Microphone")
            return muted ? "pixel-mic-off" : "pixel-mic";
        return "";
    }

    onNotifDataChanged: primaryImageFailed = false

    Connections {
        target: root.notifData ? root.notifData : null
        ignoreUnknownSignals: true
        function onImageChanged() {
            root.primaryImageFailed = false;
        }
    }

    readonly property bool isCriticalUrgency: Boolean(notifData && notifData.urgency === 2)

    function getUrgencyIcon() {
        return isCriticalUrgency ? "pixel-warning" : "pixel-info";
    }

    // Pixel-art OSD badge when Volume/Brightness/Microphone notification has no app icon
    Rectangle {
        anchors.fill: parent
        visible: !root.hasAppIcon && root.osdPixelIcon !== ""
        radius: Tokens.radiusSm
        color: Tokens.surfaceAccentWarm
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineActive

        SvgIcon {
            anchors.centerIn: parent
            icon: root.osdPixelIcon
            crisp: true
            iconSize: Math.max(14, Math.min(20, Math.round(parent.width * 0.65)))
            iconColor: Tokens.accent
            flat: true
        }
    }

    // Neo-Cartoon urgency/info fallback badge
    Rectangle {
        anchors.fill: parent
        visible: !root.hasAppIcon && root.osdPixelIcon === ""
        radius: Tokens.radiusSm
        color: root.isCriticalUrgency ? Tokens.dangerTint : Tokens.surfaceAccentWarm
        border.width: Tokens.outlineWidth
        border.color: root.isCriticalUrgency ? Tokens.danger : Tokens.outlineActive

        SvgIcon {
            anchors.centerIn: parent
            icon: (!root.hasAppIcon && root.osdPixelIcon === "") ? getUrgencyIcon() : ""
            crisp: true
            iconSize: Math.max(12, Math.min(18, Math.round(parent.width * 0.62)))
            iconColor: root.isCriticalUrgency ? Tokens.danger : Tokens.accent
            flat: true
        }
    }

    // App / notification artwork with crisp 2px Neo-Cartoon border
    Item {
        anchors.fill: parent
        visible: root.hasAppIcon

        ClippingRectangle {
            id: imageBg

            anchors.fill: parent
            anchors.margins: Tokens.outlineWidth
            color: "transparent"
            radius: Math.max(2, Tokens.radiusSm - Tokens.outlineWidth)

            Image {
                id: appImage

                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                horizontalAlignment: Image.AlignLeft
                source: root.resolvedImageSource
                onStatusChanged: {
                    if (status === Image.Error && root.primaryImageSource !== "")
                        root.primaryImageFailed = true;
                }
                sourceSize: Qt.size(root.width > 0 ? root.width : root.iconSize, root.height > 0 ? root.height : root.iconSize)
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: Tokens.radiusSm
            color: "transparent"
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineSubtle
        }
    }
}
