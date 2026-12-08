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

    property real surfaceWidth: 1920
    property real surfaceHeight: 1080
    property bool dragging: false
    property date today: new Date()
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()
    property string selectedDateKey: formatDateKey(today.getFullYear(), today.getMonth(), today.getDate())
    readonly property bool editingText: reminderField.activeFocus
    readonly property bool canDrag: DesktopWidgetsService.editMode || !SettingsService.desktopWidgetsLocked
    readonly property bool useShadows: !DisplayProfileService.gameModeActive
    readonly property bool isCurrentMonthView: viewYear === today.getFullYear() && viewMonth === today.getMonth()

    readonly property color glassFill: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, SettingsService.desktopWidgetsOpacity)
    readonly property color glassControlFill: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.07 : 0.06)
    readonly property color glassInputFill: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, Math.min(0.92, SettingsService.desktopWidgetsOpacity * 0.62))
    readonly property color glassRim: Theme.isDark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.50)
    readonly property color glassBorder: Theme.isDark ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14) : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.18)
    readonly property color safeAccent: ColorUtils.ensureContrast(Theme.accent, Theme.opaqueBg, 3.6)
    readonly property color noteDotColor: ColorUtils.ensureContrast(Theme.accentComplementary, Theme.opaqueBg, 4.5)

    readonly property var monthNames: [
        "January", "February", "March", "April", "May", "June",
        "July", "August", "September", "October", "November", "December"
    ]
    readonly property var weekdayLabels: SettingsService.desktopCalendarMondayFirst
        ? ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
        : ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]

    readonly property string selectedPrettyDate: {
        const parts = selectedDateKey.split("-");
        if (parts.length !== 3)
            return selectedDateKey;
        const m = parseInt(parts[1], 10) - 1;
        const d = parseInt(parts[2], 10);
        const shortMonths = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
        return (shortMonths[m] || "") + " " + d;
    }

    readonly property var dayCells: {
        const year = root.viewYear;
        const month = root.viewMonth;
        const firstDay = new Date(year, month, 1);
        const rawDow = firstDay.getDay();
        const leadDays = SettingsService.desktopCalendarMondayFirst ? ((rawDow + 6) % 7) : rawDow;
        const daysInMonth = new Date(year, month + 1, 0).getDate();
        const prevMonthDays = new Date(year, month, 0).getDate();
        const totalSlots = (leadDays + daysInMonth <= 35) ? 35 : 42;
        const todayKey = formatDateKey(root.today.getFullYear(), root.today.getMonth(), root.today.getDate());
        const notesMap = DesktopWidgetsService.calendarNotes || {};
        const cells = [];

        for (let i = 0; i < totalSlots; i++) {
            let cellYear = year;
            let cellMonth = month;
            let dayNum = 0;
            let inMonth = true;

            if (i < leadDays) {
                inMonth = false;
                dayNum = prevMonthDays - leadDays + 1 + i;
                cellMonth -= 1;
                if (cellMonth < 0) {
                    cellMonth = 11;
                    cellYear -= 1;
                }
            } else if (i >= leadDays + daysInMonth) {
                inMonth = false;
                dayNum = i - (leadDays + daysInMonth) + 1;
                cellMonth += 1;
                if (cellMonth > 11) {
                    cellMonth = 0;
                    cellYear += 1;
                }
            } else {
                dayNum = i - leadDays + 1;
            }

            const key = formatDateKey(cellYear, cellMonth, dayNum);
            const col = i % 7;
            const isWeekend = SettingsService.desktopCalendarMondayFirst ? (col >= 5) : (col === 0 || col === 6);
            cells.push({
                "day": dayNum,
                "inMonth": inMonth,
                "dateKey": key,
                "isToday": key === todayKey,
                "isWeekend": isWeekend,
                "hasNote": Boolean(notesMap[key] && String(notesMap[key]).trim() !== "")
            });
        }
        return cells;
    }

    function pad2(n) {
        return n < 10 ? ("0" + n) : String(n);
    }

    function formatDateKey(y, m, d) {
        return y + "-" + pad2(m + 1) + "-" + pad2(d);
    }

    function shiftMonth(delta) {
        let m = viewMonth + delta;
        let y = viewYear;
        while (m < 0) {
            m += 12;
            y -= 1;
        }
        while (m > 11) {
            m -= 12;
            y += 1;
        }
        viewMonth = m;
        viewYear = y;
    }

    function jumpToToday() {
        today = new Date();
        viewYear = today.getFullYear();
        viewMonth = today.getMonth();
        selectedDateKey = formatDateKey(today.getFullYear(), today.getMonth(), today.getDate());
        syncFieldFromStore();
    }

    function syncFieldFromStore() {
        const notes = DesktopWidgetsService.calendarNotes || {};
        const val = notes[selectedDateKey] || "";
        if (reminderField.text !== val)
            reminderField.text = val;
    }

    onSelectedDateKeyChanged: syncFieldFromStore()

    Connections {
        target: DesktopWidgetsService
        function onCalendarNotesChanged() {
            if (!reminderField.activeFocus)
                root.syncFieldFromStore();
        }
    }

    x: dragging ? x : Math.max(0, Math.min(Math.max(0, surfaceWidth - width), SettingsService.desktopCalendarX))
    y: dragging ? y : Math.max(0, Math.min(Math.max(0, surfaceHeight - height), SettingsService.desktopCalendarY))
    width: 306
    implicitHeight: cardCol.implicitHeight + 32

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        onTriggered: root.today = new Date()
    }

    Timer {
        id: noteDebounce

        interval: 350
        repeat: false
        onTriggered: DesktopWidgetsService.setCalendarNote(root.selectedDateKey, reminderField.text)
    }

    RectangularShadow {
        anchors.fill: calCard
        visible: root.useShadows
        radius: calCard.radius
        blur: 24
        spread: 0.08
        offset: Qt.vector2d(0, 6)
        color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.50 : 0.22)
    }

    Rectangle {
        id: calCard

        anchors.fill: parent
        radius: Chrome.radiusXl
        color: root.glassFill
        border.width: DesktopWidgetsService.editMode ? 1.5 : 1
        border.color: DesktopWidgetsService.editMode ? Theme.accent : root.glassBorder

        // Gentle vertical glass sheen
        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.isDark ? 0.08 : 0.10) }
                GradientStop { position: 0.35; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.14 : 0.03) }
            }
        }

        // Top specular rim highlight
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: parent.radius * 0.7
            anchors.rightMargin: parent.radius * 0.7
            height: 1
            color: root.glassRim
        }
    }

    ColumnLayout {
        id: cardCol

        anchors.fill: parent
        anchors.margins: 16
        spacing: 10

        // Editorial header (also serves as drag handle)
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 32

            MouseArea {
                id: calDragArea

                property real startGlobalX: 0
                property real startGlobalY: 0
                property real originX: 0
                property real originY: 0

                anchors.fill: parent
                enabled: root.canDrag
                cursorShape: root.dragging ? Qt.ClosedHandCursor : (root.canDrag ? Qt.OpenHandCursor : Qt.ArrowCursor)
                onPressed: (mouse) => {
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
                    const nextX = originX + (pt.x - startGlobalX);
                    const nextY = originY + (pt.y - startGlobalY);
                    root.x = Math.max(0, Math.min(Math.max(0, root.surfaceWidth - root.width), nextX));
                    root.y = Math.max(0, Math.min(Math.max(0, root.surfaceHeight - root.height), nextY));
                }
                onReleased: {
                    if (!root.dragging)
                        return;
                    const snappedX = Math.max(0, Math.min(Math.max(0, root.surfaceWidth - root.width), DesktopWidgetsService.snap(root.x)));
                    const snappedY = Math.max(0, Math.min(Math.max(0, root.surfaceHeight - root.height), DesktopWidgetsService.snap(root.y)));
                    root.x = snappedX;
                    root.y = snappedY;
                    SettingsService.desktopCalendarX = snappedX;
                    SettingsService.desktopCalendarY = snappedY;
                    root.dragging = false;
                    DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
                }
                onCanceled: {
                    if (root.dragging) {
                        root.dragging = false;
                        DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
                    }
                }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 6

                RowLayout {
                    spacing: 6
                    Layout.fillWidth: true

                    ThemedText {
                        text: root.monthNames[root.viewMonth]
                        customSize: 15
                        font.weight: Font.Bold
                        color: monthHover.hovered ? root.safeAccent : Theme.fg
                    }

                    ThemedText {
                        text: String(root.viewYear)
                        customSize: 13
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                        color: root.safeAccent
                    }

                    HoverHandler { id: monthHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.jumpToToday() }
                }

                Rectangle {
                    visible: !root.isCurrentMonthView
                    implicitWidth: todayPillLbl.implicitWidth + 14
                    implicitHeight: 24
                    radius: 12
                    color: todayPillHover.hovered ? Chrome.accentTintStrong : Chrome.accentTint
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)

                    ThemedText {
                        id: todayPillLbl
                        anchors.centerIn: parent
                        text: "Today"
                        customSize: 10
                        font.weight: Font.Bold
                        color: root.safeAccent
                    }

                    HoverHandler { id: todayPillHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.jumpToToday() }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: prevHover.hovered ? Chrome.accentTint : root.glassControlFill
                    border.width: 1
                    border.color: prevHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) : "transparent"

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "chevron-left"
                        iconSize: 13
                        flat: true
                        iconColor: prevHover.hovered ? root.safeAccent : Theme.fg
                    }

                    HoverHandler { id: prevHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.shiftMonth(-1) }
                }

                Rectangle {
                    width: 28
                    height: 28
                    radius: 14
                    color: nextHover.hovered ? Chrome.accentTint : root.glassControlFill
                    border.width: 1
                    border.color: nextHover.hovered ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.4) : "transparent"

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "chevron-right"
                        iconSize: 13
                        flat: true
                        iconColor: nextHover.hovered ? root.safeAccent : Theme.fg
                    }

                    HoverHandler { id: nextHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.shiftMonth(1) }
                }
            }
        }

        // Weekday strip
        GridLayout {
            Layout.fillWidth: true
            columns: 7
            rowSpacing: 2
            columnSpacing: 2

            Repeater {
                model: root.weekdayLabels

                delegate: Item {
                    required property string modelData
                    required property int index
                    readonly property bool isWknd: SettingsService.desktopCalendarMondayFirst ? (index >= 5) : (index === 0 || index === 6)

                    Layout.fillWidth: true
                    Layout.preferredHeight: 20

                    ThemedText {
                        anchors.centerIn: parent
                        text: modelData
                        customSize: 10
                        font.weight: Font.Bold
                        color: isWknd ? root.safeAccent : Theme.fg
                        opacity: isWknd ? 0.72 : 0.48
                    }
                }
            }
        }

        // Day cells
        GridLayout {
            Layout.fillWidth: true
            columns: 7
            rowSpacing: 4
            columnSpacing: 2

            Repeater {
                model: root.dayCells

                delegate: Item {
                    id: dayCell

                    required property var modelData
                    readonly property bool isSelected: modelData.dateKey === root.selectedDateKey

                    Layout.fillWidth: true
                    Layout.preferredHeight: 32

                    Rectangle {
                        anchors.centerIn: parent
                        width: 30
                        height: 30
                        radius: 15
                        color: modelData.isToday
                            ? Theme.accent
                            : (dayCell.isSelected ? Chrome.accentTintStrong : (dayHover.hovered ? root.glassControlFill : "transparent"))
                        border.width: (!modelData.isToday && dayCell.isSelected) ? 1.5 : 0
                        border.color: root.safeAccent

                        Behavior on color {
                            ColorAnimation { duration: Constants.animUltraFast }
                        }
                    }

                    ThemedText {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: modelData.hasNote ? -2 : 0
                        text: String(modelData.day)
                        customSize: 11
                        font.weight: (modelData.isToday || dayCell.isSelected) ? Font.Bold : Font.Medium
                        font.features: ({ "tnum": 1 })
                        color: modelData.isToday
                            ? (ColorUtils.isDark(Theme.accent) ? "#ffffff" : Theme.opaqueBg)
                            : Theme.fg
                        opacity: modelData.inMonth ? (modelData.isWeekend && !modelData.isToday ? 0.82 : 1.0) : 0.30
                    }

                    Rectangle {
                        visible: modelData.hasNote
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 4
                        width: 4
                        height: 4
                        radius: 2
                        color: modelData.isToday
                            ? (ColorUtils.isDark(Theme.accent) ? "#ffffff" : Theme.opaqueBg)
                            : root.safeAccent
                    }

                    HoverHandler { id: dayHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            root.selectedDateKey = modelData.dateKey;
                            if (!modelData.inMonth) {
                                const parts = modelData.dateKey.split("-");
                                if (parts.length === 3) {
                                    root.viewYear = parseInt(parts[0], 10);
                                    root.viewMonth = parseInt(parts[1], 10) - 1;
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: SettingsService.desktopCalendarShowNotes
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.glassBorder
        }

        // Day reminder footer
        ColumnLayout {
            visible: SettingsService.desktopCalendarShowNotes
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                SvgIcon {
                    icon: "calendar"
                    iconSize: 12
                    flat: true
                    iconColor: root.safeAccent
                }

                ThemedText {
                    text: root.selectedPrettyDate
                    customSize: 11
                    font.weight: Font.Bold
                    color: Theme.fg
                    opacity: 0.78
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: reminderField.text.trim() !== ""
                    width: 20
                    height: 20
                    radius: 10
                    color: clearDayHover.hovered ? root.glassControlFill : "transparent"

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "x"
                        iconSize: 10
                        flat: true
                        iconColor: clearDayHover.hovered ? root.safeAccent : Theme.muted
                    }

                    HoverHandler { id: clearDayHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            noteDebounce.stop();
                            reminderField.text = "";
                            DesktopWidgetsService.setCalendarNote(root.selectedDateKey, "");
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: Chrome.radiusMd
                color: root.glassInputFill
                border.width: reminderField.activeFocus ? 1.5 : 1
                border.color: reminderField.activeFocus ? root.safeAccent : root.glassBorder

                TextField {
                    id: reminderField

                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(11 * SettingsService.fontScale)
                    color: Theme.fg
                    placeholderText: "Add reminder for " + root.selectedPrettyDate + "…"
                    placeholderTextColor: Theme.muted
                    selectionColor: Theme.accent
                    selectedTextColor: ColorUtils.isDark(Theme.accent) ? "#ffffff" : Theme.opaqueBg
                    background: null
                    padding: 0
                    verticalAlignment: TextInput.AlignVCenter
                    onTextEdited: noteDebounce.restart()
                    onEditingFinished: {
                        noteDebounce.stop();
                        DesktopWidgetsService.setCalendarNote(root.selectedDateKey, text);
                    }
                    Keys.onEscapePressed: {
                        focus = false;
                    }
                }
            }
        }
    }
}
