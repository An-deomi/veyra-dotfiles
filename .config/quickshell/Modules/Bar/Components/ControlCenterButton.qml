import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Rectangle {
    id: root

    property var notificationService: null
    property var controlCenterWidget: null
    property bool isHovered: mouseArea.containsMouse
    property bool isPressed: mouseArea.pressed
    readonly property bool isActive: AppState.isWidgetOpen("controlCenter")

    implicitHeight: SettingsService.barWidgetHeight
    implicitWidth: height
    width: implicitWidth
    height: implicitHeight
    Layout.preferredHeight: implicitHeight
    Layout.preferredWidth: implicitWidth
    Layout.alignment: Qt.AlignVCenter
    color: isActive ? Tokens.surfaceAccentWarm : (isHovered ? Tokens.surface2 : "transparent")
    radius: (Tokens.pixelMode || DisplayProfileService.gameModeActive) ? 0 : height / 2
    antialiasing: !Tokens.pixelMode
    border.width: (isActive || isHovered) ? Tokens.outlineWidth : 0
    border.color: isActive ? Tokens.outlineActive : Tokens.outlineSubtle
    visible: true
    scale: DisplayProfileService.gameModeActive ? 1 : (isPressed ? 0.92 : (isHovered ? 1.05 : 1))

    SvgIcon {
        id: tuneIcon

        anchors.centerIn: parent
        icon: "pixel-sliders"
        iconColor: root.isActive || root.isHovered ? Tokens.accent : Tokens.textPrimary
        iconSize: Constants.sizeLg
        flat: true

        Behavior on iconColor {
            ColorAnimation {
                duration: Constants.animFast
            }

        }

    }

    MouseArea {
        id: mouseArea

        z: 10
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            AppState.toggleWidget("controlCenter");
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
