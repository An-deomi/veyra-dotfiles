import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property string widgetId: ""
    property Component sourceComponent
    property bool enabled: true
    property bool exclusive: true
    property bool asynchronous: false
    property bool keepAlive: false
    property bool _isInternalActive: false
    readonly property bool isBarOverlayHandled: AppState.isBarOverlayWidget(widgetId)
    readonly property bool isIslandHandled: !DisplayProfileService.gameModeActive && SettingsService.barIslandMode && isBarOverlayHandled
    readonly property bool isConvexHandled: !DisplayProfileService.gameModeActive && SettingsService.barConvexMode && isBarOverlayHandled
    readonly property bool isGamingHandled: DisplayProfileService.gameModeActive && isBarOverlayHandled
    readonly property bool shouldLoadWindow: enabled && !isIslandHandled && !isConvexHandled && !isGamingHandled
    readonly property bool _isActive: shouldLoadWindow && (exclusive ? AppState.isWidgetOpen(widgetId) : _isInternalActive)
    property bool _isClosing: false
    property alias item: loader.item

    on_IsActiveChanged: {
        if (widgetId === "")
            return ;

        if (_isActive) {
            gcTimer.stop();
            _isClosing = false;
            loader.active = true;
            if (loader.status === Loader.Ready && loader.item)
                loader.item.isOpen = true;

        } else {
            if (loader.item) {
                loader.item.isOpen = false;
                _isClosing = true;
            } else {
                loader.active = false;
                _isClosing = false;
            }
        }
    }


    Connections {
        function onToggleWidget(id) {
            if (root.widgetId !== "" && id === root.widgetId)
                root._isInternalActive = !root._isInternalActive;

        }

        function onOpenWidget(id) {
            if (root.widgetId !== "" && id === root.widgetId)
                root._isInternalActive = true;

        }

        target: AppState
        enabled: root.enabled && !root.exclusive && root.shouldLoadWindow
    }

    Timer {
        id: gcTimer

        interval: 1000
        repeat: false
        onTriggered: {
            if (!loader.active)
                gc();
        }
    }

    Loader {
        id: loader

        anchors.fill: parent
        active: false
        asynchronous: root.asynchronous
        sourceComponent: root.sourceComponent
        onStatusChanged: {
            if (status === Loader.Ready && root._isActive && item)
                item.isOpen = true;

        }

        Connections {
            function onFullyClosed() {
                if (!root.keepAlive) {
                    loader.active = false;
                    gcTimer.restart();
                }
                root._isClosing = false;
                if (!root.exclusive)
                    root._isInternalActive = false;

                AppState.closeWidget(root.widgetId);
            }

            target: loader.item
            ignoreUnknownSignals: true
        }

    }


}
