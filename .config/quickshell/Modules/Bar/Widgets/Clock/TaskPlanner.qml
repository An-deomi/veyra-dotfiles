import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils

// Task UI is separated from calendar/time rendering; ClockContent owns the task state.
ColumnLayout {
    id: planner

    property var controller: null

    function focusTaskField() {
        taskField.forceActiveFocus();
    }

    function clearTaskField() {
        taskField.text = "";
    }

    Layout.fillWidth: true
    spacing: 8

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        spacing: 6

        ThemedText {
            text: controller.taskViewMode === "day"
                ? "TASKS · " + Qt.formatDate(controller.selectedDate, "ddd, d MMM")
                : "ALL TASKS"
            customSize: Constants.sizeXs + 2
            font.weight: Font.Bold
            font.letterSpacing: 0.7
            color: Tokens.textPrimary
            Layout.fillWidth: true
            elide: Text.ElideRight
        }

        ThemedText {
            visible: controller.matchingTaskItems.length > 0
            text: controller.completedTaskCount + "/" +
                controller.matchingTaskItems.length + " done"
            customSize: Constants.sizeXs
            font.bold: true
            color: Tokens.textMuted
        }

        Item {
            Layout.preferredWidth: 30
            Layout.preferredHeight: 31

            Rectangle {
                x: 0
                y: Tokens.buttonShadowOffset
                width: parent.width
                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                radius: Tokens.radiusSm
                color: Tokens.hardShadowColor
            }

            Rectangle {
                x: 0
                y: addBtnMouse.pressed ? Tokens.pressShiftY : 0
                width: parent.width
                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                radius: Tokens.radiusSm
                color: controller.adding ? Tokens.accent : (addBtnMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: Tokens.outlineWidth
                border.color: controller.adding
                    ? Tokens.outlineContrast
                    : (addBtnMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                Behavior on y {
                    NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: controller.adding ? "pixel-close" : "pixel-plus"
                    crisp: true
                    iconSize: 13
                    flat: true
                    iconColor: controller.adding
                        ? Tokens.surface0
                        : (addBtnMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
                }
            }

            MouseArea {
                id: addBtnMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: controller.setAdding(!controller.adding)
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        spacing: 6

        Repeater {
            model: [
                { "label": "All tasks", "value": "all" },
                { "label": "Selected day", "value": "day" }
            ]

            Item {
                id: viewModePill
                required property var modelData
                readonly property bool isActive: controller.taskViewMode === modelData.value

                Layout.fillWidth: true
                Layout.preferredHeight: 31

                Rectangle {
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: modeMouse.pressed ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusSm
                    color: viewModePill.isActive ? Tokens.accent : (modeMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: viewModePill.isActive
                        ? Tokens.outlineContrast
                        : (modeMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                    Behavior on y {
                        NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                    }

                    ThemedText {
                        anchors.centerIn: parent
                        text: viewModePill.modelData.label
                        customSize: Constants.sizeXs + 1
                        font.bold: true
                        color: viewModePill.isActive ? Tokens.surface0 : Tokens.textPrimary
                    }
                }

                MouseArea {
                    id: modeMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        controller.taskViewMode = viewModePill.modelData.value;
                        controller.showCompletedTasks = false;
                        controller.editingIndex = -1;
                    }
                }
            }
        }
    }

    VeyraTextField {
        id: taskField

        visible: controller.adding
        Layout.fillWidth: true
        horizontalAlignment: TextUtils.isRtl(text) ? TextInput.AlignRight : TextInput.AlignLeft
        placeholderText: controller.taskViewMode === "day"
            ? "Task for " + Qt.formatDate(controller.selectedDate, "d MMM")
            : "New task (no due date)"
        onAccepted: {
            controller.addTask(text);
            text = "";
        }
        Keys.onEscapePressed: controller.setAdding(false)
    }

    ThemedText {
        visible: controller.completedTaskCount > 0
        text: (controller.showCompletedTasks ? "▾ Hide completed (" : "▸ Completed (") +
            controller.completedTaskCount + ")"
        color: Tokens.textMuted
        customSize: Constants.sizeXs + 1

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: controller.showCompletedTasks = !controller.showCompletedTasks
        }
    }

    ScrollView {
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(taskCol.implicitHeight, 148)
        visible: controller.visibleTaskItems.length > 0
        contentWidth: availableWidth
        clip: true

        ColumnLayout {
            id: taskCol

            width: parent.width
            spacing: 5

            Repeater {
                model: controller.visibleTaskItems

                Item {
                    id: taskRowItem
                    required property var modelData
                    readonly property int taskIndex: modelData.index
                    readonly property var taskData: modelData.task
                    readonly property bool isEditing:
                        controller.editingIndex === taskIndex

                    Layout.fillWidth: true
                    implicitHeight: (isEditing ? 108 : 36) + Tokens.buttonShadowOffset

                    Rectangle {
                        x: 0
                        y: Tokens.buttonShadowOffset
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusSm
                        color: taskRowItem.isEditing ? Tokens.surfaceAccentWarm : Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: taskRowItem.isEditing
                            ? Tokens.outlineActive
                            : (rowHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)
                        clip: true

                        HoverHandler {
                            id: rowHover
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 6
                            spacing: 4
                            visible: taskRowItem.isEditing

                            VeyraTextField {
                                id: editTaskNameField

                                Layout.fillWidth: true
                                implicitHeight: 32
                                text: controller.editText
                                customSize: 12
                                placeholderText: "Task name"
                                onTextEdited: controller.editText = text
                                onAccepted: controller.commitEdit(taskRowItem.taskIndex)
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                VeyraTextField {
                                    Layout.fillWidth: true
                                    implicitHeight: 30
                                    text: controller.editDueDate
                                    customSize: 11
                                    placeholderText: "Due date YYYY-MM-DD"
                                    onTextEdited: controller.editDueDate = text
                                    onAccepted: controller.commitEdit(taskRowItem.taskIndex)
                                }

                                Rectangle {
                                    Layout.preferredWidth: 66
                                    Layout.preferredHeight: 30
                                    radius: Tokens.radiusSm
                                    color: Tokens.surface0
                                    border.width: Tokens.outlineWidth
                                    border.color: controller.editPriority === "high" ? Tokens.outlineActive : Tokens.outlineSubtle

                                    ThemedText {
                                        anchors.centerIn: parent
                                        text: controller.editPriority.toUpperCase()
                                        customSize: Constants.sizeXs
                                        font.bold: true
                                        color: controller.editPriority === "high" ? Tokens.accent : Tokens.textPrimary
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: controller.editPriority =
                                            controller.nextPriority(controller.editPriority)
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                ThemedText {
                                    Layout.fillWidth: true
                                    text: controller.taskEditError
                                    visible: controller.taskEditError !== ""
                                    color: Tokens.danger
                                    customSize: Constants.sizeXs
                                    elide: Text.ElideRight
                                }

                                VeyraButton {
                                    text: "Cancel"
                                    implicitHeight: 26
                                    onClicked: {
                                        controller.editingIndex = -1;
                                        controller.taskEditError = "";
                                    }
                                }

                                VeyraButton {
                                    text: "Save"
                                    variant: "primary"
                                    implicitHeight: 26
                                    onClicked: controller.commitEdit(taskRowItem.taskIndex)
                                }
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8
                            visible: !taskRowItem.isEditing

                            Item {
                                Layout.preferredWidth: 20
                                Layout.preferredHeight: 22

                                Rectangle {
                                    x: 0
                                    y: 2
                                    width: 20
                                    height: 20
                                    radius: Tokens.radiusXs
                                    color: Tokens.hardShadowColor
                                }

                                Rectangle {
                                    x: 0
                                    y: checkMouse.pressed ? 2 : 0
                                    width: 20
                                    height: 20
                                    radius: Tokens.radiusXs
                                    color: taskRowItem.taskData.done ? Tokens.accent : Tokens.surface0
                                    border.width: Tokens.outlineWidth
                                    border.color: taskRowItem.taskData.done ? Tokens.outlineContrast : Tokens.outlineStrong

                                    Behavior on y {
                                        NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                                    }

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        visible: taskRowItem.taskData.done
                                        icon: "pixel-check"
                                        crisp: true
                                        iconSize: 12
                                        flat: true
                                        iconColor: Tokens.surface0
                                    }
                                }

                                MouseArea {
                                    id: checkMouse

                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controller.toggleTask(taskRowItem.taskIndex)
                                }
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: taskRowItem.taskData.text
                                horizontalAlignment: TextUtils.isRtl(text) ? Text.AlignRight : Text.AlignLeft
                                elide: Text.ElideRight
                                color: taskRowItem.taskData.done ? Tokens.textMuted : Tokens.textPrimary
                                font.strikeout: taskRowItem.taskData.done

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controller.toggleTask(taskRowItem.taskIndex)
                                }
                            }

                            ThemedText {
                                visible: Boolean(taskRowItem.taskData.dueDate)
                                text: controller.formatDueDate(taskRowItem.taskData.dueDate || "")
                                customSize: Constants.sizeXs
                                color: Tokens.textMuted
                            }

                            ThemedText {
                                visible: taskRowItem.taskData.priority !== "normal"
                                text: taskRowItem.taskData.priority === "high" ? "!" : "↓"
                                font.bold: true
                                color: taskRowItem.taskData.priority === "high" ? Tokens.accent : Tokens.textMuted

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controller.cycleTaskPriority(taskRowItem.taskIndex)
                                }
                            }

                            ThemedText {
                                text: "✎"
                                color: Tokens.textMuted

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: controller.beginEdit(taskRowItem.taskIndex)
                                }
                            }

                            SvgIconButton {
                                icon: "pixel-trash"
                                crisp: true
                                iconSize: 12
                                padding: 2
                                flat: true
                                iconColor: Tokens.textMuted
                                hoverColor: Tokens.danger
                                onClicked: controller.removeTask(taskRowItem.taskIndex)
                            }
                        }
                    }
                }
            }
        }
    }

    ThemedText {
        visible: controller.visibleTaskItems.length === 0 && !controller.adding
        text: controller.matchingTaskItems.length > 0
            ? "All done! Open Completed to review."
            : (controller.taskViewMode === "day"
                ? "Nothing scheduled for this day. Tap + to add one."
                : "No tasks yet. Tap + to add one.")
        color: Tokens.textMuted
        customSize: Constants.sizeXs + 1
        Layout.fillWidth: true
        elide: Text.ElideRight
    }

    RowLayout {
        visible: controller.lastDeletedTask !== null
        Layout.fillWidth: true
        Layout.fillHeight: false
        spacing: 8

        ThemedText {
            Layout.fillWidth: true
            text: "Task deleted"
            color: Tokens.textMuted
            customSize: Constants.sizeXs
        }

        ThemedText {
            text: "Undo"
            color: Tokens.accent
            font.bold: true
            customSize: Constants.sizeXs + 1

            MouseArea {
                anchors.fill: parent
                anchors.margins: -4
                cursorShape: Qt.PointingHandCursor
                onClicked: controller.undoDelete()
            }
        }
    }

    Item { Layout.fillHeight: true }
}
