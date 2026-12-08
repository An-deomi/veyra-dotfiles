import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils

Item {
    id: root

    required property string noteId
    required property string title
    required property string content
    required property string mode
    required property string tint
    required property int posX
    required property int posY
    required property int noteWidth
    required property int noteHeight
    required property int index

    property real surfaceWidth: 1920
    property real surfaceHeight: 1080
    property bool dragging: false
    property bool resizing: false
    property bool syncingText: false
    property bool editingTitle: false

    readonly property bool editingText: titleField.activeFocus || bodyArea.activeFocus || addTaskField.activeFocus
    readonly property bool canDrag: DesktopWidgetsService.editMode || !SettingsService.desktopWidgetsLocked
    readonly property bool useShadows: !DisplayProfileService.gameModeActive
    readonly property string tintName: tint ? tint : "accent"
    readonly property string modeName: mode === "checklist" ? "checklist" : "note"

    // Four curated sticky-note palettes that look rich on both dark & light themes
    readonly property color rawTintColor: {
        if (tintName === "warm")
            return Qt.rgba(0.96, 0.75, 0.34, 1.0); // Warm Amber
        if (tintName === "complementary")
            return Qt.rgba(0.92, 0.46, 0.56, 1.0); // Editorial Rose
        if (tintName === "surface")
            return Qt.rgba(0.45, 0.78, 0.68, 1.0); // Calm Sage
        return Theme.accent;                       // Theme Accent
    }

    readonly property color tintAccentColor: ColorUtils.ensureContrast(rawTintColor, Theme.opaqueBg, 4.2)

    // Floor surface opacity so notes stay crisp & legible even without compositor blur
    readonly property real effectiveOpacity: Math.min(0.97, Math.max(0.76, 0.34 + SettingsService.desktopWidgetsOpacity * 0.64))

    readonly property color cardSurfaceColor: {
        const base = Theme._rawBg;
        const t = tintAccentColor;
        const mix = Theme.isDark ? 0.10 : 0.14;
        return Qt.rgba(
            base.r * (1 - mix) + t.r * mix,
            base.g * (1 - mix) + t.g * mix,
            base.b * (1 - mix) + t.b * mix,
            effectiveOpacity
        );
    }

    readonly property color headerBandColor: {
        const t = tintAccentColor;
        return Qt.rgba(t.r, t.g, t.b, Theme.isDark ? 0.16 : 0.20);
    }

    readonly property color cardBorderColor: {
        if (DesktopWidgetsService.editMode || root.editingText)
            return Qt.rgba(tintAccentColor.r, tintAccentColor.g, tintAccentColor.b, 0.85);
        return Qt.rgba(tintAccentColor.r, tintAccentColor.g, tintAccentColor.b, Theme.isDark ? 0.30 : 0.36);
    }

    readonly property color glassRim: Theme.isDark ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.55)
    readonly property color subtleControlFill: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.10 : 0.08)
    readonly property color subtleTextColor: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.62 : 0.58)
    readonly property color placeholderColor: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.45 : 0.48)

    readonly property var checklistItems: {
        const raw = root.content ? String(root.content) : "";
        const lines = raw === "" ? [] : raw.split("\n");
        const items = [];
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.trim() === "")
                continue;
            const checkedMatch = line.match(/^\s*-\s*\[[xX]\]\s*(.*)$/);
            if (checkedMatch) {
                items.push({ "checked": true, "text": checkedMatch[1] });
                continue;
            }
            const openMatch = line.match(/^\s*-\s*\[\s*\]\s*(.*)$/);
            if (openMatch) {
                items.push({ "checked": false, "text": openMatch[1] });
                continue;
            }
            items.push({ "checked": false, "text": line.trim() });
        }
        return items;
    }

    readonly property int completedCount: {
        let count = 0;
        for (let i = 0; i < checklistItems.length; i++) {
            if (checklistItems[i].checked)
                count += 1;
        }
        return count;
    }

    signal geometryReported()

    function setTint(nextTint) {
        DesktopWidgetsService.updateStickyNote(root.noteId, { "tint": nextTint });
    }

    function toggleMode() {
        bodySaveTimer.stop();
        if (modeName === "note" && bodyArea.text !== root.content)
            DesktopWidgetsService.updateStickyNote(root.noteId, { "content": bodyArea.text });
        const nextMode = modeName === "checklist" ? "note" : "checklist";
        DesktopWidgetsService.updateStickyNote(root.noteId, { "mode": nextMode });
    }

    function serializeChecklist(items) {
        const lines = [];
        for (let i = 0; i < items.length; i++)
            lines.push((items[i].checked ? "- [x] " : "- [ ] ") + items[i].text);
        return lines.join("\n");
    }

    function toggleChecklistItem(idx) {
        const items = checklistItems.slice();
        if (idx < 0 || idx >= items.length)
            return;
        items[idx] = { "checked": !items[idx].checked, "text": items[idx].text };
        DesktopWidgetsService.updateStickyNote(root.noteId, { "content": serializeChecklist(items) });
    }

    function removeChecklistItem(idx) {
        const items = checklistItems.slice();
        if (idx < 0 || idx >= items.length)
            return;
        items.splice(idx, 1);
        DesktopWidgetsService.updateStickyNote(root.noteId, { "content": serializeChecklist(items) });
    }

    function appendChecklistItem(text) {
        const clean = String(text || "").trim();
        if (clean === "")
            return;
        const items = checklistItems.slice();
        items.push({ "checked": false, "text": clean });
        DesktopWidgetsService.updateStickyNote(root.noteId, { "content": serializeChecklist(items) });
    }

    function syncTitleFromModel() {
        if (!titleField.activeFocus && titleField.text !== root.title) {
            syncingText = true;
            titleField.text = root.title;
            syncingText = false;
        }
    }

    function syncBodyFromModel() {
        if (!bodyArea.activeFocus && bodyArea.text !== root.content) {
            syncingText = true;
            bodyArea.text = root.content;
            syncingText = false;
        }
    }

    Component.onCompleted: {
        syncingText = true;
        titleField.text = root.title;
        bodyArea.text = root.content;
        syncingText = false;
        geometryReported();
    }

    Component.onDestruction: geometryReported()

    onTitleChanged: syncTitleFromModel()
    onContentChanged: syncBodyFromModel()
    onXChanged: geometryReported()
    onYChanged: geometryReported()
    onWidthChanged: geometryReported()
    onHeightChanged: geometryReported()
    onVisibleChanged: geometryReported()
    onIndexChanged: geometryReported()

    x: dragging ? x : Math.max(0, Math.min(Math.max(0, surfaceWidth - width), posX))
    y: dragging ? y : Math.max(0, Math.min(Math.max(0, surfaceHeight - height), posY))
    width: resizing ? width : Math.max(240, noteWidth)
    height: resizing ? height : Math.max(184, noteHeight)

    HoverHandler {
        id: cardHover
    }

    Timer {
        id: bodySaveTimer

        interval: 180
        repeat: false
        onTriggered: {
            if (!root.syncingText && root.modeName === "note")
                DesktopWidgetsService.updateStickyNote(root.noteId, { "content": bodyArea.text });
        }
    }

    // Soft outer lift off the wallpaper
    RectangularShadow {
        anchors.fill: noteCard
        visible: root.useShadows
        radius: noteCard.radius
        blur: 24
        spread: 0.08
        offset: Qt.vector2d(0, 7)
        color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.56 : 0.24)
    }

    // Card surface
    Rectangle {
        id: noteCard

        anchors.fill: parent
        radius: 18
        color: root.cardSurfaceColor
        border.width: (DesktopWidgetsService.editMode || root.editingText) ? 1.5 : 1
        border.color: root.cardBorderColor

        // Subtle tinted header pill inset cleanly inside the rounded frame
        Rectangle {
            id: headerTintBg

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 5
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            height: 38
            radius: 13
            color: root.headerBandColor
        }

        // Top specular glass rim highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: 1
            color: root.glassRim
        }
    }

    // ── PINNED HEADER (anchored explicitly at top — never shifts or stretches) ─
    Item {
        id: headerBar

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 5
        anchors.leftMargin: 13
        anchors.rightMargin: 10
        height: 38

        // Drag / double-click-to-rename title region
        Item {
            id: headerDragBox

            anchors.left: parent.left
            anchors.right: headerActions.left
            anchors.rightMargin: 6
            anchors.top: parent.top
            anchors.bottom: parent.bottom

            Row {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Rectangle {
                    width: 8
                    height: 8
                    radius: 4
                    color: root.tintAccentColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                ThemedText {
                    id: titleDisplay

                    visible: !root.editingTitle
                    width: Math.max(40, parent.width - (progressPill.visible ? progressPill.width + 24 : 18))
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.title || "Note"
                    customSize: 13
                    font.weight: Font.Bold
                    color: Theme.fg
                    elide: Text.ElideRight
                }

                TextInput {
                    id: titleField

                    visible: root.editingTitle
                    width: Math.max(40, parent.width - 18)
                    anchors.verticalCenter: parent.verticalCenter
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(13 * SettingsService.fontScale)
                    font.weight: Font.Bold
                    color: Theme.fg
                    selectionColor: Theme.accent
                    selectedTextColor: ColorUtils.isDark(Theme.accent) ? "#ffffff" : Theme.opaqueBg
                    selectByMouse: true
                    clip: true
                    onTextEdited: {
                        if (!root.syncingText)
                            DesktopWidgetsService.updateStickyNote(root.noteId, { "title": text });
                    }
                    onAccepted: focus = false
                    onActiveFocusChanged: {
                        if (!activeFocus)
                            root.editingTitle = false;
                    }
                    Keys.onEscapePressed: focus = false
                }

                Rectangle {
                    id: progressPill

                    visible: root.modeName === "checklist" && root.checklistItems.length > 0 && !root.editingTitle
                    anchors.verticalCenter: parent.verticalCenter
                    width: progressLbl.implicitWidth + 10
                    height: 18
                    radius: 9
                    color: Qt.rgba(root.tintAccentColor.r, root.tintAccentColor.g, root.tintAccentColor.b, 0.22)

                    ThemedText {
                        id: progressLbl
                        anchors.centerIn: parent
                        text: root.completedCount + "/" + root.checklistItems.length
                        customSize: 9
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: root.tintAccentColor
                    }
                }
            }

            MouseArea {
                id: headerDragArea

                property real startGlobalX: 0
                property real startGlobalY: 0
                property real originX: 0
                property real originY: 0

                anchors.fill: parent
                visible: !root.editingTitle
                cursorShape: root.dragging ? Qt.ClosedHandCursor : (root.canDrag ? Qt.OpenHandCursor : Qt.PointingHandCursor)
                onPressed: (mouse) => {
                    if (!root.canDrag)
                        return;
                    const pt = mapToItem(root.parent, mouse.x, mouse.y);
                    startGlobalX = pt.x;
                    startGlobalY = pt.y;
                    originX = root.x;
                    originY = root.y;
                    root.dragging = true;
                    DesktopWidgetsService.activeDragCount += 1;
                }
                onPositionChanged: (mouse) => {
                    if (!root.dragging)
                        return;
                    const pt = mapToItem(root.parent, mouse.x, mouse.y);
                    root.x = Math.max(0, Math.min(Math.max(0, root.surfaceWidth - root.width), originX + (pt.x - startGlobalX)));
                    root.y = Math.max(0, Math.min(Math.max(0, root.surfaceHeight - root.height), originY + (pt.y - startGlobalY)));
                }
                onReleased: {
                    if (!root.dragging)
                        return;
                    const sx = Math.max(0, Math.min(Math.max(0, root.surfaceWidth - root.width), DesktopWidgetsService.snap(root.x)));
                    const sy = Math.max(0, Math.min(Math.max(0, root.surfaceHeight - root.height), DesktopWidgetsService.snap(root.y)));
                    root.x = sx;
                    root.y = sy;
                    DesktopWidgetsService.updateStickyNote(root.noteId, { "posX": sx, "posY": sy });
                    root.dragging = false;
                    DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
                }
                onCanceled: {
                    if (root.dragging) {
                        root.dragging = false;
                        DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
                    }
                }
                onDoubleClicked: {
                    if (root.dragging) {
                        root.dragging = false;
                        DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
                    }
                    root.editingTitle = true;
                    Qt.callLater(() => {
                        titleField.forceActiveFocus();
                        titleField.selectAll();
                    });
                }
            }
        }

        // Right-aligned header actions
        Row {
            id: headerActions

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            opacity: (cardHover.hovered || DesktopWidgetsService.editMode || root.editingText) ? 1.0 : 0.65

            Behavior on opacity {
                NumberAnimation { duration: Constants.animFast }
            }

            // Toggle Note / Checklist
            Rectangle {
                width: 24
                height: 24
                radius: 8
                color: modeHover.hovered ? root.subtleControlFill : "transparent"

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.modeName === "checklist" ? "square-rounded-check-filled" : "square-rounded-check"
                    iconSize: 13
                    flat: true
                    iconColor: (root.modeName === "checklist" || modeHover.hovered) ? root.tintAccentColor : root.subtleTextColor
                }

                HoverHandler { id: modeHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.toggleMode() }
            }

            // Add another sticky note
            Rectangle {
                visible: DesktopWidgetsService.noteCount < DesktopWidgetsService.maxStickyNotes
                width: 24
                height: 24
                radius: 8
                color: addHover.hovered ? root.subtleControlFill : "transparent"

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "plus"
                    iconSize: 13
                    flat: true
                    iconColor: addHover.hovered ? root.tintAccentColor : root.subtleTextColor
                }

                HoverHandler { id: addHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: DesktopWidgetsService.addStickyNote() }
            }

            // Delete this sticky note
            Rectangle {
                width: 24
                height: 24
                radius: 8
                color: delHover.hovered ? root.subtleControlFill : "transparent"

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "x"
                    iconSize: 12
                    flat: true
                    iconColor: delHover.hovered ? root.tintAccentColor : root.subtleTextColor
                }

                HoverHandler { id: delHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: DesktopWidgetsService.deleteStickyNote(root.noteId) }
            }
        }
    }

    // ── MAIN CONTENT AREA (fills strictly between headerBar and footerBar) ───
    Item {
        id: bodyContainer

        anchors.top: headerBar.bottom
        anchors.bottom: footerBar.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 8
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.bottomMargin: 4
        clip: true

        // NOTE MODE
        Item {
            visible: root.modeName === "note"
            anchors.fill: parent

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: bodyArea.forceActiveFocus()
            }

            ScrollView {
                anchors.fill: parent
                contentWidth: availableWidth
                clip: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                TextArea {
                    id: bodyArea

                    width: parent.width
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(13 * SettingsService.fontScale)
                    color: Theme.fg
                    placeholderText: "Write a note…"
                    placeholderTextColor: root.placeholderColor
                    selectionColor: root.tintAccentColor
                    selectedTextColor: ColorUtils.isDark(root.tintAccentColor) ? "#ffffff" : Theme.opaqueBg
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    background: null
                    padding: 2
                    topPadding: 2
                    leftPadding: 2
                    rightPadding: 4
                    onTextChanged: {
                        if (!root.syncingText && root.modeName === "note")
                            bodySaveTimer.restart();
                    }
                    onActiveFocusChanged: {
                        if (!activeFocus && bodySaveTimer.running) {
                            bodySaveTimer.stop();
                            DesktopWidgetsService.updateStickyNote(root.noteId, { "content": text });
                        }
                    }
                    Keys.onEscapePressed: focus = false
                }
            }
        }

        // CHECKLIST MODE
        Item {
            visible: root.modeName === "checklist"
            anchors.fill: parent

            ScrollView {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: addTaskBox.top
                anchors.bottomMargin: 6
                contentWidth: availableWidth
                clip: true
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

                Column {
                    width: parent.width
                    spacing: 4

                    Repeater {
                        model: root.checklistItems

                        delegate: Rectangle {
                            id: taskRow

                            required property var modelData
                            required property int index

                            width: parent ? parent.width : 200
                            height: Math.max(28, taskLbl.implicitHeight + 10)
                            radius: 8
                            color: rowHover.hovered
                                ? root.subtleControlFill
                                : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.04 : 0.05)

                            HoverHandler { id: rowHover }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                spacing: 8

                                SvgIcon {
                                    icon: taskRow.modelData.checked ? "square-rounded-check-filled" : "square-rounded-check"
                                    iconSize: 15
                                    flat: true
                                    iconColor: taskRow.modelData.checked ? root.tintAccentColor : root.subtleTextColor

                                    TapHandler { onTapped: root.toggleChecklistItem(taskRow.index) }
                                }

                                ThemedText {
                                    id: taskLbl

                                    Layout.fillWidth: true
                                    text: taskRow.modelData.text
                                    customSize: 12
                                    wrapMode: Text.Wrap
                                    font.strikeout: taskRow.modelData.checked
                                    color: taskRow.modelData.checked ? root.subtleTextColor : Theme.fg
                                    opacity: taskRow.modelData.checked ? 0.72 : 1.0

                                    TapHandler { onTapped: root.toggleChecklistItem(taskRow.index) }
                                }

                                Rectangle {
                                    visible: rowHover.hovered
                                    width: 18
                                    height: 18
                                    radius: 9
                                    color: rmHover.hovered ? root.subtleControlFill : "transparent"

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: "x"
                                        iconSize: 10
                                        flat: true
                                        iconColor: rmHover.hovered ? root.tintAccentColor : root.subtleTextColor
                                    }

                                    HoverHandler { id: rmHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: root.removeChecklistItem(taskRow.index) }
                                }
                            }
                        }
                    }

                    ThemedText {
                        visible: root.checklistItems.length === 0
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: 14
                        text: "No tasks yet — add one below"
                        customSize: 11
                        color: root.placeholderColor
                    }
                }
            }

            Rectangle {
                id: addTaskBox

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 30
                radius: 9
                color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, Theme.isDark ? 0.45 : 0.22)
                border.width: addTaskField.activeFocus ? 1.5 : 1
                border.color: addTaskField.activeFocus
                    ? root.tintAccentColor
                    : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14)

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.IBeamCursor
                    onClicked: addTaskField.forceActiveFocus()
                }

                TextField {
                    id: addTaskField

                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(11.5 * SettingsService.fontScale)
                    color: Theme.fg
                    placeholderText: "+ Add task…"
                    placeholderTextColor: root.placeholderColor
                    selectionColor: root.tintAccentColor
                    selectedTextColor: ColorUtils.isDark(root.tintAccentColor) ? "#ffffff" : Theme.opaqueBg
                    background: null
                    padding: 0
                    verticalAlignment: TextInput.AlignVCenter
                    onAccepted: {
                        root.appendChecklistItem(text);
                        text = "";
                        addTaskField.forceActiveFocus();
                    }
                    Keys.onEscapePressed: focus = false
                }
            }
        }
    }

    // ── CALM FOOTER BAR (Color palette dots + subtle mode hint + resize grip) ─
    Item {
        id: footerBar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14
        anchors.rightMargin: 10
        anchors.bottomMargin: 8
        height: 20

        // 4 clickable tint swatches (subtle at rest, vivid on hover)
        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            opacity: (cardHover.hovered || DesktopWidgetsService.editMode) ? 0.95 : 0.38

            Behavior on opacity {
                NumberAnimation { duration: Constants.animFast }
            }

            Repeater {
                model: [
                    { name: "accent", col: Theme.accent },
                    { name: "warm", col: Qt.rgba(0.96, 0.75, 0.34, 1.0) },
                    { name: "complementary", col: Qt.rgba(0.92, 0.46, 0.56, 1.0) },
                    { name: "surface", col: Qt.rgba(0.45, 0.78, 0.68, 1.0) }
                ]

                delegate: Item {
                    required property var modelData
                    readonly property bool selected: root.tintName === modelData.name

                    width: 14
                    height: 14

                    Rectangle {
                        anchors.centerIn: parent
                        width: selected ? 11 : 8
                        height: selected ? 11 : 8
                        radius: width / 2
                        color: modelData.col
                        border.width: selected ? 1.5 : 0
                        border.color: Theme.fg

                        Behavior on width { NumberAnimation { duration: Constants.animUltraFast } }
                        Behavior on height { NumberAnimation { duration: Constants.animUltraFast } }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.setTint(modelData.name) }
                }
            }
        }

        // Subtle helper label on hover
        ThemedText {
            anchors.right: resizeHandle.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: root.modeName === "checklist" ? "Checklist" : "Note"
            customSize: 10
            font.weight: Font.Medium
            color: root.subtleTextColor
            opacity: cardHover.hovered ? 0.75 : 0
            Behavior on opacity { NumberAnimation { duration: Constants.animFast } }
        }

        // Bottom-right resize grip
        Item {
            id: resizeHandle

            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 14
            height: 14

            Canvas {
                id: resizeGripCanvas

                anchors.fill: parent
                opacity: (resizeHover.hovered || root.resizing) ? 0.92 : (cardHover.hovered ? 0.55 : 0.22)
                Connections {
                    target: root
                    function onTintAccentColorChanged() {
                        resizeGripCanvas.requestPaint();
                    }
                }
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    ctx.strokeStyle = root.tintAccentColor.toString();
                    ctx.lineWidth = 1.4;
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    ctx.moveTo(4, 11);
                    ctx.lineTo(11, 4);
                    ctx.moveTo(8, 11);
                    ctx.lineTo(11, 8);
                    ctx.stroke();
                }

                Behavior on opacity {
                    NumberAnimation { duration: Constants.animFast }
                }
            }

            HoverHandler { id: resizeHover; cursorShape: Qt.SizeFDiagCursor }

            MouseArea {
                property real startGlobalX: 0
                property real startGlobalY: 0
                property real originW: 0
                property real originH: 0

                anchors.fill: parent
                cursorShape: Qt.SizeFDiagCursor
                onPressed: (mouse) => {
                    const pt = mapToItem(root.parent, mouse.x, mouse.y);
                    startGlobalX = pt.x;
                    startGlobalY = pt.y;
                    originW = root.width;
                    originH = root.height;
                    root.resizing = true;
                    DesktopWidgetsService.activeDragCount += 1;
                }
                onPositionChanged: (mouse) => {
                    if (!root.resizing)
                        return;
                    const pt = mapToItem(root.parent, mouse.x, mouse.y);
                    root.width = Math.max(240, Math.min(460, originW + (pt.x - startGlobalX)));
                    root.height = Math.max(184, Math.min(480, originH + (pt.y - startGlobalY)));
                }
                onReleased: {
                    if (!root.resizing)
                        return;
                    const finalW = Math.max(240, Math.min(460, Math.round(root.width)));
                    const finalH = Math.max(184, Math.min(480, Math.round(root.height)));
                    root.width = finalW;
                    root.height = finalH;
                    DesktopWidgetsService.updateStickyNote(root.noteId, { "noteWidth": finalW, "noteHeight": finalH });
                    root.resizing = false;
                    DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
                }
                onCanceled: {
                    if (root.resizing) {
                        root.resizing = false;
                        DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
                    }
                }
            }
        }
    }
}
