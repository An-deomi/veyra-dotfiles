import QtQuick
import QtQuick.Layouts

// Native Veyra v2 Desktop Widget: Retro RPG Pixel Quest Log synced with todo.json.
// Pure QtQuick + QtQuick.Layouts + Canvas; zero qs.Core imports, zero
// Qt5Compat.GraphicalEffects, and zero extra background daemons.
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var colors: pluginApi ? pluginApi.colors : null
    readonly property var theme: pluginApi ? pluginApi.theme : null
    readonly property var eco: pluginApi ? pluginApi.eco : null
    readonly property var todos: pluginApi ? pluginApi.todos : null
    readonly property bool editMode: Boolean(pluginApi && pluginApi.editMode)
    readonly property bool ecoMax: Boolean(eco && eco.isMax)
    readonly property var widgetData: (pluginApi && pluginApi.widgetData && typeof pluginApi.widgetData === "object")
        ? pluginApi.widgetData
        : ({})

    // Live Matugen / Veyra palette with safe pre-injection defaults
    readonly property color colSurface0: tokens ? tokens.surface0 : (colors ? colors.opaqueBg : "#111018")
    readonly property color colSurface1: tokens ? tokens.surface1 : (colors ? colors.bgSecondary : "#1b1826")
    readonly property color colSurface2: tokens ? tokens.surface2 : (colors ? colors.bgTertiary : "#252136")
    readonly property color colSurfaceAccent: tokens ? tokens.surfaceAccentWarm : (colors ? colors.bgAccent : "#31244a")
    readonly property color colText: tokens ? tokens.textPrimary : (colors ? colors.fg : "#e8e3f5")
    readonly property color colMuted: tokens ? tokens.textMuted : (colors ? colors.muted : "#9c95b0")
    readonly property color colAccent: tokens ? tokens.accent : (colors ? colors.accent : "#a77ef5")
    readonly property color colAccentAlt: tokens ? tokens.accentComplementary : (colors ? colors.accentComplementary : "#f57eb6")
    readonly property color colOutline: tokens ? tokens.outlineStrong : (colors ? colors.border : "#5c5375")
    readonly property color colOutlineContrast: tokens ? tokens.outlineContrast : "#0b0910"
    readonly property color colShadow: tokens ? tokens.hardShadowColor : "#b8000000"
    readonly property string fontDisplay: tokens ? tokens.displayFontFamily : "monospace"
    readonly property string fontBody: tokens ? tokens.fontFamily : "sans-serif"

    // Persisted filter state ("all" | "open")
    property string filterMode: "all"

    readonly property int todoRevision: root.todos ? Number(root.todos.revision || 0) : 0
    readonly property var allItems: {
        const _rev = root.todoRevision;
        void _rev;
        if (!root.todos || !Array.isArray(root.todos.items))
            return [];
        return root.todos.items;
    }
    readonly property int totalCount: {
        const _rev = root.todoRevision;
        return (root.todos && Array.isArray(root.todos.items)) ? root.todos.items.length + (_rev * 0) : 0;
    }
    readonly property int doneCount: {
        const _rev = root.todoRevision;
        if (!root.todos || !Array.isArray(root.todos.items))
            return 0 + (_rev * 0);
        let c = 0;
        const list = root.todos.items;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].done)
                c += 1;
        }
        return c;
    }
    readonly property int openCount: Math.max(0, root.totalCount - root.doneCount)
    readonly property bool allCleared: root.totalCount > 0 && root.doneCount === root.totalCount
    readonly property real completionRatio: root.totalCount > 0 ? (root.doneCount / root.totalCount) : 0

    // Preserve original todo.json index so toggling under OPEN filter updates the exact entry.
    readonly property var visibleQuests: {
        const _rev = root.todoRevision;
        const list = (root.todos && Array.isArray(root.todos.items)) ? root.todos.items : [];
        const onlyOpen = root.filterMode === "open";
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (!item)
                continue;
            const done = Boolean(item.done);
            if (onlyOpen && done)
                continue;
            out.push({
                "origIndex": i,
                "text": String(item.text || ""),
                "done": done,
                "dueDate": String(item.dueDate || ""),
                "priority": String(item.priority || "normal")
            });
        }
        void _rev;
        return out;
    }

    implicitWidth: 260
    implicitHeight: 284

    function playSound(kind) {
        if (root.pluginApi && typeof root.pluginApi.playUiSound === "function")
            root.pluginApi.playUiSound(kind);
    }

    function persistData(patch) {
        if (root.pluginApi && typeof root.pluginApi.updateWidgetData === "function")
            root.pluginApi.updateWidgetData(patch);
    }

    function formatDue(value) {
        if (!value || value.length !== 10)
            return "";
        return value.substring(5, 7) + "/" + value.substring(8, 10);
    }

    function syncFromWidgetData() {
        const wd = (root.pluginApi && root.pluginApi.widgetData && typeof root.pluginApi.widgetData === "object")
            ? root.pluginApi.widgetData
            : root.widgetData;
        if (!wd || typeof wd !== "object")
            return;
        if (typeof wd.filter === "string") {
            const f = wd.filter.toLowerCase();
            if (f === "all" || f === "open")
                root.filterMode = f;
        }
    }

    function toggleFilter() {
        root.playSound("ui-tick");
        const next = root.filterMode === "open" ? "all" : "open";
        root.filterMode = next;
        root.persistData({ "filter": next });
    }

    function toggleQuest(origIndex, wasDone) {
        if (root.editMode || !root.todos || typeof root.todos.toggle !== "function")
            return;
        if (root.todos.toggle(origIndex))
            root.playSound(wasDone ? "ui-tick" : "fav-heart");
    }

    onPluginApiChanged: root.syncFromWidgetData()

    Connections {
        target: root.pluginApi
        function onWidgetDataChanged() {
            root.syncFromWidgetData();
        }
    }

    Component.onCompleted: {
        root.syncFromWidgetData();
    }

    HoverHandler {
        id: cardHover
    }

    // Hard-offset Neo-Cartoon shadow strictly inside declared 260x284 bounds
    Rectangle {
        x: 4
        y: 4
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colShadow
    }

    // Main RPG Quest Log chassis
    Rectangle {
        id: chassis

        x: 0
        y: 0
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colSurface1
        border.width: 2
        border.color: root.allCleared ? root.colAccent : root.colOutline

        // Pixel corner rivets
        Rectangle { x: 5; y: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 5; y: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { x: 5; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 5; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; width: 3; height: 3; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 8

            // Header Row: Pixel RPG emblem + ACTIVE QUESTS + count / hover filter pill
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 20
                spacing: 6

                Canvas {
                    id: emblemCanvas

                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                    smooth: false
                    antialiasing: false

                    Connections {
                        target: root
                        function onColAccentChanged() { emblemCanvas.requestPaint(); }
                        function onColAccentAltChanged() { emblemCanvas.requestPaint(); }
                        function onColTextChanged() { emblemCanvas.requestPaint(); }
                        function onAllClearedChanged() { emblemCanvas.requestPaint(); }
                    }

                    onAvailableChanged: {
                        if (available)
                            requestPaint();
                    }

                    onPaint: {
                        try {
                            const ctx = getContext("2d");
                            if (!ctx)
                                return;
                            ctx.clearRect(0, 0, width, height);
                            const acc = root.colAccent.toString();
                            const alt = root.colAccentAlt.toString();
                            const txt = root.colText.toString();
                            const ink = root.colOutlineContrast.toString();

                            // Crisp pixel RPG scroll / quest banner icon
                            ctx.fillStyle = ink;
                            ctx.fillRect(2, 1, 12, 14);
                            ctx.fillStyle = root.allCleared ? alt : acc;
                            ctx.fillRect(3, 2, 10, 3);
                            ctx.fillRect(3, 11, 10, 3);
                            ctx.fillStyle = txt;
                            ctx.fillRect(4, 5, 8, 6);
                            ctx.fillStyle = root.allCleared ? acc : alt;
                            ctx.fillRect(5, 6, 4, 1);
                            ctx.fillRect(5, 8, 6, 1);
                            ctx.fillRect(5, 10, 3, 1);
                        } catch (err) {
                            console.warn("quest-notes emblem onPaint error:", err);
                        }
                    }
                }

                Text {
                    text: "ACTIVE QUESTS"
                    font.family: root.fontDisplay
                    font.pixelSize: 10
                    font.bold: true
                    color: root.colText
                }

                Item { Layout.fillWidth: true }

                // Default count badge (shown when not hovering)
                Rectangle {
                    visible: !(cardHover.hovered && !root.editMode)
                    implicitWidth: countLbl.implicitWidth + 10
                    implicitHeight: 17
                    radius: 0
                    color: root.allCleared ? root.colSurfaceAccent : root.colSurface0
                    border.width: 1
                    border.color: root.allCleared ? root.colAccent : root.colOutline

                    Text {
                        id: countLbl

                        anchors.centerIn: parent
                        text: root.openCount + " LEFT"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.allCleared ? root.colAccent : root.colMuted
                    }
                }

                // Hover-only filter pill (ALL / OPEN)
                Rectangle {
                    id: filterPill

                    implicitWidth: filterLbl.implicitWidth + 12
                    implicitHeight: 18
                    radius: 0
                    color: filterMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
                    border.width: 1
                    border.color: root.filterMode === "open" ? root.colAccentAlt : root.colAccent
                    opacity: (cardHover.hovered && !root.editMode) ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        enabled: !root.ecoMax
                        NumberAnimation { duration: 120 }
                    }

                    Text {
                        id: filterLbl

                        anchors.centerIn: parent
                        text: root.filterMode === "open" ? "OPEN" : "ALL"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.filterMode === "open" ? root.colAccentAlt : root.colAccent
                    }

                    MouseArea {
                        id: filterMouse

                        anchors.fill: parent
                        enabled: !root.editMode && filterPill.opacity > 0.1
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: (mouse) => {
                            void mouse;
                            root.toggleFilter();
                        }
                    }
                }
            }

            // Recessed quest list scroll bay
            Rectangle {
                id: listBay

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 0
                color: root.colSurface0
                border.width: 2
                border.color: root.colOutlineContrast
                clip: true

                Flickable {
                    id: questFlick

                    anchors.fill: parent
                    anchors.margins: 6
                    contentWidth: width
                    contentHeight: questCol.implicitHeight
                    clip: true
                    interactive: !root.editMode
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: questCol

                        width: questFlick.width
                        spacing: 5

                        Repeater {
                            model: root.visibleQuests

                            delegate: Rectangle {
                                id: questRow

                                required property var modelData
                                readonly property bool isDone: Boolean(modelData.done)
                                readonly property string prio: String(modelData.priority || "normal")
                                readonly property string dueText: root.formatDue(String(modelData.dueDate || ""))

                                width: questCol.width
                                height: Math.max(28, questText.implicitHeight + 12)
                                radius: 0
                                color: rowMouse.containsMouse && !root.editMode
                                    ? root.colSurfaceAccent
                                    : (questRow.isDone ? root.colSurface0 : root.colSurface1)
                                border.width: 1
                                border.color: rowMouse.containsMouse && !root.editMode
                                    ? root.colAccent
                                    : (questRow.isDone ? root.colSurface2 : root.colOutline)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 7
                                    anchors.rightMargin: 7
                                    spacing: 7

                                    // Crisp 15x15 pixel checkbox
                                    Rectangle {
                                        Layout.preferredWidth: 15
                                        Layout.preferredHeight: 15
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: 0
                                        color: questRow.isDone ? root.colAccent : root.colSurface0
                                        border.width: 2
                                        border.color: questRow.isDone
                                            ? root.colOutlineContrast
                                            : (questRow.prio === "high" ? root.colAccentAlt : root.colOutline)

                                        // Stepped pixel checkmark when done
                                        Item {
                                            anchors.fill: parent
                                            visible: questRow.isDone

                                            Rectangle { x: 2; y: 6; width: 2; height: 2; color: root.colSurface0 }
                                            Rectangle { x: 4; y: 8; width: 2; height: 2; color: root.colSurface0 }
                                            Rectangle { x: 6; y: 6; width: 2; height: 2; color: root.colSurface0 }
                                            Rectangle { x: 8; y: 4; width: 2; height: 2; color: root.colSurface0 }
                                            Rectangle { x: 10; y: 2; width: 2; height: 2; color: root.colSurface0 }
                                        }
                                    }

                                    // Priority indicator pip
                                    Rectangle {
                                        visible: !questRow.isDone
                                        Layout.preferredWidth: 4
                                        Layout.preferredHeight: 4
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: 0
                                        color: questRow.prio === "high"
                                            ? root.colAccentAlt
                                            : (questRow.prio === "low" ? root.colMuted : root.colAccent)
                                    }

                                    Text {
                                        id: questText

                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignVCenter
                                        text: String(questRow.modelData.text || "")
                                        font.family: root.fontBody
                                        font.pixelSize: 11
                                        font.bold: !questRow.isDone && questRow.prio === "high"
                                        font.strikeout: questRow.isDone
                                        color: questRow.isDone ? root.colMuted : root.colText
                                        wrapMode: Text.WordWrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        visible: questRow.dueText !== ""
                                        Layout.alignment: Qt.AlignVCenter
                                        implicitWidth: dueLbl.implicitWidth + 6
                                        implicitHeight: 14
                                        radius: 0
                                        color: root.colSurface2
                                        border.width: 1
                                        border.color: root.colOutlineContrast

                                        Text {
                                            id: dueLbl

                                            anchors.centerIn: parent
                                            text: questRow.dueText
                                            font.family: root.fontDisplay
                                            font.pixelSize: 7
                                            color: questRow.isDone ? root.colMuted : root.colAccent
                                        }
                                    }
                                }

                                MouseArea {
                                    id: rowMouse

                                    anchors.fill: parent
                                    enabled: !root.editMode
                                    hoverEnabled: enabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: (mouse) => {
                                        void mouse;
                                        root.toggleQuest(Number(questRow.modelData.origIndex), questRow.isDone);
                                    }
                                }
                            }
                        }
                    }
                }

                // Clean RPG empty states
                Column {
                    visible: root.visibleQuests.length === 0
                    anchors.centerIn: parent
                    width: parent.width - 24
                    spacing: 4

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.totalCount === 0 ? "NO QUESTS YET" : "ALL CLEAR!"
                        font.family: root.fontDisplay
                        font.pixelSize: 10
                        font.bold: true
                        color: root.totalCount === 0 ? root.colMuted : root.colAccent
                    }

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.totalCount === 0
                            ? "Add tasks in the Clock / Dashboard planner to sync here."
                            : "Switch filter to ALL on hover to review completed quests."
                        font.family: root.fontBody
                        font.pixelSize: 10
                        color: root.colMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }

            // Bottom Pixel XP / Completion Bar
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: root.allCleared ? "QUEST XP · MAX" : "QUEST XP"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.allCleared ? root.colAccentAlt : root.colMuted
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.doneCount + "/" + root.totalCount + " · " + Math.round(root.completionRatio * 100) + "%"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.allCleared ? root.colAccent : root.colText
                    }
                }

                Rectangle {
                    id: xpTrack

                    readonly property int segmentCount: 16
                    readonly property int litSegments: root.completionRatio <= 0.001
                        ? 0
                        : Math.max(1, Math.min(segmentCount, Math.round(root.completionRatio * segmentCount)))

                    Layout.fillWidth: true
                    Layout.preferredHeight: 14
                    radius: 0
                    color: root.colSurface0
                    border.width: 2
                    border.color: root.allCleared ? root.colAccent : root.colOutlineContrast

                    Item {
                        id: xpInner

                        anchors.fill: parent
                        anchors.margins: 3

                        Repeater {
                            model: xpTrack.segmentCount

                            delegate: Rectangle {
                                required property int index
                                readonly property bool lit: index < xpTrack.litSegments
                                readonly property int colStart: Math.round((index * xpInner.width) / xpTrack.segmentCount)
                                readonly property int colEnd: Math.round(((index + 1) * xpInner.width) / xpTrack.segmentCount)

                                x: colStart
                                width: Math.max(2, colEnd - colStart - (index < xpTrack.segmentCount - 1 ? 2 : 0))
                                height: xpInner.height
                                radius: 0
                                color: lit ? (root.allCleared ? root.colAccentAlt : root.colAccent) : root.colSurface2

                                Rectangle {
                                    visible: lit
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    height: 2
                                    color: Qt.lighter(root.allCleared ? root.colAccentAlt : root.colAccent, 1.25)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
