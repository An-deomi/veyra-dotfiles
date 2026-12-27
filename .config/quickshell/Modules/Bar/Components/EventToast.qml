import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Shared capsule for every OSD event routed through IslandEventService
// (volume, microphone, brightness, media, recording, workspace).
Item {
    id: root

    readonly property bool isAttention: IslandEventService.eventType === "recording"
    readonly property color highlight: root.isAttention ? Tokens.danger : Tokens.accent
    readonly property bool hasPercent: IslandEventService.eventPercent >= 0
    readonly property string resolvedIcon: {
        const raw = String(IslandEventService.eventIcon || "");
        const map = {
            "volume": "pixel-volume",
            "volume-off": "pixel-volume-off",
            "sun": "pixel-sun",
            "microphone": "pixel-mic",
            "microphone-off": "pixel-mic-off",
            "bell": "pixel-bell",
            "bell-off": "pixel-bell-off",
            "record-icon": "pixel-video",
            "clock": "pixel-timer",
            "music": "pixel-music",
            "sparkles": "pixel-sparkles",
            "workspace": "pixel-window",
            "wifi": "pixel-wifi",
            "bluetooth": "pixel-bluetooth",
            "keyboard": "pixel-keyboard",
            "battery-low": "pixel-battery-medium",
            "battery-charging": "pixel-battery-charging",
            "charger-filled": "pixel-battery-shield",
            "power-eco": "pixel-power-eco",
            "power-balanced": "pixel-power-balanced",
            "power-perf": "pixel-power-perf"
        };
        return map[raw] || raw;
    }
    readonly property bool isPixelIcon: resolvedIcon.startsWith("pixel-")

    implicitWidth: Math.min(280, Math.max(136, eventRow.implicitWidth))
    implicitHeight: root.hasPercent ? Math.max(36, eventRow.implicitHeight + 16) : Math.max(26, eventRow.implicitHeight + 10)
    height: parent ? parent.height : implicitHeight
    opacity: IslandEventService.eventActive ? 1 : 0
    scale: IslandEventService.eventActive ? 1 : 0.98

    Behavior on opacity {
        NumberAnimation {
            duration: Constants.animFast
            easing.type: Easing.OutCubic
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animFast
            easing.type: Easing.OutCubic
        }
    }

    RowLayout {
        id: eventRow

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: root.hasPercent ? -5 : 0
        spacing: 7

        ClippingRectangle {
            id: toastArtBox

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 20
            Layout.preferredHeight: 20
            radius: Tokens.radiusXs
            color: "transparent"
            visible: IslandEventService.eventType === "media" && toastArt.status === Image.Ready && (IslandEventService.eventArtUrl || "") !== ""

            Image {
                id: toastArt

                anchors.fill: parent
                source: IslandEventService.eventArtUrl || ""
                sourceSize: Qt.size(64, 64)
                cache: false
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                mipmap: true
            }
        }

        SvgIcon {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: Constants.sizeLg
            Layout.preferredHeight: Constants.sizeLg
            icon: root.resolvedIcon
            crisp: root.isPixelIcon
            iconColor: root.isAttention ? Tokens.danger : Tokens.accent
            iconSize: Constants.sizeLg
            flat: true
            visible: !toastArtBox.visible
        }

        ThemedText {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: Math.min(implicitWidth, 96)
            text: IslandEventService.eventTitle
            customSize: 11
            font.weight: Font.Bold
            color: Tokens.textMuted
            elide: Text.ElideRight
            maximumLineCount: 1
            visible: text !== ""
        }

        ThemedText {
            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
            Layout.preferredWidth: Math.min(implicitWidth, 110)
            horizontalAlignment: Text.AlignRight
            text: IslandEventService.eventValue
            customSize: 12
            font.weight: Font.Bold
            font.features: ({ "tnum": 1 })
            color: Tokens.textPrimary
            elide: Text.ElideRight
            maximumLineCount: 1
            visible: text !== ""
        }
    }

    // Chunky Neo-Cartoon OSD Progress Bar
    Rectangle {
        id: track

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.bottomMargin: 3
        height: 8
        radius: 4
        color: Tokens.surface1
        visible: root.hasPercent && !Tokens.pixelMode

        Rectangle {
            id: fill

            width: parent.width * Math.max(0, Math.min(100, IslandEventService.eventPercent)) / 100
            height: parent.height
            radius: parent.radius
            color: root.highlight

            Behavior on width {
                NumberAnimation {
                    duration: Constants.animFast
                    easing.type: Easing.OutCubic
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

    Item {
        id: pixelBarHost

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 8
        anchors.rightMargin: 8
        anchors.bottomMargin: 2
        height: 12
        visible: root.hasPercent && Tokens.pixelMode

        LazyLoader {
            id: pixelToastBarLoader

            active: root.hasPercent && Tokens.pixelMode

            component: Component {
                PixelSegmentedBar {
                    parent: pixelBarHost
                    anchors.fill: parent
                    from: 0
                    to: 100
                    value: IslandEventService.eventPercent
                    accentColor: root.highlight
                    segments: 14
                }
            }
        }
    }
}
