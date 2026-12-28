import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Components as BarComponents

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
    readonly property bool hasWidgets: SettingsService.islandRightWidgets.length > 0
    readonly property bool isSingleMediaPill: SettingsService.islandRightWidgets.length === 1
        && (BarComponents.BarWidgetRegistry.baseType(SettingsService.islandRightWidgets[0]) === "auto_media"
            || BarComponents.BarWidgetRegistry.baseType(SettingsService.islandRightWidgets[0]) === "media")
    readonly property real effectiveGap: root.attachedTop ? (Tokens.pixelMode ? Math.max(SettingsService.islandGap + 4, 12) : Math.max(SettingsService.islandGap + 12, 22)) : SettingsService.islandGap
    readonly property real rawIdleContentW: idleWidgetsRow.implicitWidth > 0 ? idleWidgetsRow.implicitWidth : (Constants.size3Xl + 10)
    readonly property real targetIdleW: (root.isSingleMediaPill ? (root.rawIdleContentW + (root.attachedTop ? 6 : 0)) : Math.max(root.attachedTop ? 52 : 44, root.rawIdleContentW + (root.attachedTop ? 20 : 12))) * SettingsService.islandRightWidthScale / 100
    property real smoothIdleW: targetIdleW
    readonly property real idleW: smoothIdleW
    readonly property real idleH: SettingsService.islandRightHeight
    readonly property real idleR: Math.min(SettingsService.islandCornerRadius, root.attachedTop ? idleH * 0.45 : idleH / 2)
    readonly property real panelW: isTarget ? islandComponents.getTargetWidth(islandBar.effectivePanel, rightLoader.item, 0) : idleW
    readonly property real panelH: isTarget ? islandComponents.getTargetHeight(islandBar.effectivePanel, rightLoader.item) : idleH
    readonly property real panelR: isTarget ? islandComponents.getTargetRadius(islandBar.effectivePanel) : idleR
    readonly property alias activeItem: rightLoader.item
    readonly property real idealX: centerPill.x + centerPill.width + root.effectiveGap
    readonly property real maxX: islandContainer.width - width - 16

    z: isTarget ? 10 : 1
    opacity: (root.isTarget || root.openProgress > 0.001) ? 1 : (idealX <= maxX ? 1 : Math.min(1, Math.max(0, 1 - (idealX - maxX) / 24)))
    visible: (root.isTarget || root.openProgress > 0.001) || (root.hasWidgets && opacity > 0.001)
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

    Item {
        anchors.fill: parent
        opacity: Math.min(1, Math.max(0, 1 - root.openProgress / 0.15))
        visible: opacity > 0.001
        clip: true

        RowLayout {
            id: idleWidgetsRow

            anchors.centerIn: parent
            spacing: Constants.sizeXs

            Repeater {
                model: SettingsService.islandRightWidgets

                delegate: BarComponents.BarWidgetLoader {
                    required property string modelData

                    widgetType: modelData
                    laneId: "island_right"
                    mainBar: root.islandBar
                    compact: true
                    flat: true
                    clickable: root.openProgress < 0.05 && root.opacity > 0.5
                    animateTransitions: false
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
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
