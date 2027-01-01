import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Full-screen unlocked Lock Screen Layout Editor (Noctalia-inspired).
// Mounted inside a LazyLoader ONLY while LockScreenWidgetRegistry.editorOpen && !locked,
// incurring zero RAM/CPU overhead when closed.
PanelWindow {
    id: editorWin

    property bool gridSnap: true
    property bool addPickerOpen: false
    property bool inspectorOpen: false
    property bool showCenterGuideX: false
    property bool showCenterGuideY: false

    readonly property string activeScreenName: (editorWin.screen && editorWin.screen.name)
        ? String(editorWin.screen.name)
        : LockScreenWidgetRegistry.defaultScreenName()

    function clearGuides() {
        showCenterGuideX = false;
        showCenterGuideY = false;
    }

    function computeSnap(rawX, rawY, w, h) {
        let nx = rawX;
        let ny = rawY;
        const grid = 16;
        const cx = nx + w / 2;
        const cy = ny + h / 2;
        const midX = editorWin.width / 2;
        const midY = editorWin.height / 2;

        if (Math.abs(cx - midX) <= 14) {
            nx = Math.round(midX - w / 2);
            showCenterGuideX = true;
        } else {
            nx = Math.round(nx / grid) * grid;
            showCenterGuideX = false;
        }

        if (Math.abs(cy - midY) <= 14) {
            ny = Math.round(midY - h / 2);
            showCenterGuideY = true;
        } else {
            ny = Math.round(ny / grid) * grid;
            showCenterGuideY = false;
        }

        nx = Math.max(0, Math.min(Math.max(0, editorWin.width - w), nx));
        ny = Math.max(0, Math.min(Math.max(0, editorWin.height - h), ny));
        return { "x": nx, "y": ny };
    }

    color: Theme.opaqueBg
    surfaceFormat.opaque: true
    visible: true

    WlrLayershell.namespace: "veyra-lockscreen-editor"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    Item {
        id: rootCanvas

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: {
            if (editorWin.addPickerOpen || editorWin.inspectorOpen) {
                editorWin.addPickerOpen = false;
                editorWin.inspectorOpen = false;
            } else {
                LockScreenWidgetRegistry.closeEditor();
            }
        }

        // Live lock-screen wallpaper + blur + dim preview
        Background {
            id: previewBg

            anchors.fill: parent
        }

        // Subtle snap-grid dots when gridSnap is active
        Canvas {
            anchors.fill: parent
            visible: editorWin.gridSnap
            opacity: 0.16
            onPaint: {
                const ctx = getContext("2d");
                if (!ctx)
                    return;
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = Tokens.textPrimary.toString();
                for (let y = 32; y < height; y += 32) {
                    for (let x = 32; x < width; x += 32) {
                        ctx.fillRect(x, y, 2, 2);
                    }
                }
            }
        }

        // Primary center alignment guides (shown while snapping to screen center)
        Rectangle {
            visible: editorWin.showCenterGuideX
            x: Math.round(parent.width / 2)
            y: 0
            width: 2
            height: parent.height
            color: Tokens.accent
            opacity: 0.85
            z: 40
        }
        Rectangle {
            visible: editorWin.showCenterGuideY
            x: 0
            y: Math.round(parent.height / 2)
            width: parent.width
            height: 2
            color: Tokens.accent
            opacity: 0.85
            z: 40
        }

        // Corner status preview
        TopLeftGroup {
            visible: SettingsService.lockScreenShowCornerStatus
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: Constants.size2Xl
            opacity: 0.72
            z: 5
        }
        TopRightGroup {
            visible: SettingsService.lockScreenShowCornerStatus
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: Constants.size2Xl
            opacity: 0.72
            z: 5
        }

        // Bottom-right power pills preview
        LockPowerBar {
            visible: SettingsService.lockScreenShowPowerButtons
            previewMode: true
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: Constants.size2Xl
            opacity: 0.72
            z: 5
        }

        // Lock-screen plugin widgets in interactive edit mode
        LockScreenWidgetCanvas {
            id: widgetCanvas

            anchors.fill: parent
            visible: SettingsService.lockScreenShowWidgets
            screenName: editorWin.activeScreenName
            editorMode: true
            activeSurface: true
            gridSnap: editorWin.gridSnap
            snapFn: editorWin.computeSnap
            clearGuidesFn: editorWin.clearGuides
            z: 10
        }

        // Draggable ClockGroup preview
        Item {
            id: clockDragWrap

            property bool isDragging: false
            property real dragX: 0
            property real dragY: 0
            readonly property real baseX: SettingsService.lockScreenClockX >= 0
                ? Math.round(SettingsService.lockScreenClockX * rootCanvas.width - width / 2)
                : Math.round((rootCanvas.width - width) / 2)
            readonly property real baseY: SettingsService.lockScreenClockY >= 0
                ? Math.round(SettingsService.lockScreenClockY * rootCanvas.height - height / 2)
                : Math.round((rootCanvas.height - height - authDragWrap.height - (height > 0 ? Constants.size2Xl : 0)) / 2 - Constants.sizeLg)

            visible: clockPreview.implicitHeight > 0
            width: Math.max(220, clockPreview.implicitWidth + 24)
            height: Math.max(64, clockPreview.implicitHeight + 16)
            x: Math.max(0, Math.min(Math.max(0, rootCanvas.width - width), isDragging ? dragX : baseX))
            y: Math.max(0, Math.min(Math.max(0, rootCanvas.height - height), isDragging ? dragY : baseY))
            z: isDragging ? 35 : 20

            ClockGroup {
                id: clockPreview

                anchors.centerIn: parent
            }

            Rectangle {
                anchors.fill: parent
                radius: Tokens.radiusMd
                color: clockDragWrap.isDragging ? Qt.rgba(Tokens.accent.r, Tokens.accent.g, Tokens.accent.b, 0.14) : "transparent"
                border.width: 2
                border.color: clockDragWrap.isDragging ? Tokens.accent : Tokens.outlineActive

                Rectangle {
                    x: 8
                    y: -12
                    height: 20
                    width: clockTag.implicitWidth + 12
                    radius: Tokens.radiusSm
                    color: Tokens.surface0
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    ThemedText {
                        id: clockTag

                        anchors.centerIn: parent
                        text: SettingsService.lockScreenShowClock ? "CLOCK" : "STATUS BLOCK"
                        customSize: 9
                        font.bold: true
                        color: Tokens.textPrimary
                    }
                }

                MouseArea {
                    id: clockMouse

                    property real pX: 0
                    property real pY: 0
                    property real sX: 0
                    property real sY: 0

                    anchors.fill: parent
                    cursorShape: clockDragWrap.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: (mouse) => {
                        const pt = clockMouse.mapToItem(rootCanvas, mouse.x, mouse.y);
                        pX = pt.x;
                        pY = pt.y;
                        sX = clockDragWrap.x;
                        sY = clockDragWrap.y;
                        clockDragWrap.dragX = sX;
                        clockDragWrap.dragY = sY;
                        clockDragWrap.isDragging = true;
                    }
                    onPositionChanged: (mouse) => {
                        if (!clockDragWrap.isDragging)
                            return;
                        const pt = clockMouse.mapToItem(rootCanvas, mouse.x, mouse.y);
                        let nx = sX + (pt.x - pX);
                        let ny = sY + (pt.y - pY);
                        if (editorWin.gridSnap) {
                            const snapped = editorWin.computeSnap(nx, ny, clockDragWrap.width, clockDragWrap.height);
                            nx = snapped.x;
                            ny = snapped.y;
                        } else {
                            nx = Math.max(0, Math.min(Math.max(0, rootCanvas.width - clockDragWrap.width), nx));
                            ny = Math.max(0, Math.min(Math.max(0, rootCanvas.height - clockDragWrap.height), ny));
                        }
                        clockDragWrap.dragX = nx;
                        clockDragWrap.dragY = ny;
                    }
                    onReleased: {
                        if (!clockDragWrap.isDragging)
                            return;
                        const finalX = clockDragWrap.x;
                        const finalY = clockDragWrap.y;
                        clockDragWrap.isDragging = false;
                        editorWin.clearGuides();
                        if (rootCanvas.width > 0 && rootCanvas.height > 0) {
                            SettingsService.lockScreenClockX = Math.max(0, Math.min(1, Number(((finalX + clockDragWrap.width / 2) / rootCanvas.width).toFixed(4))));
                            SettingsService.lockScreenClockY = Math.max(0, Math.min(1, Number(((finalY + clockDragWrap.height / 2) / rootCanvas.height).toFixed(4))));
                        }
                    }
                }
            }
        }

        // Draggable Login Box (AuthBox) preview
        Item {
            id: authDragWrap

            property bool isDragging: false
            property real dragX: 0
            property real dragY: 0
            readonly property real baseX: SettingsService.lockScreenAuthX >= 0
                ? Math.round(SettingsService.lockScreenAuthX * rootCanvas.width - width / 2)
                : Math.round((rootCanvas.width - width) / 2)
            readonly property real baseY: SettingsService.lockScreenAuthY >= 0
                ? Math.round(SettingsService.lockScreenAuthY * rootCanvas.height - height / 2)
                : (clockDragWrap.visible
                    ? Math.round(clockDragWrap.baseY + clockDragWrap.height + Constants.size2Xl)
                    : Math.round((rootCanvas.height - height) / 2 - Constants.sizeLg))

            width: authPreview.implicitWidth
            height: authPreview.implicitHeight
            x: Math.max(0, Math.min(Math.max(0, rootCanvas.width - width), isDragging ? dragX : baseX))
            y: Math.max(0, Math.min(Math.max(0, rootCanvas.height - height), isDragging ? dragY : baseY))
            z: isDragging ? 35 : 22

            AuthBox {
                id: authPreview

                anchors.centerIn: parent
                backgroundItem: previewBg
                locked: false
                previewMode: true
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                radius: Tokens.radiusLg
                color: authDragWrap.isDragging ? Qt.rgba(Tokens.accent.r, Tokens.accent.g, Tokens.accent.b, 0.14) : "transparent"
                border.width: 2
                border.color: authDragWrap.isDragging ? Tokens.accent : Tokens.outlineActive

                Rectangle {
                    x: 8
                    y: -12
                    height: 20
                    width: authTag.implicitWidth + 12
                    radius: Tokens.radiusSm
                    color: Tokens.accent
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineContrast

                    ThemedText {
                        id: authTag

                        anchors.centerIn: parent
                        text: "LOGIN BOX · " + SettingsService.lockScreenAuthStyle.toUpperCase()
                        customSize: 9
                        font.bold: true
                        color: Tokens.surface0
                    }
                }

                MouseArea {
                    id: authMouse

                    property real pX: 0
                    property real pY: 0
                    property real sX: 0
                    property real sY: 0

                    anchors.fill: parent
                    cursorShape: authDragWrap.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: (mouse) => {
                        const pt = authMouse.mapToItem(rootCanvas, mouse.x, mouse.y);
                        pX = pt.x;
                        pY = pt.y;
                        sX = authDragWrap.x;
                        sY = authDragWrap.y;
                        authDragWrap.dragX = sX;
                        authDragWrap.dragY = sY;
                        authDragWrap.isDragging = true;
                    }
                    onPositionChanged: (mouse) => {
                        if (!authDragWrap.isDragging)
                            return;
                        const pt = authMouse.mapToItem(rootCanvas, mouse.x, mouse.y);
                        let nx = sX + (pt.x - pX);
                        let ny = sY + (pt.y - pY);
                        if (editorWin.gridSnap) {
                            const snapped = editorWin.computeSnap(nx, ny, authDragWrap.width, authDragWrap.height);
                            nx = snapped.x;
                            ny = snapped.y;
                        } else {
                            nx = Math.max(0, Math.min(Math.max(0, rootCanvas.width - authDragWrap.width), nx));
                            ny = Math.max(0, Math.min(Math.max(0, rootCanvas.height - authDragWrap.height), ny));
                        }
                        authDragWrap.dragX = nx;
                        authDragWrap.dragY = ny;
                    }
                    onReleased: {
                        if (!authDragWrap.isDragging)
                            return;
                        const finalX = authDragWrap.x;
                        const finalY = authDragWrap.y;
                        authDragWrap.isDragging = false;
                        editorWin.clearGuides();
                        if (rootCanvas.width > 0 && rootCanvas.height > 0) {
                            SettingsService.lockScreenAuthX = Math.max(0, Math.min(1, Number(((finalX + authDragWrap.width / 2) / rootCanvas.width).toFixed(4))));
                            SettingsService.lockScreenAuthY = Math.max(0, Math.min(1, Number(((finalY + authDragWrap.height / 2) / rootCanvas.height).toFixed(4))));
                        }
                    }
                }
            }
        }

        // Floating Neo-Cartoon Editor Toolbar (top-center)
        Item {
            id: toolbarWrap

            anchors.top: parent.top
            anchors.topMargin: 18
            anchors.horizontalCenter: parent.horizontalCenter
            width: toolbarRow.implicitWidth + 24
            height: 46
            z: 60

            Rectangle {
                x: 3
                y: 3
                width: parent.width
                height: parent.height
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                anchors.fill: parent
                radius: Tokens.radiusMd
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                RowLayout {
                    id: toolbarRow

                    anchors.centerIn: parent
                    spacing: 8

                    RowLayout {
                        spacing: 6
                        SvgIcon {
                            icon: "pixel-lock"
                            iconSize: 16
                            crisp: true
                            iconColor: Tokens.accent
                        }
                        ThemedText {
                            text: "LOCK EDITOR"
                            customSize: 11
                            font.bold: true
                            color: Tokens.textPrimary
                        }
                    }

                    Rectangle {
                        width: 1
                        height: 20
                        color: Tokens.outlineStrong
                    }

                    // + Add Widget button
                    Rectangle {
                        width: addBtnLabel.implicitWidth + 18
                        height: 30
                        radius: Tokens.radiusSm
                        color: editorWin.addPickerOpen ? Tokens.accent : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: editorWin.addPickerOpen ? Tokens.outlineContrast : Tokens.outlineStrong

                        ThemedText {
                            id: addBtnLabel

                            anchors.centerIn: parent
                            text: "+ Add Widget"
                            customSize: 11
                            font.bold: true
                            color: editorWin.addPickerOpen ? Tokens.surface0 : Tokens.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                editorWin.addPickerOpen = !editorWin.addPickerOpen;
                                if (editorWin.addPickerOpen)
                                    editorWin.inspectorOpen = false;
                            }
                        }
                    }

                    // Style & Inspector button
                    Rectangle {
                        width: styleBtnLabel.implicitWidth + 18
                        height: 30
                        radius: Tokens.radiusSm
                        color: editorWin.inspectorOpen ? Tokens.accent : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: editorWin.inspectorOpen ? Tokens.outlineContrast : Tokens.outlineStrong

                        ThemedText {
                            id: styleBtnLabel

                            anchors.centerIn: parent
                            text: "Inspector"
                            customSize: 11
                            font.bold: true
                            color: editorWin.inspectorOpen ? Tokens.surface0 : Tokens.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                editorWin.inspectorOpen = !editorWin.inspectorOpen;
                                if (editorWin.inspectorOpen)
                                    editorWin.addPickerOpen = false;
                            }
                        }
                    }

                    // Grid Snap toggle
                    Rectangle {
                        width: snapBtnLabel.implicitWidth + 16
                        height: 30
                        radius: Tokens.radiusSm
                        color: editorWin.gridSnap ? Tokens.surface2 : Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: editorWin.gridSnap ? Tokens.accent : Tokens.outlineStrong

                        ThemedText {
                            id: snapBtnLabel

                            anchors.centerIn: parent
                            text: editorWin.gridSnap ? "Snap: ON" : "Snap: OFF"
                            customSize: 11
                            font.bold: true
                            color: editorWin.gridSnap ? Tokens.textPrimary : Tokens.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                editorWin.gridSnap = !editorWin.gridSnap;
                                editorWin.clearGuides();
                            }
                        }
                    }

                    // Reset positions
                    Rectangle {
                        width: resetBtnLabel.implicitWidth + 16
                        height: 30
                        radius: Tokens.radiusSm
                        color: Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineStrong

                        ThemedText {
                            id: resetBtnLabel

                            anchors.centerIn: parent
                            text: "Reset Layout"
                            customSize: 11
                            font.bold: true
                            color: Tokens.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.resetLockScreenLayout();
                            }
                        }
                    }

                    // Done button
                    Rectangle {
                        width: doneBtnLabel.implicitWidth + 22
                        height: 30
                        radius: Tokens.radiusSm
                        color: Tokens.accent
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineContrast

                        ThemedText {
                            id: doneBtnLabel

                            anchors.centerIn: parent
                            text: "Done"
                            customSize: 11
                            font.bold: true
                            color: Tokens.surface0
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                LockScreenWidgetRegistry.closeEditor();
                            }
                        }
                    }
                }
            }
        }

        // Floating "+ Add Widget" Picker Drawer
        Rectangle {
            id: addPickerCard

            visible: editorWin.addPickerOpen
            anchors.top: toolbarWrap.bottom
            anchors.topMargin: 10
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 48, 520)
            height: Math.min(parent.height - 140, 340)
            radius: Tokens.radiusMd
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong
            z: 65

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    ThemedText {
                        text: "Add Veyra Widget to Lock Screen"
                        customSize: 13
                        font.bold: true
                        color: Tokens.textPrimary
                        Layout.fillWidth: true
                    }
                    ThemedText {
                        text: (PluginService.desktopWidgets ? PluginService.desktopWidgets.length : 0) + " installed"
                        customSize: 10
                        color: Tokens.textMuted
                    }
                }

                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    Flow {
                        width: addPickerCard.width - 36
                        spacing: 8

                        Repeater {
                            model: PluginService.desktopWidgets || []

                            delegate: Rectangle {
                                required property var modelData

                                width: Math.floor((addPickerCard.width - 48) / 2)
                                height: 54
                                radius: Tokens.radiusSm
                                color: widgetPickHover.containsMouse ? Tokens.surface2 : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: widgetPickHover.containsMouse ? Tokens.accent : Tokens.outlineStrong

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 10
                                    spacing: 10

                                    SvgIcon {
                                        icon: modelData.icon || "pixel-sparkles"
                                        iconSize: 20
                                        crisp: true
                                        iconColor: Tokens.accent
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        ThemedText {
                                            text: modelData.name || modelData.id
                                            customSize: 11
                                            font.bold: true
                                            color: Tokens.textPrimary
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        ThemedText {
                                            text: modelData.id
                                            customSize: 9
                                            color: Tokens.textMuted
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    ThemedText {
                                        text: "+"
                                        customSize: 16
                                        font.bold: true
                                        color: Tokens.accent
                                    }
                                }

                                MouseArea {
                                    id: widgetPickHover

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        SettingsService.playUiSound("ui-tick");
                                        SettingsService.lockScreenShowWidgets = true;
                                        LockScreenWidgetRegistry.addWidget(modelData.id, editorWin.activeScreenName, {});
                                        editorWin.addPickerOpen = false;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Floating Login Box & Layout Inspector
        Rectangle {
            id: inspectorCard

            visible: editorWin.inspectorOpen
            anchors.top: toolbarWrap.bottom
            anchors.topMargin: 10
            anchors.horizontalCenter: parent.horizontalCenter
            width: 340
            height: inspectorCol.implicitHeight + 28
            radius: Tokens.radiusMd
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong
            z: 65

            ColumnLayout {
                id: inspectorCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10

                ThemedText {
                    text: "Login Box & Layout Inspector"
                    customSize: 13
                    font.bold: true
                    color: Tokens.textPrimary
                }

                // Auth Style: Regular vs Compact
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    ThemedText {
                        text: "Box Style"
                        customSize: 11
                        color: Tokens.textMuted
                        Layout.fillWidth: true
                    }
                    Repeater {
                        model: [
                            { "id": "regular", "label": "Regular" },
                            { "id": "compact", "label": "Compact" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: SettingsService.lockScreenAuthStyle === modelData.id

                            width: 74
                            height: 26
                            radius: Tokens.radiusSm
                            color: active ? Tokens.accent : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: active ? Tokens.outlineContrast : Tokens.outlineStrong

                            ThemedText {
                                anchors.centerIn: parent
                                text: modelData.label
                                customSize: 10
                                font.bold: true
                                color: active ? Tokens.surface0 : Tokens.textPrimary
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.playUiSound("ui-tick");
                                    SettingsService.lockScreenAuthStyle = modelData.id;
                                }
                            }
                        }
                    }
                }

                // Card Opacity step row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    ThemedText {
                        text: "Card Opacity"
                        customSize: 11
                        color: Tokens.textMuted
                        Layout.fillWidth: true
                    }
                    Rectangle {
                        width: 26
                        height: 24
                        radius: Tokens.radiusSm
                        color: Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineStrong
                        ThemedText { anchors.centerIn: parent; text: "-"; customSize: 12; font.bold: true; color: Tokens.textPrimary }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.lockScreenAuthOpacity = Math.max(0.25, Math.round((SettingsService.lockScreenAuthOpacity - 0.1) * 100) / 100);
                            }
                        }
                    }
                    ThemedText {
                        text: Math.round(SettingsService.lockScreenAuthOpacity * 100) + "%"
                        customSize: 11
                        font.bold: true
                        color: Tokens.textPrimary
                        Layout.preferredWidth: 40
                        horizontalAlignment: Text.AlignHCenter
                    }
                    Rectangle {
                        width: 26
                        height: 24
                        radius: Tokens.radiusSm
                        color: Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineStrong
                        ThemedText { anchors.centerIn: parent; text: "+"; customSize: 12; font.bold: true; color: Tokens.textPrimary }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.lockScreenAuthOpacity = Math.min(1.0, Math.round((SettingsService.lockScreenAuthOpacity + 0.1) * 100) / 100);
                            }
                        }
                    }
                }

                // Quick Visibility Toggles
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: [
                            { "key": "clock", "label": "Clock", "val": SettingsService.lockScreenShowClock },
                            { "key": "mascot", "label": "Mascot", "val": SettingsService.lockScreenShowMascot },
                            { "key": "corners", "label": "Corner HUD", "val": SettingsService.lockScreenShowCornerStatus },
                            { "key": "widgets", "label": "Widgets", "val": SettingsService.lockScreenShowWidgets }
                        ]
                        delegate: Rectangle {
                            required property var modelData

                            Layout.fillWidth: true
                            height: 28
                            radius: Tokens.radiusSm
                            color: modelData.val ? Tokens.surface2 : Tokens.surface1
                            border.width: Tokens.outlineWidth
                            border.color: modelData.val ? Tokens.accent : Tokens.outlineStrong

                            ThemedText {
                                anchors.centerIn: parent
                                text: modelData.label + ": " + (modelData.val ? "ON" : "OFF")
                                customSize: 10
                                font.bold: true
                                color: modelData.val ? Tokens.textPrimary : Tokens.textMuted
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    SettingsService.playUiSound("ui-tick");
                                    if (modelData.key === "clock")
                                        SettingsService.lockScreenShowClock = !SettingsService.lockScreenShowClock;
                                    else if (modelData.key === "mascot")
                                        SettingsService.lockScreenShowMascot = !SettingsService.lockScreenShowMascot;
                                    else if (modelData.key === "corners")
                                        SettingsService.lockScreenShowCornerStatus = !SettingsService.lockScreenShowCornerStatus;
                                    else if (modelData.key === "widgets")
                                        SettingsService.lockScreenShowWidgets = !SettingsService.lockScreenShowWidgets;
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true
                        height: 28
                        radius: Tokens.radiusSm
                        color: SettingsService.lockScreenShowPowerButtons ? Tokens.surface2 : Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: SettingsService.lockScreenShowPowerButtons ? Tokens.accent : Tokens.outlineStrong

                        ThemedText {
                            anchors.centerIn: parent
                            text: "Power Buttons: " + (SettingsService.lockScreenShowPowerButtons ? "ON" : "OFF")
                            customSize: 10
                            font.bold: true
                            color: SettingsService.lockScreenShowPowerButtons ? Tokens.textPrimary : Tokens.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.lockScreenShowPowerButtons = !SettingsService.lockScreenShowPowerButtons;
                            }
                        }
                    }
                }
            }
        }
    }
}
