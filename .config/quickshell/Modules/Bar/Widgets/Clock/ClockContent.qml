import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils

Item {
    id: root

    readonly property color onAccentColor: ColorUtils.isDark(Theme.accent) ? "#ffffff" : "#0b0b0f"

    property var widget: null
    property date now: new Date()
    property int pomoModeMinutes: 25
    property int pomoRemainingSec: 25 * 60
    property bool pomoRunning: false
    property bool pomoGgVisible: false
    property int _pomoAnimStep: 0
    property bool calendarExpanded: false
    onPomoRunningChanged: AppState.pomoRunning = root.pomoRunning
    onPomoRemainingSecChanged: AppState.pomoRemainingSec = root.pomoRemainingSec
    readonly property string pomoFormatted: {
        const m = Math.floor(pomoRemainingSec / 60);
        const s = pomoRemainingSec % 60;
        return String(m).padStart(2, "0") + ":" + String(s).padStart(2, "0");
    }

    function selectPomoMode(mins) {
        pomoRunning = false;
        pomoModeMinutes = mins;
        pomoRemainingSec = mins * 60;
    }

    function weatherIconName(data) {
        if (!data)
            return "pixel-cloud";
        const code = Number(data.code);
        const isDay = data.isDay !== false;
        if (code === 0 || code === 1)
            return isDay ? "pixel-sun" : "pixel-moon";
        if (code === 2)
            return isDay ? "pixel-partly-cloudy" : "pixel-cloud";
        if (code === 3 || code === 45 || code === 48)
            return "pixel-cloud";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 99))
            return "pixel-rain";
        return "pixel-cloud";
    }

    property int viewYear: new Date().getFullYear()
    property int viewMonth: new Date().getMonth()
    // 0 = Sunday, 1 = Monday, 6 = Saturday
    property int weekStart: 0
    readonly property int todayY: now.getFullYear()
    readonly property int todayM: now.getMonth()
    readonly property int todayD: now.getDate()
    readonly property var cells: buildCells(viewYear, viewMonth, weekStart)
    readonly property var weekCells: buildWeekCells(selectedDate, weekStart)
    readonly property var dayNames: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
    property var tasks: []
    property bool adding: false

    // VEYRA_PLANNER_V1
    property date selectedDate: new Date()
    property string taskViewMode: "all"
    property bool showCompletedTasks: false
    property int editingIndex: -1
    property string editText: ""
    property string editDueDate: ""
    property string editPriority: "normal"
    property string taskEditError: ""
    property var lastDeletedTask: null
    property int lastDeletedIndex: -1

    readonly property string selectedDateKey: root.dateKey(root.selectedDate)

    readonly property var matchingTaskItems: {
        const result = [];
        for (let i = 0; i < root.tasks.length; i++) {
            const task = root.tasks[i];
            if (root.taskViewMode === "all" ||
                String(task.dueDate || "") === root.selectedDateKey) {
                result.push({ index: i, task: task });
            }
        }
        return result;
    }

    readonly property var visibleTaskItems: {
        const result = [];
        for (let i = 0; i < root.matchingTaskItems.length; i++) {
            const item = root.matchingTaskItems[i];
            if (!item.task.done || root.showCompletedTasks)
                result.push(item);
        }

        result.sort(function(a, b) {
            if (a.task.done !== b.task.done)
                return a.task.done ? 1 : -1;

            function rank(priority) {
                if (priority === "high") return 0;
                if (priority === "low") return 2;
                return 1;
            }

            const priorityDifference =
                rank(a.task.priority) - rank(b.task.priority);
            if (priorityDifference !== 0)
                return priorityDifference;

            return a.index - b.index;
        });
        return result;
    }

    readonly property int completedTaskCount: {
        let count = 0;
        for (let i = 0; i < root.matchingTaskItems.length; i++) {
            if (root.matchingTaskItems[i].task.done)
                count++;
        }
        return count;
    }
    property bool savePending: false
    readonly property string todoScript: Quickshell.shellDir + "/Scripts/system/todo.py"
    readonly property string weatherScript: Quickshell.shellDir + "/Scripts/system/fetch_weather.py"
    property var weatherData: null
    property string weatherError: ""
    property string weatherRequestLocation: ""
    property bool weatherRefreshPending: false
    readonly property int doneCount: {
        let n = 0;
        for (let i = 0; i < tasks.length; i++) {
            if (tasks[i].done)
                n++;
        }
        return n;
    }

    function buildCells(y, m, ws) {
        let first = new Date(y, m, 1).getDay();
        let offset = (first - ws + 7) % 7;
        let out = [];
        for (let i = 0; i < 42; i++) {
            let d = new Date(y, m, 1 - offset + i);
            out.push({
                "day": d.getDate(),
                "m": d.getMonth(),
                "y": d.getFullYear(),
                "inMonth": d.getMonth() === m
            });
        }
        return out;
    }

    function buildWeekCells(d, ws) {
        const base = d instanceof Date && !isNaN(d.getTime()) ? d : new Date();
        const diff = (base.getDay() - ws + 7) % 7;
        const start = new Date(base.getFullYear(), base.getMonth(), base.getDate() - diff);
        const out = [];
        for (let i = 0; i < 7; i++) {
            const cur = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
            out.push({
                "day": cur.getDate(),
                "m": cur.getMonth(),
                "y": cur.getFullYear(),
                "inMonth": cur.getMonth() === root.viewMonth
            });
        }
        return out;
    }

    function shiftMonth(delta) {
        let d = new Date(viewYear, viewMonth + delta, 1);
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
    }

    function shiftWeek(delta) {
        const d = new Date(root.selectedDate.getFullYear(), root.selectedDate.getMonth(), root.selectedDate.getDate() + delta * 7);
        root.selectedDate = d;
        root.viewYear = d.getFullYear();
        root.viewMonth = d.getMonth();
    }

    function goToday() {
        let d = new Date();
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
        selectedDate = d;
        taskViewMode = "day";
        showCompletedTasks = false;
    }

    function setAdding(on) {
        adding = on;
        AppState.textInputActive = on;
        if (on)
            focusTimer.restart();
        else
            taskPlanner.clearTaskField();
    }

    // VEYRA_PLANNER_V1
    function dateKey(d) {
        return d.getFullYear() + "-" +
            String(d.getMonth() + 1).padStart(2, "0") + "-" +
            String(d.getDate()).padStart(2, "0");
    }

    function selectCalendarDate(cell) {
        const d = new Date(cell.y, cell.m, cell.day);
        if (!cell.inMonth) {
            root.viewYear = d.getFullYear();
            root.viewMonth = d.getMonth();
        }
        root.selectedDate = d;
        root.taskViewMode = "day";
        root.showCompletedTasks = false;
        root.editingIndex = -1;
    }

    function taskCountForDate(y, m, d) {
        const key = root.dateKey(new Date(y, m, d));
        let count = 0;
        for (let i = 0; i < root.tasks.length; i++) {
            if (String(root.tasks[i].dueDate || "") === key)
                count++;
        }
        return count;
    }

    function formatDueDate(value) {
        if (!value || value.length !== 10)
            return "";
        return value.substring(8, 10) + "/" + value.substring(5, 7);
    }

    function isValidDueDate(value) {
        if (!value)
            return true;
        if (!/^\d{4}-\d{2}-\d{2}$/.test(value))
            return false;

        const parts = value.split("-");
        const d = new Date(
            Number(parts[0]), Number(parts[1]) - 1, Number(parts[2])
        );
        return d.getFullYear() === Number(parts[0]) &&
            d.getMonth() === Number(parts[1]) - 1 &&
            d.getDate() === Number(parts[2]);
    }

    function nextPriority(value) {
        if (value === "normal") return "high";
        if (value === "high") return "low";
        return "normal";
    }

    function beginEdit(i) {
        const task = root.tasks[i];
        if (!task)
            return;
        root.editingIndex = i;
        root.editText = task.text;
        root.editDueDate = task.dueDate || "";
        root.editPriority = task.priority || "normal";
        root.taskEditError = "";
    }

    function commitEdit(i) {
        const text = root.editText.trim();
        const due = root.editDueDate.trim();

        if (!text) {
            root.taskEditError = "Task name cannot be empty";
            return;
        }
        if (!root.isValidDueDate(due)) {
            root.taskEditError = "Use YYYY-MM-DD or leave the date blank";
            return;
        }
        if (i < 0 || i >= root.tasks.length)
            return;

        const old = root.tasks[i];
        const next = root.tasks.slice();
        next[i] = {
            "text": text,
            "done": Boolean(old.done),
            "dueDate": due,
            "priority": root.editPriority
        };
        root.tasks = next;
        root.editingIndex = -1;
        root.taskEditError = "";
        root.save();
    }

    function cycleTaskPriority(i) {
        if (i < 0 || i >= root.tasks.length)
            return;
        const old = root.tasks[i];
        const next = root.tasks.slice();
        next[i] = {
            "text": old.text,
            "done": Boolean(old.done),
            "dueDate": old.dueDate || "",
            "priority": root.nextPriority(old.priority || "normal")
        };
        root.tasks = next;
        root.save();
    }

    function addTask(t) {
        const text = (t || "").trim();
        if (text === "")
            return;

        const due = root.taskViewMode === "day"
            ? root.selectedDateKey : "";

        root.tasks = root.tasks.concat([{
            "text": text,
            "done": false,
            "dueDate": due,
            "priority": "normal"
        }]);
        root.save();
    }

    function toggleTask(i) {
        if (i < 0 || i >= root.tasks.length)
            return;
        const old = root.tasks[i];
        const next = root.tasks.slice();
        next[i] = {
            "text": old.text,
            "done": !old.done,
            "dueDate": old.dueDate || "",
            "priority": old.priority || "normal"
        };
        root.tasks = next;
        root.save();
    }

    function removeTask(i) {
        if (i < 0 || i >= root.tasks.length)
            return;
        const old = root.tasks[i];
        root.lastDeletedTask = {
            "text": old.text,
            "done": Boolean(old.done),
            "dueDate": old.dueDate || "",
            "priority": old.priority || "normal"
        };
        root.lastDeletedIndex = i;
        const next = root.tasks.slice();
        next.splice(i, 1);
        root.tasks = next;
        if (root.editingIndex === i)
            root.editingIndex = -1;
        root.save();
    }

    function undoDelete() {
        if (root.lastDeletedTask === null)
            return;
        const next = root.tasks.slice();
        const index = Math.max(
            0, Math.min(root.lastDeletedIndex, next.length)
        );
        next.splice(index, 0, root.lastDeletedTask);
        root.tasks = next;
        root.lastDeletedTask = null;
        root.lastDeletedIndex = -1;
        root.save();
    }

    function refreshWeather(force) {
        if (!SettingsService.clockWeatherEnabled)
            return;

        const location = String(SettingsService.clockWeatherLocation || "").trim();
        if (!location) {
            weatherError = "Enter a location in Shell Settings";
            return;
        }

        if (weatherProc.running) {
            weatherRefreshPending = true;
            return;
        }

        weatherRequestLocation = location;
        weatherError = "";
        weatherProc.command = ["python3", root.weatherScript]
            .concat(force ? ["--force"] : [])
            .concat([location]);
        weatherProc.running = true;
    }

    function save() {
        if (saveProc.running) {
            savePending = true;
            return;
        }
        saveProc.stdinEnabled = true;
        saveProc.command = ["python3", todoScript, "save"];
        saveProc.running = true;
        saveProc.write(JSON.stringify(tasks) + "\n");
        saveProc.stdinEnabled = false;
    }

    Component.onCompleted: loadProc.running = true
    Component.onDestruction: {
        if (adding)
            AppState.textInputActive = false;
    }

    Timer {
        id: focusTimer

        interval: 150
        repeat: false
        onTriggered: taskPlanner.focusTaskField()
    }

    Process {
        id: loadProc

        command: ["python3", root.todoScript, "load"]

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;

                try {
                    let l = JSON.parse(data.trim());
                    if (Array.isArray(l))
                        root.tasks = l;
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: saveProc

        onRunningChanged: {
            if (!running && root.savePending) {
                root.savePending = false;
                root.save();
            }
        }
    }

    Process {
        id: weatherProc

        stdout: StdioCollector {
            id: weatherOutput
        }

        stderr: StdioCollector {
            id: weatherErrorOutput
        }

        onExited: function(exitCode) {
            const requestStillCurrent =
                root.weatherRequestLocation ===
                String(SettingsService.clockWeatherLocation || "").trim();

            if (exitCode === 0) {
                try {
                    const result = JSON.parse(weatherOutput.text.trim());
                    if (SettingsService.clockWeatherEnabled && requestStillCurrent) {
                        root.weatherData = result;
                        AppState.weatherSnapshot = result;
                        root.weatherError = "";
                    }
                } catch (e) {
                    console.warn("Calendar weather: invalid response: " + e);
                    if (SettingsService.clockWeatherEnabled && requestStillCurrent)
                        root.weatherError = "Weather unavailable";
                }
            } else {
                console.warn("Calendar weather request failed: " +
                    weatherErrorOutput.text);
                if (SettingsService.clockWeatherEnabled && requestStillCurrent)
                    root.weatherError = "Weather unavailable";
            }

            if (root.weatherRefreshPending) {
                root.weatherRefreshPending = false;
                Qt.callLater(function() {
                    root.refreshWeather();
                });
            }
        }
    }

    Connections {
        target: SettingsService

        function onClockWeatherLocationChanged() {
            root.weatherData = null;
            AppState.weatherSnapshot = null;
            root.weatherError = "";
            if (SettingsService.clockWeatherEnabled)
                root.refreshWeather();
        }

        function onClockWeatherEnabledChanged() {
            if (!SettingsService.clockWeatherEnabled) {
                root.weatherRefreshPending = false;
                root.weatherData = null;
                AppState.weatherSnapshot = null;
                root.weatherError = "";
            }
        }
    }

    Timer {
        id: weatherRefreshTimer
        interval: 2 * 60 * 60 * 1000
        running: SettingsService.clockWeatherEnabled
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshWeather()
    }

    implicitWidth: 620
    implicitHeight: Math.max(mainRow.implicitHeight + 8, 280)
    width: implicitWidth
    height: implicitHeight

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.now = new Date();
            if (root.pomoRunning) {
                if (root.pomoRemainingSec > 1) {
                    root.pomoRemainingSec -= 1;
                } else {
                    root.pomoRemainingSec = 0;
                    root.pomoRunning = false;
                    root.pomoGgVisible = true;
                    pomoGgTimer.restart();
                    SettingsService.playUiSound("timer-done");
                    IslandEventService.showEvent("pomodoro", "Focus Timer", root.pomoModeMinutes + "m complete!", "clock", 100, 3200);
                }
            }
        }
    }

    Timer {
        id: pomoGgTimer

        interval: 4500
        repeat: false
        onTriggered: root.pomoGgVisible = false
    }

    Timer {
        id: pomoShieroAnimTimer

        interval: 380
        repeat: true
        running: root.visible && root.pomoRunning && SettingsService.pixelShieroEnabled
        onTriggered: root._pomoAnimStep = (root._pomoAnimStep + 1) % 2
    }

    RowLayout {
        id: mainRow

        anchors.fill: parent
        anchors.margins: 4
        spacing: 12

        // LEFT COLUMN: Clock + Weather + Focus Timer
        ColumnLayout {
            id: leftCol

            Layout.fillWidth: false
            Layout.preferredWidth: 258
            Layout.alignment: Qt.AlignTop
            spacing: 10

            // Clock Hero Card
            Item {
                Layout.fillWidth: true
                implicitHeight: clockCardCol.implicitHeight + 20 + Tokens.cardShadowOffset

                Rectangle {
                    x: 0
                    y: Tokens.cardShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        id: clockCardCol

                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ThemedText {
                                text: {
                                    if (SettingsService.clock24h)
                                        return Qt.formatDateTime(root.now, "HH:mm");

                                    let h = root.now.getHours() % 12 || 12;
                                    let m = root.now.getMinutes().toString().padStart(2, "0");
                                    return h + ":" + m;
                                }
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                customSize: Constants.size4Xl - 6
                                color: Tokens.textPrimary
                            }

                            ColumnLayout {
                                spacing: 2
                                Layout.alignment: Qt.AlignVCenter

                                Rectangle {
                                    visible: !SettingsService.clock24h
                                    color: Tokens.surfaceAccentWarm
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineActive
                                    radius: Tokens.radiusSm
                                    Layout.preferredWidth: apText.implicitWidth + 10
                                    Layout.preferredHeight: 18

                                    ThemedText {
                                        id: apText

                                        anchors.centerIn: parent
                                        text: root.now.getHours() >= 12 ? "PM" : "AM"
                                        font.bold: true
                                        customSize: 9
                                        color: Tokens.accent
                                    }
                                }

                                ThemedText {
                                    text: Qt.formatDateTime(root.now, ":ss")
                                    customSize: Constants.sizeMd
                                    font.bold: true
                                    font.features: ({ "tnum": 1 })
                                    color: Tokens.textMuted
                                }
                            }

                            Item { Layout.fillWidth: true }

                            Rectangle {
                                readonly property int currentHour: root.now.getHours()
                                readonly property bool isDay: currentHour >= 6 && currentHour < 18

                                Layout.preferredWidth: 38
                                Layout.preferredHeight: 38
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: Tokens.surfaceAccentWarm
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineActive

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: parent.isDay ? "pixel-sun" : "pixel-moon"
                                    crisp: true
                                    iconSize: 24
                                    iconColor: Tokens.accent
                                    flat: true
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            SvgIcon {
                                icon: "pixel-calendar"
                                crisp: true
                                iconSize: 14
                                iconColor: Tokens.accent
                                flat: true
                            }

                            ThemedText {
                                text: Qt.formatDateTime(root.now, "dddd, MMMM d")
                                customSize: Constants.sizeSm
                                color: Tokens.textMuted
                                font.bold: true
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            // Weather Card
            Item {
                visible: SettingsService.clockWeatherEnabled
                Layout.fillWidth: true
                Layout.preferredHeight: 68 + Tokens.cardShadowOffset

                Rectangle {
                    x: 0
                    y: Tokens.cardShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        Rectangle {
                            readonly property bool isError: !root.weatherData && root.weatherError !== ""

                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            Layout.alignment: Qt.AlignVCenter
                            radius: Tokens.radiusSm
                            color: isError ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                            border.width: Tokens.outlineWidth
                            border.color: isError ? Tokens.danger : Tokens.outlineActive

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: root.weatherIconName(root.weatherData)
                                crisp: true
                                iconSize: 22
                                iconColor: parent.isError ? Tokens.danger : Tokens.accent
                                flat: true
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            ThemedText {
                                text: root.weatherData ? root.weatherData.description :
                                      (root.weatherError !== "" ? "Weather unavailable" : "Loading weather…")
                                font.bold: true
                                customSize: Constants.sizeSm
                                color: Tokens.textPrimary
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }

                            ThemedText {
                                text: root.weatherData ? root.weatherData.location :
                                      SettingsService.clockWeatherLocation
                                customSize: Constants.sizeXs
                                color: Tokens.textMuted
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                        }

                        ColumnLayout {
                            spacing: 1
                            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight

                            ThemedText {
                                text: root.weatherData ?
                                      Math.round(root.weatherData.temperature) + "°C" : "--"
                                font.bold: true
                                customSize: Constants.sizeLg
                                color: Tokens.textPrimary
                                Layout.alignment: Qt.AlignRight
                            }

                            ThemedText {
                                text: root.weatherData ?
                                      "H " + Math.round(root.weatherData.high) + "° L " +
                                      Math.round(root.weatherData.low) + "°" : ""
                                customSize: 10
                                color: Tokens.textMuted
                                Layout.alignment: Qt.AlignRight
                            }
                        }

                        SvgIconButton {
                            icon: "pixel-refresh"
                            crisp: true
                            iconSize: 14
                            flat: true
                            onClicked: root.refreshWeather(true)
                        }
                    }
                }
            }

            // Focus / Pomodoro Card
            Item {
                Layout.fillWidth: true
                implicitHeight: pomoCol.implicitHeight + 20 + Tokens.cardShadowOffset

                Rectangle {
                    x: 0
                    y: Tokens.cardShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: root.pomoRunning ? Tokens.outlineActive : Tokens.outlineSubtle
                    clip: true

                    ColumnLayout {
                        id: pomoCol

                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                model: [
                                    { "label": "25m", "mins": 25 },
                                    { "label": "5m", "mins": 5 },
                                    { "label": "15m", "mins": 15 }
                                ]

                                delegate: Item {
                                    id: pomoModePill
                                    required property var modelData
                                    readonly property bool selected: root.pomoModeMinutes === modelData.mins

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 27

                                    Rectangle {
                                        visible: pomoModePill.selected || pomoModeHover.hovered
                                        x: 0
                                        y: 2
                                        width: parent.width
                                        height: 25
                                        radius: Tokens.radiusSm
                                        color: Tokens.hardShadowColor
                                    }

                                    Rectangle {
                                        x: 0
                                        y: pomoModeTap.pressed ? 2 : 0
                                        width: parent.width
                                        height: 25
                                        radius: Tokens.radiusSm
                                        color: pomoModePill.selected
                                            ? Tokens.accent
                                            : (pomoModeHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface0)
                                        border.width: Tokens.outlineWidth
                                        border.color: pomoModePill.selected
                                            ? Tokens.outlineContrast
                                            : (pomoModeHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                                        ThemedText {
                                            anchors.centerIn: parent
                                            text: pomoModePill.modelData.label
                                            customSize: Constants.sizeXs + 1
                                            font.bold: true
                                            color: pomoModePill.selected ? Tokens.surface0 : Tokens.textMuted
                                        }
                                    }

                                    TapHandler {
                                        id: pomoModeTap
                                        onTapped: root.selectPomoMode(pomoModePill.modelData.mins)
                                    }

                                    HoverHandler {
                                        id: pomoModeHover
                                        cursorShape: Qt.PointingHandCursor
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Item {
                                visible: SettingsService.pixelShieroEnabled
                                Layout.preferredWidth: 24
                                Layout.preferredHeight: 24
                                Layout.alignment: Qt.AlignVCenter
                                clip: true

                                Image {
                                    source: "file://" + Quickshell.shellDir + "/assets/pixel/shiero.png"
                                    width: 192
                                    height: 24
                                    x: -(root.pomoRunning ? (4 + root._pomoAnimStep) : 0) * 24
                                    y: 0
                                    smooth: false
                                    mipmap: false
                                    cache: false
                                    asynchronous: false
                                }
                            }

                            Rectangle {
                                visible: root.pomoGgVisible
                                Layout.preferredWidth: pomoGgText.implicitWidth + 10
                                Layout.preferredHeight: 20
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusXs
                                color: Tokens.accent
                                border.width: 1
                                border.color: Tokens.outlineContrast

                                ThemedText {
                                    id: pomoGgText

                                    anchors.centerIn: parent
                                    text: "GG!"
                                    customSize: 10
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    color: Tokens.surface0
                                }
                            }

                            ThemedText {
                                text: root.pomoFormatted
                                customSize: Constants.size2Xl
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: root.pomoRunning ? Tokens.accent : Tokens.textPrimary
                                Layout.fillWidth: true
                            }

                            VeyraButton {
                                text: root.pomoRunning ? "Pause" : (root.pomoRemainingSec === 0 ? "Restart" : "Start")
                                variant: root.pomoRunning ? "secondary" : "primary"
                                implicitHeight: 32
                                onClicked: {
                                    if (root.pomoRemainingSec === 0)
                                        root.pomoRemainingSec = root.pomoModeMinutes * 60;
                                    root.pomoRunning = !root.pomoRunning;
                                }
                            }

                            SvgIconButton {
                                icon: "pixel-refresh"
                                crisp: true
                                iconSize: 15
                                flat: true
                                onClicked: root.selectPomoMode(root.pomoModeMinutes)
                            }
                        }

                        // Chunky 6px focus progress bar
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 6
                            radius: 3
                            color: Tokens.surface0
                            border.width: 1
                            border.color: Tokens.outlineSubtle

                            Rectangle {
                                height: parent.height
                                radius: parent.radius
                                width: parent.width * Math.max(0, Math.min(1, 1 - (root.pomoRemainingSec / Math.max(1, root.pomoModeMinutes * 60))))
                                color: Tokens.accent
                            }
                        }
                    }
                }
            }
        }

        // RIGHT COLUMN: Compact 7-Day Week / Expandable Calendar + TaskPlanner
        ColumnLayout {
            id: rightCol

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignTop
            spacing: 10

            // Calendar Strip Card
            Item {
                Layout.fillWidth: true
                implicitHeight: calCol.implicitHeight + 18 + Tokens.cardShadowOffset

                Rectangle {
                    x: 0
                    y: Tokens.cardShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        id: calCol

                        anchors.fill: parent
                        anchors.margins: 9
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            ThemedText {
                                text: Qt.formatDate(new Date(root.viewYear, root.viewMonth, 1), "MMMM yyyy")
                                font.bold: true
                                customSize: Constants.sizeMd
                                color: Tokens.textPrimary
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                elide: Text.ElideRight

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.goToday()
                                }
                            }

                            Item {
                                Layout.preferredWidth: calModeLbl.implicitWidth + 14
                                Layout.preferredHeight: 25

                                Rectangle {
                                    x: 0
                                    y: 2
                                    width: parent.width
                                    height: 23
                                    radius: Tokens.radiusPill
                                    color: Tokens.hardShadowColor
                                }

                                Rectangle {
                                    x: 0
                                    y: calModeTap.pressed ? 2 : 0
                                    width: parent.width
                                    height: 23
                                    radius: Tokens.radiusPill
                                    color: root.calendarExpanded
                                        ? Tokens.accent
                                        : (calModeHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface0)
                                    border.width: Tokens.outlineWidth
                                    border.color: root.calendarExpanded
                                        ? Tokens.outlineContrast
                                        : (calModeHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                                    ThemedText {
                                        id: calModeLbl

                                        anchors.centerIn: parent
                                        text: root.calendarExpanded ? "Month" : "Week"
                                        customSize: 10
                                        font.bold: true
                                        color: root.calendarExpanded ? Tokens.surface0 : Tokens.textMuted
                                    }
                                }

                                HoverHandler { id: calModeHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { id: calModeTap; onTapped: root.calendarExpanded = !root.calendarExpanded }
                            }

                            SvgIconButton {
                                icon: "pixel-chevron-left"
                                crisp: true
                                iconSize: 14
                                padding: 4
                                flat: true
                                onClicked: root.calendarExpanded ? root.shiftMonth(-1) : root.shiftWeek(-1)
                            }

                            SvgIconButton {
                                icon: "pixel-chevron-right"
                                crisp: true
                                iconSize: 14
                                padding: 4
                                flat: true
                                onClicked: root.calendarExpanded ? root.shiftMonth(1) : root.shiftWeek(1)
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 7
                            columnSpacing: 4

                            Repeater {
                                model: 7

                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: 14

                                    ThemedText {
                                        anchors.centerIn: parent
                                        text: root.dayNames[(root.weekStart + index) % 7]
                                        customSize: 10
                                        font.bold: true
                                        color: Tokens.textMuted
                                    }
                                }
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 7
                            columnSpacing: 4
                            rowSpacing: 4

                            Repeater {
                                model: root.calendarExpanded ? root.cells : root.weekCells

                                Item {
                                    id: dayCell
                                    required property var modelData
                                    readonly property bool isToday:
                                        modelData.day === root.todayD &&
                                        modelData.m === root.todayM &&
                                        modelData.y === root.todayY
                                    readonly property bool isSelected:
                                        modelData.day === root.selectedDate.getDate() &&
                                        modelData.m === root.selectedDate.getMonth() &&
                                        modelData.y === root.selectedDate.getFullYear()
                                    readonly property bool hasTasks:
                                        root.taskCountForDate(
                                            modelData.y, modelData.m, modelData.day
                                        ) > 0

                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: 31

                                    Rectangle {
                                        visible: dayCell.isSelected || dayMouse.containsMouse
                                        x: 0
                                        y: Tokens.buttonShadowOffset
                                        width: parent.width
                                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                        radius: Tokens.radiusSm
                                        color: Tokens.hardShadowColor
                                    }

                                    Rectangle {
                                        x: 0
                                        y: dayMouse.pressed ? Tokens.pressShiftY : 0
                                        width: parent.width
                                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                        radius: Tokens.radiusSm
                                        color: dayCell.isSelected
                                            ? Tokens.accent
                                            : (dayMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0)
                                        border.width: Tokens.outlineWidth
                                        border.color: dayCell.isSelected
                                            ? Tokens.outlineContrast
                                            : (dayCell.isToday ? Tokens.outlineActive : Tokens.outlineSubtle)

                                        Behavior on y {
                                            NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                                        }

                                        ThemedText {
                                            anchors.centerIn: parent
                                            anchors.verticalCenterOffset: dayCell.hasTasks ? -2 : 0
                                            text: String(dayCell.modelData.day)
                                            customSize: Constants.sizeXs + 2
                                            font.bold: dayCell.isToday || dayCell.isSelected
                                            color: dayCell.isSelected ? Tokens.surface0 : Tokens.textPrimary
                                            opacity: (!root.calendarExpanded || dayCell.modelData.inMonth || dayCell.isSelected) ? 1 : 0.35
                                        }

                                        Rectangle {
                                            visible: dayCell.hasTasks
                                            width: 4
                                            height: 4
                                            radius: 2
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom
                                            anchors.bottomMargin: 2
                                            color: dayCell.isSelected ? Tokens.surface0 : Tokens.accent
                                        }
                                    }

                                    MouseArea {
                                        id: dayMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectCalendarDate(dayCell.modelData)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            TaskPlanner {
                id: taskPlanner

                Layout.fillWidth: true
                Layout.fillHeight: true
                controller: root
            }
        }
    }
}
