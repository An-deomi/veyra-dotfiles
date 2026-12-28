import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Components
import qs.Modules.Settings.Components

// Single focused inspector tray for the selected bar capsule or notch.
Rectangle {
    id: tray

    property string activeSlot: "left"
    property string selectedWidgetId: ""
    property bool pickerOpen: false
    property bool isCenterIsland: false
    property bool isCompactSlot: false
    property string slotDisplayTitle: ""
    property string slotDescription: ""
    property var activeLaneWidgets: []
    property var catalogWidgets: []
    property var quickIcons: []

    readonly property bool hasValidSelection: !tray.isCenterIsland
        && tray.selectedWidgetId !== ""
        && (tray.activeLaneWidgets || []).indexOf(tray.selectedWidgetId) !== -1

    signal widgetSelected(string instanceId)
    signal pickerToggled(bool open)

    function iconForInstance(instanceId) {
        const base = BarWidgetRegistry.baseType(instanceId);
        const cfg = BarWidgetRegistry.resolvedConfig(instanceId, SettingsService.barWidgetConfigs);
        if (base === "custom_button" && String(cfg.icon || "").trim() !== "")
            return String(cfg.icon).trim();
        const meta = BarWidgetRegistry.metaFor(base);
        return meta ? meta.icon : "pixel-apps";
    }

    function isBaseTypeInLane(baseId) {
        const list = tray.activeLaneWidgets || [];
        for (let i = 0; i < list.length; i++) {
            if (BarWidgetRegistry.baseType(list[i]) === baseId)
                return true;
        }
        return false;
    }

    Layout.fillWidth: true
    Layout.preferredHeight: trayCol.implicitHeight + Tokens.spaceMd * 2
    implicitHeight: trayCol.implicitHeight + Tokens.spaceMd * 2
    radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
    antialiasing: !Tokens.pixelMode
    color: Tokens.surface0
    border.width: Tokens.outlineWidth
    border.color: Tokens.outlineStrong

    ColumnLayout {
        id: trayCol

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Tokens.spaceMd
        spacing: Tokens.spaceSm

        // Inspector Header
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 1

                RowLayout {
                    spacing: Tokens.spaceXs

                    ThemedText {
                        text: tray.slotDisplayTitle
                        customSize: Constants.sizeSm + 1
                        font.family: Tokens.displayFontFamily
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                    }

                    Rectangle {
                        radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                        color: tray.isCenterIsland ? Tokens.surfaceAccentWarm : Tokens.surface2
                        border.width: 1
                        border.color: tray.isCenterIsland ? Tokens.outlineActive : Tokens.outlineSubtle
                        implicitWidth: trayBadge.implicitWidth + 12
                        implicitHeight: 18

                        ThemedText {
                            id: trayBadge

                            anchors.centerIn: parent
                            text: tray.isCenterIsland ? "AUTO MORPH" : (tray.activeLaneWidgets.length + (tray.activeLaneWidgets.length === 1 ? " widget" : " widgets"))
                            customSize: 10
                            font.weight: Font.Bold
                            color: tray.isCenterIsland ? Tokens.accent : Tokens.textMuted
                        }
                    }
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: tray.slotDescription
                    customSize: Constants.sizeXs
                    color: Tokens.textMuted
                    wrapMode: Text.WordWrap
                }
            }

            ThemedText {
                visible: !tray.isCenterIsland
                text: "Middle-click bar to inspect"
                customSize: 10
                color: Tokens.textMuted
            }
        }

        // Center Island Idle Selector + Auto Morph Note
        ColumnLayout {
            visible: tray.isCenterIsland
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? implicitHeight : 0
            spacing: Tokens.spaceSm

            SettingSegmented {
                label: "Idle Content"
                description: "Choose what stays visible in the center capsule when idle."
                model: [
                    { "text": "Clock", "value": "clock" },
                    { "text": "Workspaces", "value": "workspaces" },
                    { "text": "Clock + Workspaces", "value": "clock_workspaces" }
                ]
                currentValue: SettingsService.islandCenterWidget
                defaultValue: "clock_workspaces"
                onActivated: (value) => SettingsService.islandCenterWidget = value
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: infoRow.implicitHeight + Tokens.spaceSm * 2
                radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                color: Tokens.surface1
                border.width: 1
                border.color: Tokens.outlineSubtle

                RowLayout {
                    id: infoRow

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Tokens.spaceSm
                    spacing: Tokens.spaceXs

                    SvgIcon {
                        icon: "pixel-info"
                        iconSize: 14
                        iconColor: Tokens.accent
                        flat: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: "Notifications, event toasts, media alerts, and overview morphs on the Center Island remain automatic."
                        customSize: Constants.sizeXs
                        color: Tokens.textMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }

        // Editable Lane Widget Chips Flow
        Flow {
            visible: !tray.isCenterIsland
            Layout.fillWidth: true
            spacing: Tokens.spaceXs

            Repeater {
                model: tray.isCenterIsland ? [] : tray.activeLaneWidgets

                delegate: Rectangle {
                    id: widgetChip

                    required property string modelData
                    required property int index
                    readonly property string instId: modelData
                    readonly property bool selected: tray.selectedWidgetId === instId

                    implicitWidth: chipInner.implicitWidth + Tokens.spaceSm
                    implicitHeight: 34
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                    antialiasing: !Tokens.pixelMode
                    color: widgetChip.selected
                        ? Tokens.surfaceAccentWarm
                        : (chipBodyMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                    border.width: widgetChip.selected ? Tokens.outlineWidth : 1
                    border.color: widgetChip.selected
                        ? Tokens.outlineActive
                        : (chipBodyMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle)

                    RowLayout {
                        id: chipInner

                        anchors.centerIn: parent
                        spacing: 4

                        Item {
                            Layout.preferredWidth: chipLabelRow.implicitWidth + 6
                            Layout.preferredHeight: 28

                            RowLayout {
                                id: chipLabelRow

                                anchors.centerIn: parent
                                spacing: 5

                                SvgIcon {
                                    icon: tray.iconForInstance(widgetChip.instId)
                                    iconSize: 13
                                    iconColor: widgetChip.selected ? Tokens.accent : Tokens.textPrimary
                                    flat: true
                                }

                                ThemedText {
                                    text: BarWidgetRegistry.displayName(widgetChip.instId, SettingsService.barWidgetConfigs)
                                    customSize: Constants.sizeXs + 1
                                    font.weight: widgetChip.selected ? Font.Bold : Font.DemiBold
                                    color: widgetChip.selected ? Tokens.accent : Tokens.textPrimary
                                }
                            }

                            MouseArea {
                                id: chipBodyMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    tray.widgetSelected(widgetChip.selected ? "" : widgetChip.instId);
                                }
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 1
                            Layout.preferredHeight: 16
                            color: Tokens.outlineSubtle
                        }

                        SvgIconButton {
                            icon: "pixel-chevron-left"
                            crisp: true
                            iconSize: 10
                            flat: true
                            enabled: widgetChip.index > 0
                            opacity: enabled ? 0.9 : 0.3
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 22
                            onClicked: SettingsService.moveBarWidget(tray.activeSlot, widgetChip.index, -1)
                        }

                        SvgIconButton {
                            icon: "pixel-chevron-right"
                            crisp: true
                            iconSize: 10
                            flat: true
                            enabled: widgetChip.index < (tray.activeLaneWidgets.length - 1)
                            opacity: enabled ? 0.9 : 0.3
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 22
                            onClicked: SettingsService.moveBarWidget(tray.activeSlot, widgetChip.index, 1)
                        }

                        SvgIconButton {
                            icon: "pixel-close"
                            crisp: true
                            iconSize: 10
                            flat: true
                            hoverColor: Tokens.danger
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 22
                            onClicked: {
                                if (widgetChip.selected)
                                    tray.widgetSelected("");
                                SettingsService.removeBarWidget(tray.activeSlot, widgetChip.index);
                            }
                        }
                    }
                }
            }

            // + Add chip
            Rectangle {
                id: addChip

                implicitWidth: addChipRow.implicitWidth + Tokens.spaceMd * 1.5
                implicitHeight: 34
                radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                antialiasing: !Tokens.pixelMode
                color: tray.pickerOpen
                    ? Tokens.surfaceAccentWarm
                    : (addChipMouse.containsMouse ? Tokens.surface2 : "transparent")
                border.width: tray.pickerOpen ? Tokens.outlineWidth : 1
                border.color: tray.pickerOpen
                    ? Tokens.outlineActive
                    : (addChipMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong)

                RowLayout {
                    id: addChipRow

                    anchors.centerIn: parent
                    spacing: 4

                    SvgIcon {
                        icon: tray.pickerOpen ? "pixel-close" : "pixel-plus"
                        crisp: true
                        iconSize: 11
                        iconColor: (tray.pickerOpen || addChipMouse.containsMouse) ? Tokens.accent : Tokens.textPrimary
                        flat: true
                    }

                    ThemedText {
                        text: tray.pickerOpen ? "Close" : "Add"
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.Bold
                        color: (tray.pickerOpen || addChipMouse.containsMouse) ? Tokens.accent : Tokens.textPrimary
                    }
                }

                MouseArea {
                    id: addChipMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tray.pickerToggled(!tray.pickerOpen)
                }
            }
        }

        // Compact Add-Widget Picker Grid
        Rectangle {
            visible: !tray.isCenterIsland && tray.pickerOpen
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? (pickerCol.implicitHeight + Tokens.spaceMd * 2) : 0
            implicitHeight: pickerCol.implicitHeight + Tokens.spaceMd * 2
            radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
            color: Tokens.surface1
            border.width: 1
            border.color: Tokens.outlineStrong

            ColumnLayout {
                id: pickerCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.spaceMd
                spacing: Tokens.spaceXs

                ThemedText {
                    text: tray.isCompactSlot ? "ADD COMPACT WIDGET" : "ADD WIDGET TO " + tray.slotDisplayTitle.toUpperCase()
                    customSize: 10
                    font.weight: Font.Bold
                    color: Tokens.textMuted
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: tray.catalogWidgets

                        delegate: Rectangle {
                            id: pickOption

                            required property var modelData
                            readonly property bool alreadyAdded: !modelData.allowMultiple && tray.isBaseTypeInLane(modelData.id)

                            implicitWidth: pickOptRow.implicitWidth + Tokens.spaceMd
                            implicitHeight: 30
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                            color: pickOption.alreadyAdded
                                ? Tokens.surface0
                                : (pickOptMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2)
                            border.width: 1
                            border.color: pickOption.alreadyAdded
                                ? Tokens.outlineSubtle
                                : (pickOptMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong)
                            opacity: pickOption.alreadyAdded ? 0.45 : 1.0

                            RowLayout {
                                id: pickOptRow

                                anchors.centerIn: parent
                                spacing: 4

                                SvgIcon {
                                    icon: pickOption.modelData.icon || "pixel-apps"
                                    iconSize: 12
                                    iconColor: (pickOptMouse.containsMouse && !pickOption.alreadyAdded) ? Tokens.accent : Tokens.textPrimary
                                    flat: true
                                }

                                ThemedText {
                                    text: pickOption.modelData.label
                                    customSize: Constants.sizeXs + 1
                                    font.weight: Font.DemiBold
                                    color: pickOption.alreadyAdded ? Tokens.textMuted : Tokens.textPrimary
                                }
                            }

                            MouseArea {
                                id: pickOptMouse

                                anchors.fill: parent
                                enabled: !pickOption.alreadyAdded
                                hoverEnabled: true
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    const addedId = SettingsService.addBarWidget(tray.activeSlot, pickOption.modelData.id);
                                    tray.pickerToggled(false);
                                    if (addedId !== "" && (pickOption.modelData.id === "custom_button" || pickOption.modelData.id === "spacer" || pickOption.modelData.id === "active_window"))
                                        tray.widgetSelected(addedId);
                                }
                            }

                            ThemedTooltip {
                                visible: pickOptMouse.containsMouse && String(pickOption.modelData.description || "") !== ""
                                text: pickOption.alreadyAdded
                                    ? (pickOption.modelData.label + " is already in this slot")
                                    : String(pickOption.modelData.description || "")
                            }
                        }
                    }
                }
            }
        }

        // Inline Config Panel for Selected Widget Chip (collapses strictly to 0px when inactive)
        Loader {
            id: configLoader

            active: tray.hasValidSelection
            visible: active
            Layout.fillWidth: true
            Layout.preferredHeight: (active && item) ? item.implicitHeight : 0
            Layout.topMargin: visible ? Tokens.space2Xs : 0

            sourceComponent: Component {
                Rectangle {
                    id: configCard

                    readonly property string instId: tray.selectedWidgetId
                    readonly property string wType: BarWidgetRegistry.baseType(instId)
                    readonly property var cfg: BarWidgetRegistry.resolvedConfig(instId, SettingsService.barWidgetConfigs)
                    readonly property var defaults: BarWidgetRegistry.defaultConfigFor(wType)

                    implicitHeight: cfgCol.implicitHeight + Tokens.spaceMd * 2
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    function patchConfig(patch) {
                        SettingsService.setWidgetConfig(configCard.instId, patch);
                    }

                    function syncTextFields() {
                        if (!cbLabelField.activeFocus)
                            cbLabelField.text = String(configCard.cfg.label || "");
                        if (!cbIconField.activeFocus)
                            cbIconField.text = String(configCard.cfg.icon || "pixel-sparkles");
                        if (!cbTooltipField.activeFocus)
                            cbTooltipField.text = String(configCard.cfg.tooltip || "");
                        if (!awFallbackField.activeFocus)
                            awFallbackField.text = String(configCard.cfg.fallbackText || "Desktop");
                        if (!clickActionField.activeFocus)
                            clickActionField.text = String(configCard.cfg.onClickAction || "");
                        if (!midActionField.activeFocus)
                            midActionField.text = String(configCard.cfg.onMiddleClickAction || "");
                        if (!scrollUpField.activeFocus)
                            scrollUpField.text = String(configCard.cfg.onScrollUpAction || "");
                        if (!scrollDownField.activeFocus)
                            scrollDownField.text = String(configCard.cfg.onScrollDownAction || "");
                    }

                    Component.onCompleted: syncTextFields()
                    onInstIdChanged: syncTextFields()

                    Connections {
                        target: SettingsService

                        function onBarWidgetConfigsChanged() {
                            configCard.syncTextFields();
                        }
                    }

                    ColumnLayout {
                        id: cfgCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Tokens.spaceMd
                        spacing: Tokens.spaceSm

                        RowLayout {
                            Layout.fillWidth: true

                            SvgIcon {
                                icon: tray.iconForInstance(configCard.instId)
                                iconSize: 14
                                iconColor: Tokens.accent
                                flat: true
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: BarWidgetRegistry.displayName(configCard.instId, SettingsService.barWidgetConfigs).toUpperCase() + "  ·  " + configCard.instId
                                customSize: 10
                                font.weight: Font.Bold
                                color: Tokens.accent
                                elide: Text.ElideRight
                            }

                            VeyraButton {
                                text: "Done"
                                variant: "ghost"
                                implicitHeight: 26
                                onClicked: tray.widgetSelected("")
                            }
                        }

                        SettingToggle {
                            visible: configCard.wType !== "spacer"
                            label: "Show Icon"
                            description: "Display widget icon where supported."
                            checked: Boolean(configCard.cfg.showIcon)
                            defaultValue: Boolean(configCard.defaults.showIcon)
                            onToggled: (checked) => configCard.patchConfig({ "showIcon": checked })
                        }

                        SettingToggle {
                            visible: configCard.wType !== "spacer"
                            label: "Show Label"
                            description: "Display widget text label where supported."
                            checked: Boolean(configCard.cfg.showLabel)
                            defaultValue: Boolean(configCard.defaults.showLabel)
                            onToggled: (checked) => configCard.patchConfig({ "showLabel": checked })
                        }

                        SettingSpinBox {
                            visible: configCard.wType !== "spacer"
                            label: "Scale"
                            description: "Resize this widget instance independently."
                            from: 70
                            to: 150
                            stepSize: 5
                            value: Math.round((Number(configCard.cfg.scale) || 1.0) * 100)
                            defaultValue: 100
                            suffix: "%"
                            onMoved: (value) => configCard.patchConfig({ "scale": Math.max(70, Math.min(150, Math.round(value))) / 100 })
                        }

                        SettingSpinBox {
                            visible: configCard.wType === "spacer"
                            label: "Spacer Width"
                            description: "Horizontal transparent gap width in pixels."
                            from: 4
                            to: 160
                            stepSize: 4
                            value: Math.max(4, Math.min(160, Math.round(Number(configCard.cfg.width) || 16)))
                            defaultValue: 16
                            suffix: "px"
                            onMoved: (value) => configCard.patchConfig({ "width": Math.max(4, Math.min(160, Math.round(value))) })
                        }

                        // Custom Button fields
                        VeyraTextField {
                            id: cbLabelField

                            visible: configCard.wType === "custom_button"
                            Layout.fillWidth: true
                            label: "Label"
                            placeholderText: "Action"
                            showSubmitHint: true
                            onEditingFinished: configCard.patchConfig({ "label": text })
                        }

                        VeyraTextField {
                            id: cbIconField

                            visible: configCard.wType === "custom_button"
                            Layout.fillWidth: true
                            label: "Icon"
                            placeholderText: "pixel-sparkles"
                            showSubmitHint: true
                            onEditingFinished: configCard.patchConfig({ "icon": text.trim() || "pixel-sparkles" })
                        }

                        Flow {
                            visible: configCard.wType === "custom_button"
                            Layout.fillWidth: true
                            spacing: Tokens.space2Xs

                            Repeater {
                                model: tray.quickIcons

                                delegate: Rectangle {
                                    required property string modelData
                                    readonly property bool active: String(configCard.cfg.icon || "pixel-sparkles") === modelData

                                    width: 28
                                    height: 28
                                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                                    color: active ? Tokens.surfaceAccentWarm : Tokens.surface2
                                    border.width: 1
                                    border.color: active ? Tokens.outlineActive : Tokens.outlineSubtle

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: modelData
                                        iconSize: 14
                                        iconColor: active ? Tokens.accent : Tokens.textPrimary
                                        flat: true
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            cbIconField.text = modelData;
                                            configCard.patchConfig({ "icon": modelData });
                                        }
                                    }
                                }
                            }
                        }

                        VeyraTextField {
                            id: cbTooltipField

                            visible: configCard.wType === "custom_button"
                            Layout.fillWidth: true
                            label: "Tooltip"
                            placeholderText: "Optional hover tooltip"
                            showSubmitHint: true
                            onEditingFinished: configCard.patchConfig({ "tooltip": text })
                        }

                        // Active Window fields
                        SettingSpinBox {
                            visible: configCard.wType === "active_window"
                            label: "Max Width"
                            description: "Maximum width before truncating the window title."
                            from: 80
                            to: 360
                            stepSize: 10
                            value: Math.max(80, Math.min(360, Math.round(Number(configCard.cfg.maxWidth) || 180)))
                            defaultValue: 180
                            suffix: "px"
                            onMoved: (value) => configCard.patchConfig({ "maxWidth": Math.max(80, Math.min(360, Math.round(value))) })
                        }

                        VeyraTextField {
                            id: awFallbackField

                            visible: configCard.wType === "active_window"
                            Layout.fillWidth: true
                            label: "Empty Desktop Label"
                            placeholderText: "Desktop"
                            showSubmitHint: true
                            onEditingFinished: configCard.patchConfig({ "fallbackText": text })
                        }

                        // Action bindings (2-column compact grid on wider trays)
                        ColumnLayout {
                            visible: configCard.wType !== "spacer"
                            Layout.fillWidth: true
                            spacing: Tokens.spaceXs

                            ThemedText {
                                text: "ACTIONS"
                                customSize: 10
                                font.weight: Font.Bold
                                color: Tokens.textMuted
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: "Shell command, widget:<id>, ipc:<target> <fn>, or hypr:<cmd>. Leave blank for default."
                                customSize: 10
                                color: Tokens.textMuted
                                wrapMode: Text.WordWrap
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: width >= 520 ? 2 : 1
                                columnSpacing: Tokens.spaceSm
                                rowSpacing: Tokens.spaceSm

                                VeyraTextField {
                                    id: clickActionField

                                    Layout.fillWidth: true
                                    label: "Left-Click Action"
                                    placeholderText: "e.g. kitty or widget:controlCenter"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "onClickAction": text.trim() })
                                }

                                VeyraTextField {
                                    id: midActionField

                                    Layout.fillWidth: true
                                    label: "Middle-Click Action"
                                    placeholderText: "Blank opens this panel"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "onMiddleClickAction": text.trim() })
                                }

                                VeyraTextField {
                                    id: scrollUpField

                                    Layout.fillWidth: true
                                    label: "Scroll Up Action"
                                    placeholderText: "Optional wheel-up command"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "onScrollUpAction": text.trim() })
                                }

                                VeyraTextField {
                                    id: scrollDownField

                                    Layout.fillWidth: true
                                    label: "Scroll Down Action"
                                    placeholderText: "Optional wheel-down command"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "onScrollDownAction": text.trim() })
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
