import QtQuick
import qs.Core
import qs.Core.Components
import qs.Core.Services

IslandBackground {
    id: root

    required property QtObject islandBar
    required property QtObject islandComponents
    required property Item islandContainer
    required property Item centerPill
    property real openProgress: 0
    readonly property bool isTarget: islandBar.activeIslandTarget === "right" && (islandBar.isOpen || islandBar.isRemoving)
    readonly property bool isHovered: rightHover.hovered && !islandBar.isOpen && openProgress === 0
    readonly property bool isTranslated: SettingsService.islandAttachment !== "attached" && (isHovered || isTarget || openProgress > 0)
    readonly property bool hasPlayingMedia: MprisService.activePlayer !== null && (((MprisService.activePlayer.trackTitle || "").trim() !== "") || ((MprisService.activePlayer.trackArtist || "").trim() !== ""))
    readonly property bool showMedia: SettingsService.islandRightMode === "music" || (SettingsService.islandRightMode === "auto" && hasPlayingMedia)
    readonly property bool showWorkspace: SettingsService.islandRightMode === "auto" && !hasPlayingMedia
    readonly property real targetIdleW: mediaArt.preferredIdleWidth * SettingsService.islandRightWidthScale / 100
    property real smoothIdleW: targetIdleW
    readonly property real idleW: smoothIdleW
    readonly property real idleH: SettingsService.islandRightHeight
    readonly property real idleR: Math.min(SettingsService.islandCornerRadius, idleH / 2)
    readonly property real panelW: isTarget ? islandComponents.getTargetWidth(islandBar.effectivePanel, rightLoader.item, 0) : idleW
    readonly property real panelH: isTarget ? islandComponents.getTargetHeight(islandBar.effectivePanel, rightLoader.item) : idleH
    readonly property real panelR: isTarget ? islandComponents.getTargetRadius(islandBar.effectivePanel) : idleR
    readonly property alias activeItem: rightLoader.item
    readonly property real idealX: centerPill.x + centerPill.width + SettingsService.islandGap
    readonly property real maxX: islandContainer.width - width - 16

    z: isTarget ? 10 : 1
    opacity: (root.isTarget || root.openProgress > 0.001) ? 1 : (idealX <= maxX ? 1 : Math.min(1, Math.max(0, 1 - (idealX - maxX) / 24)))
    visible: opacity > 0.001
    activeOutline: root.isHovered || root.isTarget || root.openProgress > 0.01
    x: Math.min(maxX, idealX)
    y: 0
    width: idleW + (panelW - idleW) * openProgress
    height: idleH + (panelH - idleH) * openProgress
    radius: idleR + (panelR - idleR) * openProgress

    HoverHandler {
        id: rightHover

        enabled: !islandBar.isOpen && root.openProgress === 0
        margin: root.isHovered ? 8 : 0
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        enabled: root.openProgress > 0.05
    }

    IslandMediaArt {
        id: mediaArt

        anchors.fill: parent
        showMedia: root.showMedia
        showWorkspace: root.showWorkspace
        opacity: Math.min(1, Math.max(0, 1 - root.openProgress / 0.15))
        visible: opacity > 0.001
        clickable: root.openProgress < 0.05 && root.opacity > 0.5
    }

    Item {
        anchors.fill: parent
        anchors.margins: Constants.sizeLg
        opacity: islandBar.isRemoving ? Math.min(1, Math.max(0, (root.openProgress - 0.35) / 0.65)) : Math.min(1, Math.max(0, (root.openProgress - 0.1) / 0.65))
        scale: islandBar.isRemoving ? (0.95 + 0.05 * Math.min(1, Math.max(0, (root.openProgress - 0.25) / 0.75))) : (0.95 + 0.05 * Math.min(1, Math.max(0, (root.openProgress - 0.1) / 0.75)))
        visible: opacity > 0.001
        clip: true

        Loader {
            id: rightLoader

            property real targetW: islandComponents.getContentWidth(islandBar.effectivePanel, item)
            property real targetH: islandComponents.getContentHeight(islandBar.effectivePanel, item)

            width: targetW > 0 ? targetW : parent.width
            height: targetH > 0 ? targetH : parent.height
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            active: root.isTarget
            sourceComponent: islandComponents.getComponent(islandBar.effectivePanel)
            opacity: status === Loader.Ready ? 1 : 0
            onStatusChanged: {
                if (status === Loader.Ready && item) {
                    if (item.widget !== undefined)
                        item.widget = islandBar;

                    islandComponents.recordSize(islandBar.effectivePanel, item);
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Math.round(110 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }

            }

        }

    }

    Behavior on smoothIdleW {
        enabled: HyprlandService.enableAnimations

        NumberAnimation {
            duration: Constants.animNormal
            easing.type: Easing.OutQuint
        }

    }

    transform: Translate {
        x: root.isTranslated ? 4 : 0
        y: root.isTranslated ? 4 : 0

        Behavior on x {
            enabled: HyprlandService.enableAnimations

            NumberAnimation {
                duration: Constants.animNormal
                easing.type: Easing.OutQuint
            }

        }

        Behavior on y {
            enabled: HyprlandService.enableAnimations

            NumberAnimation {
                duration: Constants.animNormal
                easing.type: Easing.OutQuint
            }

        }

    }

    Behavior on openProgress {
        enabled: HyprlandService.enableAnimations

        NumberAnimation {
            duration: islandBar.isRemoving ? Math.round(160 * Constants.durationFactor) : Math.round(240 * Constants.durationFactor)
            easing.type: islandBar.isRemoving ? Easing.OutCubic : Easing.OutQuint
            onRunningChanged: {
                if (!running && islandBar.isRemoving)
                    islandBar.checkFinishClosing();

            }
        }

    }

}
