import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Always-on-top Floating Overlay host for Pixel Shiero & Pixel Kuro.
// Uses a tight click-through Region mask around only the companion pill so
// clicks pass cleanly through to all apps behind it.
PanelWindow {
    id: overlayWin

    readonly property string catVariant: SettingsService.companionType === "kuro" ? "kuro" : "shiero"
    readonly property int spriteScale: Math.max(1, Math.min(3, Math.round(Number(SettingsService.companionScale) || 2)))
    readonly property bool useBackdrop: SettingsService.companionPillBackdrop
    readonly property bool isLocked: SettingsService.companionLocked
    readonly property int padH: overlayWin.useBackdrop ? 10 : 0
    readonly property int padV: overlayWin.useBackdrop ? 8 : 0
    readonly property int shadowOffset: overlayWin.useBackdrop ? 4 : 0
    readonly property int spriteW: 24 * overlayWin.spriteScale
    readonly property int spriteH: 24 * overlayWin.spriteScale

    property real liveX: SettingsService.companionX
    property real liveY: SettingsService.companionY
    property bool isDragging: false
    property bool menuOpen: false
    property real menuX: 0
    property real menuY: 0
    property double _lastWheelTreatMs: 0

    readonly property var companionItem: companionLoader.item

    function clampX(val) {
        const maxW = Math.max(0, overlayWin.width - companionPill.width);
        return Math.round(Math.max(0, Math.min(maxW, Number(val) || 0)));
    }

    function clampY(val) {
        const maxH = Math.max(0, overlayWin.height - companionPill.height);
        return Math.round(Math.max(0, Math.min(maxH, Number(val) || 0)));
    }

    function syncFromSettings() {
        if (overlayWin.isDragging)
            return;
        overlayWin.liveX = SettingsService.companionX;
        overlayWin.liveY = SettingsService.companionY;
    }

    function interactCompanion(action) {
        const item = companionLoader.item;
        if (!item)
            return;
        if (action === "pet" && typeof item.pet === "function")
            item.pet();
        else if (action === "play" && typeof item.playYarn === "function")
            item.playYarn();
        else if (action === "treat" && typeof item.giveTreat === "function")
            item.giveTreat();
        else if (action === "nap" && typeof item.toggleNap === "function")
            item.toggleNap();
        else if (typeof item.poke === "function")
            item.poke();
    }

    function toggleMenu() {
        if (overlayWin.menuOpen) {
            overlayWin.menuOpen = false;
            return;
        }
        const mw = 220;
        const mh = 286;
        const preferredX = companionPill.x + companionPill.width + 8;
        const fallbackX = companionPill.x - mw - 8;
        overlayWin.menuX = Math.max(12, Math.min(Math.max(12, overlayWin.width - mw - 12),
            (preferredX + mw <= overlayWin.width - 12) ? preferredX : fallbackX));
        overlayWin.menuY = Math.max(12, Math.min(Math.max(12, overlayWin.height - mh - 12), companionPill.y));
        overlayWin.menuOpen = true;
    }

    screen: (Quickshell.screens && Quickshell.screens.length > 0) ? Quickshell.screens[0] : null
    surfaceFormat.opaque: false
    color: "transparent"
    focusable: false
    visible: !AppState.screenLocked

    WlrLayershell.namespace: "veyra-companion-overlay"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusiveZone: 0

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Region {
        id: pillRegion

        item: companionPill
    }

    // Strict click-through outside the companion pill when idle; full window
    // mask only during active drag or while the quick-menu popover is open.
    mask: (overlayWin.isDragging || overlayWin.menuOpen) ? null : pillRegion
    HyprlandWindow.visibleMask: (overlayWin.isDragging || overlayWin.menuOpen) ? null : pillRegion

    Connections {
        target: SettingsService
        function onCompanionXChanged() { overlayWin.syncFromSettings(); }
        function onCompanionYChanged() { overlayWin.syncFromSettings(); }
    }

    Component.onCompleted: overlayWin.syncFromSettings()

    // Dismiss quick-menu when clicking anywhere outside
    MouseArea {
        anchors.fill: parent
        z: 0
        visible: overlayWin.menuOpen
        enabled: overlayWin.menuOpen
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: overlayWin.menuOpen = false
    }

    Item {
        id: companionPill

        x: overlayWin.clampX(overlayWin.liveX)
        y: overlayWin.clampY(overlayWin.liveY)
        width: overlayWin.spriteW + overlayWin.padH * 2 + overlayWin.shadowOffset
        height: overlayWin.spriteH + overlayWin.padV * 2 + overlayWin.shadowOffset
        z: 5

        // Neo-Cartoon hard-offset shadow (only in pill backdrop mode)
        Rectangle {
            visible: overlayWin.useBackdrop
            x: overlayWin.shadowOffset
            y: overlayWin.shadowOffset
            width: Math.max(0, parent.width - overlayWin.shadowOffset)
            height: Math.max(0, parent.height - overlayWin.shadowOffset)
            radius: Math.min(18, Math.round(height / 2))
            color: Tokens.hardShadowColor
        }

        // Pill frame backdrop (transparent when backdrop is toggled off)
        Rectangle {
            x: 0
            y: 0
            width: overlayWin.useBackdrop ? Math.max(0, parent.width - overlayWin.shadowOffset) : parent.width
            height: overlayWin.useBackdrop ? Math.max(0, parent.height - overlayWin.shadowOffset) : parent.height
            radius: Math.min(18, Math.round(height / 2))
            color: overlayWin.useBackdrop ? Tokens.surface1 : "transparent"
            border.width: overlayWin.useBackdrop ? Tokens.outlineWidth : 0
            border.color: (dragMouse.containsMouse || overlayWin.isDragging) ? Tokens.outlineActive : Tokens.outlineStrong

            Loader {
                id: companionLoader

                anchors.centerIn: parent
                sourceComponent: catComponent
            }

            Component {
                id: catComponent

                PixelShiero {
                    catVariant: overlayWin.catVariant
                    spriteScale: overlayWin.spriteScale
                    handleMouse: false
                    barAnchor: "floating-overlay"
                    barBottomY: companionPill.y + companionPill.height + 6
                }
            }
        }

        Timer {
            id: overlaySingleClickTimer

            interval: 210
            repeat: false
            onTriggered: overlayWin.interactCompanion("poke")
        }

        // Unified drag / left-click / double-click / middle-click / scroll / right-click input surface
        MouseArea {
            id: dragMouse

            property real startSceneX: 0
            property real startSceneY: 0
            property real originX: 0
            property real originY: 0
            property bool dragged: false

            anchors.fill: parent
            z: 10
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: overlayWin.isDragging
                ? Qt.ClosedHandCursor
                : (overlayWin.isLocked ? Qt.PointingHandCursor : Qt.OpenHandCursor)

            onPressed: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    overlaySingleClickTimer.stop();
                    SettingsService.playUiSound("ui-tick");
                    overlayWin.toggleMenu();
                    mouse.accepted = true;
                    return;
                }
                if (mouse.button === Qt.MiddleButton) {
                    overlaySingleClickTimer.stop();
                    overlayWin.menuOpen = false;
                    overlayWin.interactCompanion("play");
                    mouse.accepted = true;
                    return;
                }
                const pt = dragMouse.mapToItem(null, mouse.x, mouse.y);
                startSceneX = pt.x;
                startSceneY = pt.y;
                originX = companionPill.x;
                originY = companionPill.y;
                dragged = false;
            }

            onPositionChanged: (mouse) => {
                if (!(mouse.buttons & Qt.LeftButton) || overlayWin.isLocked)
                    return;
                const pt = dragMouse.mapToItem(null, mouse.x, mouse.y);
                const dx = pt.x - startSceneX;
                const dy = pt.y - startSceneY;
                if (!dragged && (Math.abs(dx) > 4 || Math.abs(dy) > 4)) {
                    overlaySingleClickTimer.stop();
                    dragged = true;
                    overlayWin.isDragging = true;
                    overlayWin.menuOpen = false;
                }
                if (dragged) {
                    overlayWin.liveX = overlayWin.clampX(originX + dx);
                    overlayWin.liveY = overlayWin.clampY(originY + dy);
                }
            }

            onReleased: (mouse) => {
                if (mouse.button !== Qt.LeftButton)
                    return;
                if (dragged) {
                    overlayWin.isDragging = false;
                    dragged = false;
                    const finalX = overlayWin.clampX(overlayWin.liveX);
                    const finalY = overlayWin.clampY(overlayWin.liveY);
                    SettingsService.companionX = finalX;
                    SettingsService.companionY = finalY;
                } else {
                    if (overlayWin.menuOpen)
                        overlayWin.menuOpen = false;
                    else
                        overlaySingleClickTimer.restart();
                }
            }

            onDoubleClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton && !dragged) {
                    overlaySingleClickTimer.stop();
                    overlayWin.menuOpen = false;
                    overlayWin.interactCompanion("pet");
                }
            }

            onWheel: (wheel) => {
                const now = Date.now();
                if (now - overlayWin._lastWheelTreatMs > 900) {
                    overlayWin._lastWheelTreatMs = now;
                    overlayWin.menuOpen = false;
                    overlayWin.interactCompanion("treat");
                }
                wheel.accepted = true;
            }

            onCanceled: {
                overlayWin.isDragging = false;
                dragged = false;
                overlayWin.syncFromSettings();
            }
        }
    }

    // Compact Neo-Cartoon right-click quick-menu
    Item {
        id: quickMenu

        visible: overlayWin.menuOpen
        x: overlayWin.menuX
        y: overlayWin.menuY
        width: 212
        height: quickMenuCol.implicitHeight + 20 + Tokens.cardShadowOffset
        z: 20

        // Swallow clicks inside the menu
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: {}
        }

        Rectangle {
            x: 0
            y: Tokens.cardShadowOffset
            width: parent.width
            height: Math.max(0, parent.height - Tokens.cardShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
        }

        Rectangle {
            anchors.fill: parent
            anchors.bottomMargin: Tokens.cardShadowOffset
            radius: Tokens.radiusMd
            color: Tokens.surface1
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong

            ColumnLayout {
                id: quickMenuCol

                anchors.fill: parent
                anchors.margins: 10
                spacing: 6

                // Switch Shiero / Kuro
                ThemedText {
                    text: "COMPANION CAT"
                    customSize: Tokens.fontMicro
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Tokens.textMuted
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: [
                            { "label": "SHIERO", "value": "shiero" },
                            { "label": "KURO", "value": "kuro" }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: SettingsService.companionType === modelData.value

                            Layout.fillWidth: true
                            implicitHeight: 24
                            radius: Tokens.radiusSm
                            color: active ? Tokens.accent : (compMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0)
                            border.width: Tokens.outlineWidth
                            border.color: active ? Tokens.outlineContrast : Tokens.outlineSubtle

                            ThemedText {
                                anchors.centerIn: parent
                                text: parent.modelData.label
                                customSize: Tokens.fontMicro
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                color: parent.active ? Tokens.surface0 : Tokens.textPrimary
                            }

                            MouseArea {
                                id: compMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.playUiSound("ui-tick");
                                    SettingsService.companionType = parent.modelData.value;
                                }
                            }
                        }
                    }
                }

                // Quick Cat Interactions
                ThemedText {
                    text: "INTERACT"
                    customSize: Tokens.fontMicro
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Tokens.textMuted
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 4
                    rowSpacing: 4

                    Repeater {
                        model: [
                            { "label": "PET ♥", "action": "pet" },
                            { "label": "YARN", "action": "play" },
                            { "label": "TREAT", "action": "treat" },
                            { "label": (overlayWin.companionItem && overlayWin.companionItem.manualNap) ? "WAKE" : "NAP", "action": "nap" }
                        ]

                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            implicitHeight: 24
                            radius: Tokens.radiusSm
                            color: actMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0
                            border.width: 1
                            border.color: actMouse.containsMouse ? Tokens.accent : Tokens.outlineSubtle

                            ThemedText {
                                anchors.centerIn: parent
                                text: parent.modelData.label
                                customSize: Tokens.fontMicro
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                color: Tokens.textPrimary
                            }

                            MouseArea {
                                id: actMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    overlayWin.menuOpen = false;
                                    overlayWin.interactCompanion(parent.modelData.action);
                                }
                            }
                        }
                    }
                }

                // Size 1x / 2x / 3x
                ThemedText {
                    text: "SIZE"
                    customSize: Tokens.fontMicro
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Tokens.textMuted
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: [1, 2, 3]

                        delegate: Rectangle {
                            required property int modelData
                            readonly property bool active: overlayWin.spriteScale === modelData

                            Layout.fillWidth: true
                            implicitHeight: 24
                            radius: Tokens.radiusSm
                            color: active ? Tokens.accent : (sizeMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0)
                            border.width: Tokens.outlineWidth
                            border.color: active ? Tokens.outlineContrast : Tokens.outlineSubtle

                            ThemedText {
                                anchors.centerIn: parent
                                text: parent.modelData + "x"
                                customSize: Tokens.fontMicro
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                color: parent.active ? Tokens.surface0 : Tokens.textPrimary
                            }

                            MouseArea {
                                id: sizeMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.playUiSound("ui-tick");
                                    SettingsService.companionScale = parent.modelData;
                                }
                            }
                        }
                    }
                }

                // Pill Backdrop & Lock Position toggles
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 26
                    radius: Tokens.radiusSm
                    color: bgToggleMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0
                    border.width: 1
                    border.color: overlayWin.useBackdrop ? Tokens.accent : Tokens.outlineSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8

                        ThemedText {
                            Layout.fillWidth: true
                            text: "Pill Backdrop"
                            customSize: Tokens.fontCaption - 1
                            font.bold: true
                            color: Tokens.textPrimary
                        }

                        ThemedText {
                            text: overlayWin.useBackdrop ? "ON" : "OFF"
                            customSize: Tokens.fontMicro
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: overlayWin.useBackdrop ? Tokens.accent : Tokens.textMuted
                        }
                    }

                    MouseArea {
                        id: bgToggleMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SettingsService.playUiSound("ui-tick");
                            SettingsService.companionPillBackdrop = !SettingsService.companionPillBackdrop;
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 26
                    radius: Tokens.radiusSm
                    color: lockMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0
                    border.width: 1
                    border.color: overlayWin.isLocked ? Tokens.accent : Tokens.outlineSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8

                        ThemedText {
                            Layout.fillWidth: true
                            text: "Lock Position"
                            customSize: Tokens.fontCaption - 1
                            font.bold: true
                            color: Tokens.textPrimary
                        }

                        ThemedText {
                            text: overlayWin.isLocked ? "LOCKED" : "OPEN"
                            customSize: Tokens.fontMicro
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: overlayWin.isLocked ? Tokens.accent : Tokens.textMuted
                        }
                    }

                    MouseArea {
                        id: lockMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SettingsService.playUiSound("ui-tick");
                            SettingsService.companionLocked = !SettingsService.companionLocked;
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Tokens.outlineSubtle
                }

                // Return to Island
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 28
                    radius: Tokens.radiusSm
                    color: dockMouse.containsMouse ? Tokens.accent : Tokens.surface0
                    border.width: Tokens.outlineWidth
                    border.color: dockMouse.containsMouse ? Tokens.outlineContrast : Tokens.outlineActive

                    ThemedText {
                        anchors.centerIn: parent
                        text: "Return to Island"
                        customSize: Tokens.fontCaption - 1
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        color: dockMouse.containsMouse ? Tokens.surface0 : Tokens.accent
                    }

                    MouseArea {
                        id: dockMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SettingsService.playUiSound("ui-tick");
                            overlayWin.menuOpen = false;
                            SettingsService.companionMode = "island";
                        }
                    }
                }
            }
        }
    }
}
