import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

// User-configurable bar button with custom icon/label/tooltip and click action.
Rectangle {
    id: root

    property var widgetConfig: ({})
    property string instanceId: ""
    property string laneId: ""
    property bool compact: false
    property bool flat: false

    readonly property string iconName: (widgetConfig && widgetConfig.icon !== undefined) ? String(widgetConfig.icon).trim() : "pixel-sparkles"
    readonly property string labelText: (widgetConfig && widgetConfig.label !== undefined) ? String(widgetConfig.label).trim() : "Action"
    readonly property bool showIcon: (widgetConfig && widgetConfig.showIcon !== undefined) ? Boolean(widgetConfig.showIcon) : true
    readonly property bool showLabel: (widgetConfig && widgetConfig.showLabel !== undefined) ? Boolean(widgetConfig.showLabel) : true
    readonly property string tooltipText: (widgetConfig && widgetConfig.tooltip !== undefined) ? String(widgetConfig.tooltip).trim() : ""
    readonly property bool hasContent: (showIcon && iconName !== "") || (showLabel && labelText !== "")
    readonly property bool transparentIdle: root.flat || root.compact
    readonly property int horizPad: root.compact ? Constants.size2Xs : Constants.sizeXs

    implicitHeight: root.compact ? 22 : SettingsService.barWidgetHeight
    implicitWidth: Math.max(implicitHeight, row.implicitWidth + (horizPad * 2))
    width: implicitWidth
    height: implicitHeight
    radius: (Tokens.pixelMode || DisplayProfileService.gameModeActive) ? 0 : height / 2
    color: {
        if (mouseArea.containsMouse || mouseArea.pressed)
            return Tokens.surface2;
        return root.transparentIdle ? "transparent" : Tokens.surface1;
    }
    border.width: (root.transparentIdle && !mouseArea.containsMouse && !mouseArea.pressed) ? 0 : Tokens.outlineWidth
    border.color: (mouseArea.containsMouse || mouseArea.pressed) ? Tokens.outlineActive : Tokens.outlineSubtle
    scale: DisplayProfileService.gameModeActive ? 1 : (mouseArea.pressed ? 0.94 : (mouseArea.containsMouse ? 1.04 : 1))

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: Constants.size2Xs

        SvgIcon {
            visible: (root.showIcon && root.iconName !== "") || !root.hasContent
            icon: root.iconName !== "" ? root.iconName : "pixel-sparkles"
            iconSize: root.compact ? Constants.sizeSm : Constants.sizeMd
            iconColor: mouseArea.containsMouse ? Tokens.accent : Tokens.textPrimary
            flat: true
            Layout.alignment: Qt.AlignVCenter
        }

        ThemedText {
            visible: root.showLabel && root.labelText !== ""
            text: root.labelText
            customSize: root.compact ? 11 : Constants.sizeSm
            font.weight: Font.DemiBold
            color: mouseArea.containsMouse ? Tokens.accent : Tokens.textPrimary
            Layout.alignment: Qt.AlignVCenter
        }
    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: {
            const action = (root.widgetConfig && root.widgetConfig.onClickAction !== undefined)
                ? String(root.widgetConfig.onClickAction)
                : "";
            if (!BarWidgetRegistry.executeAction(action))
                BarWidgetRegistry.openWidgetConfig(root.instanceId, root.laneId);
        }
    }

    ThemedTooltip {
        visible: root.tooltipText !== "" && mouseArea.containsMouse
        text: root.tooltipText
    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animFast
        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animFast
            easing.type: Easing.OutBack
        }
    }
}
