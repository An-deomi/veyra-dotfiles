import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

PanelWindow {
    id: layerRoot

    property bool gameMode: false
    property bool onGamingWorkspace: false

    // Reactive mask rectangles for up to 6 sticky notes (Quickshell Region children
    // do not track Repeater.itemAt() reactively).
    property rect sRect0: Qt.rect(0, 0, 0, 0)
    property rect sRect1: Qt.rect(0, 0, 0, 0)
    property rect sRect2: Qt.rect(0, 0, 0, 0)
    property rect sRect3: Qt.rect(0, 0, 0, 0)
    property rect sRect4: Qt.rect(0, 0, 0, 0)
    property rect sRect5: Qt.rect(0, 0, 0, 0)

    readonly property bool hasVisibleWidget: SettingsService.desktopClockEnabled
        || SettingsService.desktopCalendarEnabled
        || (SettingsService.desktopStickyNotesEnabled && DesktopWidgetsService.noteCount > 0)
        || DesktopWidgetsService.editMode

    function syncStickyMasks() {
        const rects = [
            Qt.rect(0, 0, 0, 0),
            Qt.rect(0, 0, 0, 0),
            Qt.rect(0, 0, 0, 0),
            Qt.rect(0, 0, 0, 0),
            Qt.rect(0, 0, 0, 0),
            Qt.rect(0, 0, 0, 0)
        ];
        if (SettingsService.desktopStickyNotesEnabled) {
            const cnt = Math.min(6, stickyRepeater.count);
            for (let i = 0; i < cnt; i++) {
                const it = stickyRepeater.itemAt(i);
                if (it && it.visible && it.width > 0 && it.height > 0)
                    rects[i] = Qt.rect(it.x, it.y, it.width, it.height);
            }
        }
        sRect0 = rects[0];
        sRect1 = rects[1];
        sRect2 = rects[2];
        sRect3 = rects[3];
        sRect4 = rects[4];
        sRect5 = rects[5];
    }

    Connections {
        target: SettingsService
        function onDesktopStickyNotesEnabledChanged() {
            Qt.callLater(layerRoot.syncStickyMasks);
        }
    }

    visible: SettingsService.settingsLoaded
        && SettingsService.desktopWidgetsEnabled
        && !gameMode
        && !onGamingWorkspace
        && hasVisibleWidget

    surfaceFormat.opaque: false
    color: "transparent"
    // Keep OnDemand keyboard focus enabled on this Bottom-layer surface so the
    // first click inside any sticky note or calendar reminder focuses immediately,
    // while empty wallpaper clicks still pass through via the Region mask.
    focusable: true

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "veyra-desktop-widgets"

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Static Region children keep clickable masks exact while letting empty desktop pass clicks through.
    mask: Region {
        Region {
            x: 0
            y: 0
            width: (DesktopWidgetsService.editMode || DesktopWidgetsService.activeDragCount > 0) ? layerRoot.width : 0
            height: (DesktopWidgetsService.editMode || DesktopWidgetsService.activeDragCount > 0) ? layerRoot.height : 0
        }
        Region {
            x: SettingsService.desktopClockEnabled ? clockWidget.x : 0
            y: SettingsService.desktopClockEnabled ? clockWidget.y : 0
            width: SettingsService.desktopClockEnabled ? clockWidget.width : 0
            height: SettingsService.desktopClockEnabled ? clockWidget.height : 0
        }
        Region {
            x: SettingsService.desktopCalendarEnabled ? calendarWidget.x : 0
            y: SettingsService.desktopCalendarEnabled ? calendarWidget.y : 0
            width: SettingsService.desktopCalendarEnabled ? calendarWidget.width : 0
            height: SettingsService.desktopCalendarEnabled ? calendarWidget.height : 0
        }
        Region {
            x: layerRoot.sRect0.x
            y: layerRoot.sRect0.y
            width: layerRoot.sRect0.width
            height: layerRoot.sRect0.height
        }
        Region {
            x: layerRoot.sRect1.x
            y: layerRoot.sRect1.y
            width: layerRoot.sRect1.width
            height: layerRoot.sRect1.height
        }
        Region {
            x: layerRoot.sRect2.x
            y: layerRoot.sRect2.y
            width: layerRoot.sRect2.width
            height: layerRoot.sRect2.height
        }
        Region {
            x: layerRoot.sRect3.x
            y: layerRoot.sRect3.y
            width: layerRoot.sRect3.width
            height: layerRoot.sRect3.height
        }
        Region {
            x: layerRoot.sRect4.x
            y: layerRoot.sRect4.y
            width: layerRoot.sRect4.width
            height: layerRoot.sRect4.height
        }
        Region {
            x: layerRoot.sRect5.x
            y: layerRoot.sRect5.y
            width: layerRoot.sRect5.width
            height: layerRoot.sRect5.height
        }
        Region {
            x: DesktopWidgetsService.editMode ? editToolbar.x : 0
            y: DesktopWidgetsService.editMode ? editToolbar.y : 0
            width: DesktopWidgetsService.editMode ? editToolbar.width : 0
            height: DesktopWidgetsService.editMode ? editToolbar.height : 0
        }
    }

    Item {
        id: surface

        anchors.fill: parent
        focus: DesktopWidgetsService.editMode

        Keys.onEscapePressed: {
            if (DesktopWidgetsService.editMode)
                DesktopWidgetsService.editMode = false;
        }

        // Subtle edit-mode grid backdrop
        Rectangle {
            anchors.fill: parent
            visible: DesktopWidgetsService.editMode
            color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, 0.28)

            Canvas {
                id: snapGridCanvas

                anchors.fill: parent
                visible: DesktopWidgetsService.editMode && SettingsService.desktopWidgetsSnapGrid
                opacity: 0.28
                onVisibleChanged: {
                    if (visible)
                        requestPaint();
                }
                onWidthChanged: {
                    if (visible)
                        requestPaint();
                }
                onHeightChanged: {
                    if (visible)
                        requestPaint();
                }
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const step = 32;
                    ctx.fillStyle = Theme.fg.toString();
                    for (let x = step; x < width; x += step) {
                        for (let y = step; y < height; y += step)
                            ctx.fillRect(x, y, 1.5, 1.5);
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: surface.forceActiveFocus()
            }
        }

        DesktopClockWidget {
            id: clockWidget

            visible: SettingsService.desktopClockEnabled
            surfaceWidth: surface.width
            surfaceHeight: surface.height
        }

        DesktopCalendarWidget {
            id: calendarWidget

            visible: SettingsService.desktopCalendarEnabled
            surfaceWidth: surface.width
            surfaceHeight: surface.height
        }

        Repeater {
            id: stickyRepeater

            model: DesktopWidgetsService.stickyNotesModel
            onCountChanged: Qt.callLater(layerRoot.syncStickyMasks)

            delegate: DesktopStickyNote {
                visible: SettingsService.desktopStickyNotesEnabled
                surfaceWidth: surface.width
                surfaceHeight: surface.height
                onGeometryReported: Qt.callLater(layerRoot.syncStickyMasks)
            }
        }

        // Floating Edit Layout Toolbar
        RectangularShadow {
            anchors.fill: editToolbar
            visible: DesktopWidgetsService.editMode && !DisplayProfileService.gameModeActive
            radius: editToolbar.radius
            blur: 22
            spread: 0.06
            offset: Qt.vector2d(0, 6)
            color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.55 : 0.26)
        }

        Rectangle {
            id: editToolbar

            visible: DesktopWidgetsService.editMode
            anchors.horizontalCenter: parent.horizontalCenter
            y: 56
            width: toolbarRow.implicitWidth + 24
            height: 42
            radius: 21
            color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, 0.92)
            border.width: 1.5
            border.color: Theme.accent

            RowLayout {
                id: toolbarRow

                anchors.centerIn: parent
                spacing: 8

                SvgIcon {
                    icon: "widgets"
                    iconSize: 15
                    flat: true
                    iconColor: Theme.accent
                }

                ThemedText {
                    text: "Edit Desktop"
                    customSize: 12
                    font.weight: Font.Bold
                    color: Theme.fg
                }

                Rectangle {
                    width: 1
                    height: 18
                    color: Chrome.borderColor
                }

                // + Sticky Note
                Rectangle {
                    enabled: DesktopWidgetsService.noteCount < DesktopWidgetsService.maxStickyNotes
                    opacity: enabled ? 1.0 : 0.45
                    implicitWidth: addNoteRow.implicitWidth + 14
                    implicitHeight: 28
                    radius: 14
                    color: addNoteHover.hovered ? Chrome.accentTint : Theme.bgSecondary
                    border.width: Chrome.borderWidth
                    border.color: addNoteHover.hovered ? Theme.accent : Chrome.borderColor

                    RowLayout {
                        id: addNoteRow
                        anchors.centerIn: parent
                        spacing: 4
                        SvgIcon { icon: "plus"; iconSize: 12; flat: true; iconColor: Theme.accent }
                        ThemedText { text: "Sticky Note"; customSize: 11; font.weight: Font.DemiBold }
                    }

                    HoverHandler { id: addNoteHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            SettingsService.desktopStickyNotesEnabled = true;
                            DesktopWidgetsService.addStickyNote();
                        }
                    }
                }

                // Snap Grid toggle
                Rectangle {
                    implicitWidth: snapRow.implicitWidth + 14
                    implicitHeight: 28
                    radius: 14
                    color: SettingsService.desktopWidgetsSnapGrid ? Chrome.accentTintStrong : Theme.bgSecondary
                    border.width: Chrome.borderWidth
                    border.color: SettingsService.desktopWidgetsSnapGrid ? Theme.accent : Chrome.borderColor

                    RowLayout {
                        id: snapRow
                        anchors.centerIn: parent
                        spacing: 4
                        SvgIcon {
                            icon: "sliders"
                            iconSize: 12
                            flat: true
                            iconColor: SettingsService.desktopWidgetsSnapGrid ? Theme.accent : Theme.muted
                        }
                        ThemedText {
                            text: "Snap Grid"
                            customSize: 11
                            font.weight: Font.DemiBold
                            color: SettingsService.desktopWidgetsSnapGrid ? Theme.accent : Theme.fg
                        }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: SettingsService.desktopWidgetsSnapGrid = !SettingsService.desktopWidgetsSnapGrid
                    }
                }

                // Reset Layout
                Rectangle {
                    implicitWidth: resetRow.implicitWidth + 14
                    implicitHeight: 28
                    radius: 14
                    color: resetHover.hovered ? Chrome.accentTint : Theme.bgSecondary
                    border.width: Chrome.borderWidth
                    border.color: resetHover.hovered ? Theme.accent : Chrome.borderColor

                    RowLayout {
                        id: resetRow
                        anchors.centerIn: parent
                        spacing: 4
                        SvgIcon { icon: "refresh"; iconSize: 12; flat: true; iconColor: Theme.fg }
                        ThemedText { text: "Reset"; customSize: 11; font.weight: Font.DemiBold }
                    }

                    HoverHandler { id: resetHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: DesktopWidgetsService.resetLayout(surface.width, surface.height)
                    }
                }

                // Done
                Rectangle {
                    implicitWidth: doneRow.implicitWidth + 16
                    implicitHeight: 28
                    radius: 14
                    color: Theme.accent

                    RowLayout {
                        id: doneRow
                        anchors.centerIn: parent
                        spacing: 4
                        SvgIcon {
                            icon: "check"
                            iconSize: 12
                            flat: true
                            iconColor: Theme.isDark ? Theme.opaqueBg : "#ffffff"
                        }
                        ThemedText {
                            text: "Done"
                            customSize: 11
                            font.weight: Font.Bold
                            color: Theme.isDark ? Theme.opaqueBg : "#ffffff"
                        }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: DesktopWidgetsService.editMode = false }
                }
            }
        }
    }
}
