import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Per-monitor bottom-layer host for user desktop widget plugins.
// Mounted inside a LazyLoader in shell.qml so it incurs zero idle cost when
// no desktop widgets are active.
Scope {
    id: root

    // Shared reactive media facade backed directly by Veyra's MprisService.
    // Prevents plugins from spawning duplicate playerctl processes.
    QtObject {
        id: sharedMediaApi

        readonly property var activePlayer: MprisService.activePlayer
        readonly property bool hasPlayer: MprisService.activePlayer !== null
        readonly property bool isPlaying: MprisService.isPlaying
        readonly property string playerName: MprisService.activePlayerName
        readonly property string trackTitle: activePlayer ? String(activePlayer.trackTitle || "") : ""
        readonly property string trackArtist: activePlayer ? String(activePlayer.trackArtist || "") : ""
        readonly property string trackAlbum: activePlayer ? String(activePlayer.trackAlbum || "") : ""
        readonly property string trackArtUrl: activePlayer ? String(activePlayer.trackArtUrl || "") : ""
        readonly property real position: activePlayer ? Number(activePlayer.position || 0) : 0
        readonly property real length: activePlayer ? Number(activePlayer.length || 0) : 0
        readonly property real progress: (length > 0 && Number.isFinite(position))
            ? Math.max(0, Math.min(1, position / length))
            : 0
        readonly property bool canControl: Boolean(activePlayer && activePlayer.canControl)
        readonly property bool canGoPrevious: Boolean(activePlayer && activePlayer.canGoPrevious)
        readonly property bool canGoNext: Boolean(activePlayer && activePlayer.canGoNext)
        readonly property bool canTogglePlaying: Boolean(activePlayer && activePlayer.canTogglePlaying)
        readonly property bool canSeek: Boolean(activePlayer && activePlayer.canSeek && length > 0)

        function togglePlaying() {
            if (activePlayer)
                activePlayer.togglePlaying();
        }

        function next() {
            if (activePlayer)
                activePlayer.next();
        }

        function previous() {
            if (activePlayer)
                activePlayer.previous();
        }

        function seek(seconds) {
            if (!activePlayer || !canSeek)
                return;
            const target = Math.max(0, Math.min(length, Number(seconds)));
            if (Number.isFinite(target))
                activePlayer.position = target;
        }

        function formatTime(seconds) {
            return MprisService.formatTime(seconds);
        }
    }

    // Shared Eco Visuals facade backed by SystemInfoService, SettingsService, and HyprlandService.
    QtObject {
        id: sharedEcoApi

        readonly property bool active: SystemInfoService.ecoVisualsActive
        readonly property string level: SettingsService.autoBatteryEcoLevel || "balanced"
        readonly property bool isMax: SystemInfoService.ecoVisualsActive && level === "max"
        readonly property string powerProfile: SystemInfoService.effectivePowerProfile
        readonly property bool powerSaver: powerProfile === "power-saver"
        readonly property bool animationsEnabled: HyprlandService.enableAnimations && !isMax
    }

    // Shared Cava audio spectrum facade backed by Veyra's single CavaService process.
    QtObject {
        id: sharedAudioApi

        readonly property var bars: CavaService.cavaData
        readonly property bool active: CavaService.isCavaActive
        readonly property bool hasSignal: CavaService.hasAudioSignal
        readonly property bool isPlaying: MprisService.isPlaying
        readonly property bool anyAudio: SettingsService.desktopCavaAnyAudio
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: screenWin

            required property var modelData
            readonly property string screenName: modelData && modelData.name ? String(modelData.name) : "default"
            readonly property var screenWidgets: {
                const _rev = DesktopWidgetRegistry.revision;
                return DesktopWidgetRegistry.widgetsForScreen(screenWin.screenName).slice();
            }

            property var widgetRegionList: []
            property bool menuOpen: false
            property int menuWidgetIndex: -1
            property real menuX: 0
            property real menuY: 0

            function rebuildRegions() {
                const next = [];
                for (let i = 0; i < widgetRepeater.count; i++) {
                    const item = widgetRepeater.itemAt(i);
                    if (item && item.widgetRegion)
                        next.push(item.widgetRegion);
                }
                screenWin.widgetRegionList = next;
            }

            function openContextMenu(idx, px, py) {
                menuWidgetIndex = idx;
                menuX = Math.max(12, Math.min(Math.max(12, screenWin.width - 212), px));
                menuY = Math.max(12, Math.min(Math.max(12, screenWin.height - 178), py));
                menuOpen = true;
            }

            screen: modelData
            surfaceFormat.opaque: false
            color: "transparent"
            focusable: false
            visible: screenWidgets.length > 0 || DesktopWidgetRegistry.editMode

            WlrLayershell.namespace: "veyra-desktop-widgets"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Region {
                id: activeWidgetsRegion

                regions: screenWin.widgetRegionList
            }

            // Null mask during editMode allows dragging anywhere; Region mask
            // keeps empty wallpaper 100% click-through in normal mode.
            mask: DesktopWidgetRegistry.editMode ? null : activeWidgetsRegion
            HyprlandWindow.visibleMask: DesktopWidgetRegistry.editMode ? null : activeWidgetsRegion

            Connections {
                target: DesktopWidgetRegistry
                function onEditModeChanged() {
                    if (!DesktopWidgetRegistry.editMode)
                        screenWin.menuOpen = false;
                }
            }

            Item {
                id: canvasRoot

                anchors.fill: parent

                // Dismiss context menu on background click in edit mode
                MouseArea {
                    anchors.fill: parent
                    z: 0
                    enabled: DesktopWidgetRegistry.editMode && screenWin.menuOpen
                    visible: enabled
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: screenWin.menuOpen = false
                }

                // Using count as model keeps DraggableDesktopWidget delegates alive across
                // position/scale/widgetData updates.
                Repeater {
                    id: widgetRepeater

                    model: screenWin.screenWidgets.length
                    onItemAdded: Qt.callLater(screenWin.rebuildRegions)
                    onItemRemoved: Qt.callLater(screenWin.rebuildRegions)
                    onCountChanged: Qt.callLater(screenWin.rebuildRegions)

                    delegate: DraggableDesktopWidget {
                        required property int index

                        screenName: screenWin.screenName
                        widgetIndex: index
                        instanceData: screenWin.screenWidgets[index] || null
                        mediaApi: sharedMediaApi
                        ecoApi: sharedEcoApi
                        audioApi: sharedAudioApi
                        screenWidth: screenWin.width
                        screenHeight: screenWin.height
                        onContextMenuRequested: (wIdx, sx, sy) => screenWin.openContextMenu(wIdx, sx, sy)
                    }
                }

                // Edit Mode top-center HUD pill
                Item {
                    id: editHud

                    visible: DesktopWidgetRegistry.editMode
                    z: 1500
                    anchors.top: parent.top
                    anchors.topMargin: 56
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitWidth: editHudRow.implicitWidth + 24
                    implicitHeight: 42 + Tokens.buttonShadowOffset

                    Rectangle {
                        x: 0
                        y: Tokens.buttonShadowOffset
                        width: parent.width
                        height: 42
                        radius: Tokens.radiusMd
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: 0
                        width: parent.width
                        height: 42
                        radius: Tokens.radiusMd
                        color: Tokens.surface0
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        RowLayout {
                            id: editHudRow

                            anchors.centerIn: parent
                            spacing: Tokens.spaceSm

                            SvgIcon {
                                icon: "pixel-layers"
                                crisp: true
                                iconSize: 15
                                iconColor: Tokens.accent
                                flat: true
                            }

                            ThemedText {
                                text: "WIDGET EDIT MODE · Drag to move · Corner handle to scale · Right-click for menu"
                                customSize: Tokens.fontCaption
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                color: Tokens.textPrimary
                            }

                            VeyraButton {
                                variant: "primary"
                                implicitHeight: 28
                                text: "Done"
                                onClicked: DesktopWidgetRegistry.editMode = false
                            }
                        }
                    }
                }

                // Right-click Neo-Cartoon context menu
                Item {
                    id: contextMenu

                    visible: DesktopWidgetRegistry.editMode && screenWin.menuOpen
                    z: 2000
                    x: screenWin.menuX
                    y: screenWin.menuY
                    width: 200
                    height: menuCol.implicitHeight + 16 + Tokens.cardShadowOffset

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
                            id: menuCol

                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 4

                            Repeater {
                                model: [
                                    { "id": "reset", "label": "Reset position/scale", "icon": "pixel-refresh", "danger": false },
                                    { "id": "raise", "label": "Raise", "icon": "pixel-chevron-down", "danger": false },
                                    { "id": "lower", "label": "Lower", "icon": "pixel-chevron-down", "danger": false },
                                    { "id": "remove", "label": "Remove", "icon": "pixel-trash", "danger": true }
                                ]

                                delegate: Rectangle {
                                    id: menuItem

                                    required property var modelData

                                    Layout.fillWidth: true
                                    implicitHeight: 32
                                    radius: Tokens.radiusSm
                                    color: itemMouse.containsMouse
                                        ? (modelData.danger ? Tokens.dangerTint : Tokens.surfaceAccentWarm)
                                        : "transparent"
                                    border.width: itemMouse.containsMouse ? Tokens.outlineWidth : 0
                                    border.color: modelData.danger ? Tokens.danger : Tokens.outlineActive

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        SvgIcon {
                                            icon: menuItem.modelData.icon
                                            crisp: true
                                            iconSize: 13
                                            flat: true
                                            rotation: menuItem.modelData.id === "raise" ? 180 : 0
                                            iconColor: menuItem.modelData.danger
                                                ? Tokens.danger
                                                : (itemMouse.containsMouse ? Tokens.accent : Tokens.textMuted)
                                        }

                                        ThemedText {
                                            Layout.fillWidth: true
                                            text: menuItem.modelData.label
                                            customSize: Tokens.fontCaption
                                            font.weight: Font.DemiBold
                                            color: menuItem.modelData.danger ? Tokens.danger : Tokens.textPrimary
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: itemMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const idx = screenWin.menuWidgetIndex;
                                            screenWin.menuOpen = false;
                                            if (menuItem.modelData.id === "reset")
                                                DesktopWidgetRegistry.resetWidget(screenWin.screenName, idx);
                                            else if (menuItem.modelData.id === "raise")
                                                DesktopWidgetRegistry.raiseWidget(screenWin.screenName, idx);
                                            else if (menuItem.modelData.id === "lower")
                                                DesktopWidgetRegistry.lowerWidget(screenWin.screenName, idx);
                                            else if (menuItem.modelData.id === "remove")
                                                DesktopWidgetRegistry.removeWidget(screenWin.screenName, idx);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
