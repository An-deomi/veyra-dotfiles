import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Core
import qs.Core.Services
import qs.Modules.Bar
import qs.Modules.Bar.Components

PanelWindow {
    id: root

    required property var notificationService
    required property PanelWindow barSurface
    property bool isShellReady: false
    property string activeBarStyle: SettingsService.barStyle
    property real currentBarMarginTop: barSurface.barMarginTop
    property real currentBarMarginSide: barSurface.barMarginSide
    property real currentBarHeight: barSurface.barHeight
    readonly property var styleData: BarStyleConfig.styleOf(activeBarStyle)
    readonly property bool hasFrame: styleData.hasFrame
    readonly property bool hasExpandableHost: styleData.hasExpandableHost
    readonly property bool usesFloatingPopups: styleData.usesFloatingPopups
    readonly property bool isPill: styleData.isPill
    readonly property QtObject activeHost: SettingsService.barIslandMode ? barContentLoader.item : null
    readonly property bool needsFocus: (activeHost && activeHost.isOpen && activeHost.needsFocus)

    function triggerStyleSwitch() {
        if (!root.isShellReady || !SettingsService.settingsLoaded) {
            root.activeBarStyle = SettingsService.barStyle;
            return ;
        }
        let newStyle = SettingsService.barStyle;
        let oldStyle = root.activeBarStyle;
        if (oldStyle === newStyle) {
            let isConvexMode = newStyle === "convex";
            if (!isConvexMode && barStrip.opacity < 0.05) {
                barExitOnlyAnim.stop();
                barStyleSwitchAnim.stop();
                barEntranceAnim.stop();
                barStrip.opacity = 1;
                barTranslate.y = 0;
                barStrip.scale = 1;
            }
            return ;
        }
        let wasConvex = oldStyle === "convex";
        let isConvex = newStyle === "convex";
        if (isConvex) {
            barStyleSwitchAnim.stop();
            barEntranceAnim.stop();
            barExitOnlyAnim.stop();
            barStrip.opacity = 1;
            barTranslate.y = 0;
            barStrip.scale = 1;
            root.activeBarStyle = newStyle;
        } else if (wasConvex) {
            barExitOnlyAnim.stop();
            barStyleSwitchAnim.stop();
            barEntranceAnim.stop();
            root.activeBarStyle = newStyle;
            root.currentBarMarginTop = Qt.binding(() => {
                return root.barSurface.barMarginTop;
            });
            root.currentBarMarginSide = Qt.binding(() => {
                return root.barSurface.barMarginSide;
            });
            root.currentBarHeight = Qt.binding(() => {
                return root.barSurface.barHeight;
            });
            barStrip.opacity = 1;
            barTranslate.y = 0;
            barStrip.scale = 1;
        } else {
            barExitOnlyAnim.stop();
            barEntranceAnim.stop();
            barStyleSwitchAnim.restart();
        }
    }

    WlrLayershell.namespace: "veyra-shell-overlay"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: needsFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    surfaceFormat.opaque: false
    color: "transparent"
    focusable: needsFocus
    Component.onCompleted: {
        activeBarStyle = SettingsService.barStyle;
    }
    onVisibleChanged: {
        if (visible) {
            let isConvexMode = SettingsService.barStyle === "convex";
            if (!isConvexMode) {
                root.activeBarStyle = SettingsService.barStyle;
                root.currentBarMarginTop = Qt.binding(() => {
                    return root.barSurface.barMarginTop;
                });
                root.currentBarMarginSide = Qt.binding(() => {
                    return root.barSurface.barMarginSide;
                });
                root.currentBarHeight = Qt.binding(() => {
                    return root.barSurface.barHeight;
                });
                barExitOnlyAnim.stop();
                barStyleSwitchAnim.stop();
                barEntranceAnim.stop();
                barStrip.opacity = 1;
                barTranslate.y = 0;
                barStrip.scale = 1;
            }
        }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Process {
        id: slurpCheckProcess

        command: ["sh", "-c", "pidof slurp"]
        onExited: {
            if (exitCode !== 0 && !AppState.polkitAuthActive) {
                if (activeHost && activeHost.isOpen)
                    activeHost.close();

            }
        }
    }

    HyprlandFocusGrab {
        id: surfaceFocusGrab

        // A Polkit modal is outside this focus-grab window list; pause the
        // grab while hotspot route authorization is in progress.
        active: root.focusable && !AppState.polkitAuthActive
        windows: [root]
        onCleared: {
            // Do not treat Polkit's modal as an outside-dismissal click.
            if (!AppState.polkitAuthActive) {
                if (activeHost && activeHost.isOpen) {
                    if (activeHost.effectivePanel === "screenshot")
                        slurpCheckProcess.running = true;
                    else
                        activeHost.close();
                }
            }
        }
    }

    ParallelAnimation {
        id: barExitOnlyAnim

        onFinished: {
            root.activeBarStyle = SettingsService.barStyle;
        }

        NumberAnimation {
            target: barStrip
            property: "opacity"
            to: 0
            duration: Constants.animFast
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: barTranslate
            property: "y"
            to: -18
            duration: Constants.animFast
            easing.type: Easing.OutQuad
        }

        NumberAnimation {
            target: barStrip
            property: "scale"
            to: 0.94
            duration: Constants.animFast
            easing.type: Easing.OutQuad
        }

    }

    ParallelAnimation {
        id: barEntranceAnim

        NumberAnimation {
            target: barStrip
            property: "opacity"
            from: 0
            to: 1
            duration: Constants.animNormal
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: barTranslate
            property: "y"
            from: -18
            to: 0
            duration: Constants.animSlow
            easing.type: Easing.OutExpo
        }

        NumberAnimation {
            target: barStrip
            property: "scale"
            from: 0.94
            to: 1
            duration: Constants.animSlow
            easing.type: Easing.OutExpo
        }

    }

    SequentialAnimation {
        id: barStyleSwitchAnim

        ParallelAnimation {
            NumberAnimation {
                target: barStrip
                property: "opacity"
                to: 0
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                target: barTranslate
                property: "y"
                to: -18
                duration: Constants.animFast
                easing.type: Easing.OutQuad
            }

            NumberAnimation {
                target: barStrip
                property: "scale"
                to: 0.94
                duration: Constants.animFast
                easing.type: Easing.OutQuad
            }

        }

        ScriptAction {
            script: {
                root.activeBarStyle = SettingsService.barStyle;
                root.currentBarMarginTop = Qt.binding(() => {
                    return root.barSurface.barMarginTop;
                });
                root.currentBarMarginSide = Qt.binding(() => {
                    return root.barSurface.barMarginSide;
                });
                root.currentBarHeight = Qt.binding(() => {
                    return root.barSurface.barHeight;
                });
                barTranslate.y = -18;
                barStrip.scale = 0.94;
                barStrip.opacity = 0;
            }
        }

        ParallelAnimation {
            NumberAnimation {
                target: barStrip
                property: "opacity"
                from: 0
                to: 1
                duration: Constants.animNormal
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                target: barTranslate
                property: "y"
                from: -18
                to: 0
                duration: Constants.animSlow
                easing.type: Easing.OutExpo
            }

            NumberAnimation {
                target: barStrip
                property: "scale"
                from: 0.94
                to: 1
                duration: Constants.animSlow
                easing.type: Easing.OutExpo
            }

        }

    }

    Connections {
        function onSettingsLoadedChanged() {
            if (SettingsService.settingsLoaded) {
                root.activeBarStyle = SettingsService.barStyle;
                root.currentBarMarginTop = Qt.binding(() => {
                    return root.barSurface.barMarginTop;
                });
                root.currentBarMarginSide = Qt.binding(() => {
                    return root.barSurface.barMarginSide;
                });
                root.currentBarHeight = Qt.binding(() => {
                    return root.barSurface.barHeight;
                });
            }
        }

        function onBarStyleChanged() {
            root.triggerStyleSwitch();
        }

        target: SettingsService
    }

    Item {
        id: unifiedShadowGroup

        anchors.fill: parent
        layer.enabled: false

        Rectangle {
            id: backdropDim

            z: 0
            anchors.fill: parent
            color: "#000000"
            opacity: (root.hasExpandableHost && root.activeHost && root.activeHost.isOpen) ? 0.30 : 0.0
            visible: opacity > 0.001

            Behavior on opacity {
                enabled: HyprlandService.enableAnimations

                NumberAnimation {
                    duration: Math.round(160 * Constants.durationFactor)
                    easing.type: Easing.OutCubic
                }
            }
        }

        MouseArea {
            id: dismissArea

            z: 1
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            enabled: root.hasExpandableHost && root.activeHost && root.activeHost.isOpen
            onClicked: {
                if (root.activeHost && typeof root.activeHost.close === "function")
                    root.activeHost.close();

                AppState.closeAllWidgets();
            }
        }

        Item {
            id: barStrip

            z: (root.activeHost && root.activeHost.isOpen) ? 30 : (root.activeHost ? 5 : 1)
            x: root.isPill ? 0 : root.currentBarMarginSide
            y: root.currentBarMarginTop
            width: root.isPill ? root.width : (root.width - root.currentBarMarginSide * 2)
            height: (SettingsService.barIslandMode && barContentLoader.item
                     && barContentLoader.item.currentHeight > 0)
                ? barContentLoader.item.currentHeight : root.currentBarHeight
            transformOrigin: Item.Top
            transform: [
                Translate {
                    id: barTranslate
                    y: 0
                }
            ]

            Loader {
                id: barContentLoader
                anchors.fill: parent
                active: root.visible && SettingsService.barIslandMode
                sourceComponent: Component {
                    Bar {
                        activeBarStyle: root.activeBarStyle
                        notificationService: root.notificationService
                        mainPanelWidget: null
                        anchors.fill: parent
                    }
                }
                onLoaded: {
                    if (item)
                        root.isShellReady = true;
                }
            }
        }

        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Theme.shadow
            blurMax: HyprlandService.hyprShadowRange * 2
            shadowBlur: 1
            shadowVerticalOffset: 0
            shadowHorizontalOffset: 0
        }

    }

    mask: Region {
        // Center (Island)
        Region {
            x: root.isPill
                ? (barStrip.x + ((barContentLoader.item && barContentLoader.item.centerX) || 0) - 16)
                : (barStrip.x - 16)
            y: Math.max(0, barStrip.y - 24)
            width: root.isPill
                ? (((barContentLoader.item && barContentLoader.item.centerWidth) || 0) + 32)
                : (barStrip.width + 32)
            height: barStrip.height + 40
        }

        // Expandable Host Overlay
        Region {
            property bool isActive: root.hasExpandableHost && root.activeHost && root.activeHost.isOverlayActive

            x: isActive ? (root.activeHost.isOpen ? 0 : root.activeHost.blockX) : 0
            y: isActive ? (root.activeHost.isOpen ? 0 : root.activeHost.blockY) : 0
            width: isActive ? (root.activeHost.isOpen ? root.width : root.activeHost.blockWidth) : 0
            height: isActive ? (root.activeHost.isOpen ? root.height : root.activeHost.blockHeight) : 0
        }

    }

}
