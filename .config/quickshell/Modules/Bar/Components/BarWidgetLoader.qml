import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Services
import qs.Modules.Bar // For BarStyleConfig
import qs.Modules.Bar.Components
import qs.Modules.Bar.Styles.Island as IslandStyle

Item {
    id: root

    property string widgetType: "none"
    property string laneId: ""
    property QtObject mainBar: null
    property bool isExpanded: mainBar && mainBar.isExpanded !== undefined ? mainBar.isExpanded : false
    property bool isCenterSlot: false
    property bool islandOnly: false
    property bool compact: false
    property bool clickable: true
    // Renders the widget without its own capsule background, for hosts that
    // already draw one (the Convex right-hand status capsule and Island side pills).
    property bool flat: false
    property bool animateTransitions: true

    readonly property string instanceId: widgetType
    readonly property string baseType: BarWidgetRegistry.baseType(widgetType)
    readonly property var widgetConfig: BarWidgetRegistry.resolvedConfig(instanceId, SettingsService.barWidgetConfigs)
    readonly property real widgetScale: Math.max(0.7, Math.min(1.5, Number(widgetConfig.scale) || 1.0))
    readonly property bool hasCustomClickAction: String(widgetConfig.onClickAction || "").trim() !== ""
    readonly property bool hasScrollAction: String(widgetConfig.onScrollUpAction || "").trim() !== "" || String(widgetConfig.onScrollDownAction || "").trim() !== ""

    // visibleInSlot logic based on the mainBar contract.
    readonly property bool shouldShow: {
        if (baseType === "none" || baseType === "")
            return false;

        if (baseType === "recording")
            return RecorderService.running;

        if (baseType === "media") {
            if (root.compact)
                return true;
            let p = MprisService.activePlayer;
            let rawHas = p !== null && (((p.trackTitle || "").trim() !== "") || ((p.trackArtist || "").trim() !== ""));
            let hasMedia = (loader.item && loader.item.hasMedia !== undefined) ? loader.item.hasMedia : rawHas;
            if (!hasMedia && (!loader.item || loader.item.implicitWidth <= 0.5))
                return false;
        }

        if (root.compact || root.isCenterSlot)
            return true;

        if (islandOnly) {
            // "islandOnly" means it should only show if we are in an expandable style (Island)
            if (mainBar && mainBar.activeBarStyle && !BarStyleConfig.isExpandable(mainBar.activeBarStyle))
                return false;

            return isExpanded;
        }
        // If we are in an expandable bar (Island), and not islandOnly, show when expanded
        if (mainBar && mainBar.activeBarStyle && BarStyleConfig.isExpandable(mainBar.activeBarStyle))
            return isExpanded;

        // Standard convex bar behavior
        return true;
    }

    readonly property real rawTargetWidth: loader.item
        ? (loader.item.implicitWidth > 0
            ? loader.item.implicitWidth
            : (loader.item.Layout && loader.item.Layout.preferredWidth !== undefined ? loader.item.Layout.preferredWidth : 0))
        : 0
    readonly property real targetWidth: Math.round(rawTargetWidth * root.widgetScale)
    readonly property real naturalHeight: root.compact
        ? ((loader.item && loader.item.implicitHeight > 0) ? loader.item.implicitHeight : 20)
        : SettingsService.barWidgetHeight

    implicitWidth: shouldShow ? targetWidth : 0
    implicitHeight: root.naturalHeight
    width: Layout.preferredWidth >= 0 ? Layout.preferredWidth : implicitWidth
    height: Layout.preferredHeight >= 0 ? Layout.preferredHeight : implicitHeight
    visible: (opacity > 0.001) && (Layout.preferredWidth > 0.5)
    clip: state !== "visible"
    Layout.alignment: Qt.AlignVCenter
    Layout.preferredHeight: root.naturalHeight
    state: (shouldShow && targetWidth > 0.5) ? "visible" : "hidden"
    states: [
        State {
            name: "visible"

            PropertyChanges {
                target: root
                Layout.preferredWidth: root.targetWidth
                opacity: 1
            }

        },
        State {
            name: "hidden"

            PropertyChanges {
                target: root
                Layout.preferredWidth: 0
                opacity: 0
            }

        }
    ]
    transitions: [
        Transition {
            NumberAnimation {
                properties: "Layout.preferredWidth,opacity"
                duration: root.animateTransitions ? Constants.animNormal : 0
                easing.type: Easing.OutCubic
            }

        }
    ]

    Loader {
        id: loader

        anchors.centerIn: parent
        scale: root.widgetScale
        active: root.baseType !== "none" && root.baseType !== ""
        sourceComponent: {
            switch (root.baseType) {
            case "workspaces":
                return wsComp;
            case "media":
                return root.compact ? compactMediaComp : mediaComp;
            case "auto_media":
                return autoMediaComp;
            case "sysmon":
                return sysmonComp;
            case "clock":
                return clockComp;
            case "tray":
                return trayComp;
            case "control_center":
                return ccComp;
            case "recording":
                return recComp;
            case "spacer":
                return spacerComp;
            case "custom_button":
                return customButtonComp;
            case "active_window":
                return activeWindowComp;
            default:
                return undefined;
            }
        }
    }

    // Middle-click jumps directly to Bar Settings -> this widget's config (or runs
    // an overridden middle-click action). Left-click is only intercepted when a
    // custom click action is configured on non-custom_button widgets.
    MouseArea {
        id: actionOverlay

        anchors.fill: parent
        z: 20
        enabled: root.clickable && root.baseType !== "none" && root.baseType !== ""
        hoverEnabled: false
        acceptedButtons: (root.hasCustomClickAction && root.baseType !== "custom_button")
            ? (Qt.LeftButton | Qt.MiddleButton)
            : Qt.MiddleButton
        onClicked: (mouse) => {
            if (mouse.button === Qt.MiddleButton) {
                const midAction = String(root.widgetConfig.onMiddleClickAction || "").trim();
                if (!BarWidgetRegistry.executeAction(midAction))
                    BarWidgetRegistry.openWidgetConfig(root.instanceId, root.laneId);
            } else if (mouse.button === Qt.LeftButton && root.hasCustomClickAction) {
                BarWidgetRegistry.executeAction(root.widgetConfig.onClickAction);
            }
        }
    }

    WheelHandler {
        enabled: root.clickable && root.hasScrollAction
        onWheel: (event) => {
            if (event.angleDelta.y > 0)
                BarWidgetRegistry.executeAction(root.widgetConfig.onScrollUpAction);
            else if (event.angleDelta.y < 0)
                BarWidgetRegistry.executeAction(root.widgetConfig.onScrollDownAction);
        }
    }

    Component {
        id: wsComp

        Workspaces {
            compact: root.compact
            bgColor: root.compact ? "transparent" : Tokens.surface1
            customHeight: root.compact ? 20 : SettingsService.barWidgetHeight
        }

    }

    Component {
        id: mediaComp

        MediaButton {
            height: root.height
        }

    }

    Component {
        id: compactMediaComp

        IslandStyle.IslandMediaArt {
            showMedia: true
            showWorkspace: false
            clickable: root.clickable
        }

    }

    Component {
        id: autoMediaComp

        IslandStyle.IslandMediaArt {
            readonly property bool hasMediaNow: MprisService.activePlayer !== null
                && (((MprisService.activePlayer.trackTitle || "").trim() !== "")
                    || ((MprisService.activePlayer.trackArtist || "").trim() !== ""))

            showMedia: hasMediaNow
            showWorkspace: !hasMediaNow
            clickable: root.clickable
        }

    }

    Component {
        id: sysmonComp

        SysMonIslandButton {
        }

    }

    Component {
        id: clockComp

        ClockButton {
        }

    }

    Component {
        id: trayComp

        SystemTrayGroup {
            forceHide: !root.shouldShow
            hasBackground: !root.flat
        }

    }

    Component {
        id: ccComp

        ControlCenterButton {
            notificationService: root.mainBar ? root.mainBar.notificationService : null
        }

    }

    Component {
        id: recComp

        RecordingIndicator {
        }

    }

    Component {
        id: spacerComp

        SpacerWidget {
            widgetConfig: root.widgetConfig
            compact: root.compact
        }

    }

    Component {
        id: customButtonComp

        CustomButtonWidget {
            widgetConfig: root.widgetConfig
            instanceId: root.instanceId
            laneId: root.laneId
            compact: root.compact
            flat: root.flat
        }

    }

    Component {
        id: activeWindowComp

        ActiveWindowWidget {
            widgetConfig: root.widgetConfig
            compact: root.compact
            flat: root.flat
        }

    }

}
