import QtQuick
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    readonly property var layouts: SettingsService.enabledKbLayouts || []
    readonly property bool shouldShow: SettingsService.barKbLayoutBadgeEnabled && layouts.length > 1
    readonly property string badgeLabel: {
        const code = String(HyprlandService.keyboardLayout || "").trim().toLowerCase();
        if (code === "us" || code === "en" || code.startsWith("english"))
            return "EN";
        if (code === "ara" || code === "ar" || code.startsWith("arabic"))
            return "ع";
        return code.slice(0, 2).toUpperCase() || "EN";
    }

    visible: shouldShow
    implicitWidth: shouldShow ? Math.max(22, layoutText.implicitWidth + 10) : 0
    implicitHeight: 20
    width: implicitWidth
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        radius: Tokens.pixelMode ? 0 : Tokens.radiusXs
        color: kbHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1
        border.width: 1
        border.color: kbHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

        ThemedText {
            id: layoutText

            anchors.centerIn: parent
            text: root.badgeLabel
            customSize: 9
            font.family: Tokens.displayFontFamily
            font.bold: true
            color: kbHover.hovered ? Tokens.accent : Tokens.textPrimary
        }
    }

    HoverHandler {
        id: kbHover
        cursorShape: Qt.PointingHandCursor
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            SettingsService.playUiSound("ui-tick");
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"]);
        }
    }

    ThemedTooltip {
        visible: kbHover.hovered
        text: "Keyboard layout: " + String(HyprlandService.keyboardLayout || "us") + " (click to switch)"
    }
}
