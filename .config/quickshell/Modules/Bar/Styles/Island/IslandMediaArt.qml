import QtQuick
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool clickable: true
    readonly property bool hasPlayingMedia: MprisService.activePlayer !== null && (((MprisService.activePlayer.trackTitle || "").trim() !== "") || ((MprisService.activePlayer.trackArtist || "").trim() !== ""))
    readonly property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    // Right capsule can display active media, active workspace (Overview), or Control Center.
    property bool showMedia: true
    property bool showWorkspace: false
    readonly property bool showControlCenter: !showMedia && !showWorkspace
    readonly property bool visualizerVisible: SettingsService.barMediaVisualizerEnabled && root.showMedia && MprisService.isPlaying && root.width > 36
    readonly property real preferredIdleWidth: {
        if (root.showMedia && root.hasPlayingMedia)
            return Math.max(58, (Constants.sizeXl + 2) + 12 + (SettingsService.barMediaVisualizerEnabled && MprisService.isPlaying ? visualizerRow.implicitWidth + 6 : 0) + 6);
        if (root.showWorkspace)
            return Math.max(58, wsBadgeRow.implicitWidth + 18);
        return Constants.size3Xl + 10;
    }

    implicitWidth: preferredIdleWidth
    implicitHeight: SettingsService.islandRightHeight
    width: implicitWidth
    height: implicitHeight
    clip: true

    // Media Album Art with crisp 2px outline
    Item {
        id: mediaArtBox

        width: Constants.sizeXl + 2
        height: Constants.sizeXl + 2
        anchors.left: parent.left
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        visible: root.showMedia && root.hasPlayingMedia

        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: Tokens.outlineWidth
            radius: width / 2
            color: Tokens.surface1

            Image {
                id: artImage

                anchors.fill: parent
                source: MprisService.activePlayer ? (MprisService.activePlayer.trackArtUrl || "") : ""
                sourceSize: Qt.size(64, 64)
                cache: false
                fillMode: Image.PreserveAspectCrop
                mipmap: true
                asynchronous: true
                visible: status === Image.Ready && (source + "").trim() !== ""
            }
        }

        SvgIcon {
            anchors.centerIn: parent
            icon: "pixel-music"
            crisp: true
            iconSize: 13
            iconColor: Tokens.accent
            visible: root.hasPlayingMedia && (artImage.status !== Image.Ready || (artImage.source + "").trim() === "")
            flat: true
        }

        Rectangle {
            z: 2
            anchors.fill: parent
            radius: width / 2
            color: "transparent"
            border.width: Tokens.outlineWidth
            border.color: MprisService.isPlaying ? Tokens.outlineActive : Tokens.outlineSubtle
        }
    }

    // Idle state when pinned to Music mode without active playback
    SvgIcon {
        anchors.centerIn: parent
        icon: "pixel-music"
        crisp: true
        iconSize: Constants.sizeLg
        iconColor: Tokens.textPrimary
        visible: root.showMedia && !root.hasPlayingMedia
        flat: true
    }

    // Mini Equalizer Bars (Dynamic Island style)
    CavaBars {
        id: visualizerRow

        anchors.left: mediaArtBox.right
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        opacity: root.visualizerVisible ? 1 : 0
        visible: SettingsService.barMediaVisualizerEnabled && opacity > 0.001

        Behavior on opacity {
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }
        }
    }

    // Smart Workspace Badge (Auto mode when no media is active -> opens Overview)
    Row {
        id: wsBadgeRow

        anchors.centerIn: parent
        spacing: 5
        visible: root.showWorkspace

        SvgIcon {
            anchors.verticalCenter: parent.verticalCenter
            icon: "pixel-window"
            crisp: true
            iconSize: 13
            iconColor: Tokens.accent
            flat: true
        }

        ThemedText {
            anchors.verticalCenter: parent.verticalCenter
            text: "WS " + root.activeWsId
            customSize: 11
            font.bold: true
            font.features: ({ "tnum": 1 })
            color: Tokens.textPrimary
        }
    }

    // Control Center shortcut (when explicitly set to Control Center mode)
    SvgIcon {
        anchors.centerIn: parent
        icon: "pixel-sliders"
        crisp: true
        iconSize: Constants.sizeLg
        iconColor: Tokens.textPrimary
        visible: root.showControlCenter
        flat: true
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        enabled: root.clickable
        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton && root.showMedia && MprisService.activePlayer) {
                MprisService.activePlayer.togglePlaying();
            } else if (root.showMedia) {
                AppState.toggleWidget("music");
            } else if (root.showWorkspace) {
                AppState.toggleWidget("islandOverview");
            } else {
                AppState.toggleWidget("controlCenter");
            }
        }
    }
}
