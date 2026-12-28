import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Rectangle {
    id: root

    property var widget: null
    property string widgetId: ""
    property string icon: ""
    property int iconSize: Constants.sizeLg
    property int fontSize: Constants.sizeSm
    property color iconColor: Tokens.textPrimary
    property bool hasBackground: false
    property color backgroundColor: Tokens.surface1
    property color hoverBackgroundColor: Tokens.surface2

    implicitHeight: hasBackground ? SettingsService.barWidgetHeight : (svgIcon.implicitHeight > 0 ? svgIcon.implicitHeight : iconSize)
    implicitWidth: hasBackground ? height : (svgIcon.implicitWidth > 0 ? svgIcon.implicitWidth : iconSize)
    Layout.preferredHeight: hasBackground ? SettingsService.barWidgetHeight : implicitHeight
    Layout.preferredWidth: implicitWidth
    radius: (Tokens.pixelMode || DisplayProfileService.gameModeActive) ? 0 : (hasBackground ? height / 2 : Constants.sizeLg)
    antialiasing: !Tokens.pixelMode
    color: hasBackground ? ((mouseArea.containsMouse || mouseArea.pressed) ? Tokens.surface2 : Tokens.surface1) : "transparent"
    border.width: hasBackground ? Tokens.outlineWidth : 0
    border.color: hasBackground ? ((mouseArea.containsMouse || mouseArea.pressed) ? Tokens.outlineActive : Tokens.outlineSubtle) : "transparent"
    scale: DisplayProfileService.gameModeActive ? 1 : (mouseArea.pressed ? 0.95 : (mouseArea.containsMouse ? 1.05 : 1))

    SvgIcon {
        id: svgIcon

        anchors.centerIn: parent
        icon: root.icon
        iconSize: root.iconSize
        flat: true
        iconColor: (!root.hasBackground && mouseArea.containsMouse) ? Tokens.accent : root.iconColor
    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.widgetId !== "")
                AppState.toggleWidget(root.widgetId);
            else if (root.widget)
                root.widget.isOpen = !root.widget.isOpen;
        }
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
