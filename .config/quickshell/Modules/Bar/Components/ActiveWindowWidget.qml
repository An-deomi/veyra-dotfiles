import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Focused window icon and elided title widget for Convex and Island bars.
Rectangle {
    id: root

    property var widgetConfig: ({})
    property bool compact: false
    property bool flat: false

    readonly property var hyprTop: Hyprland.activeToplevel
    readonly property var waylandTop: ToplevelManager.activeToplevel
    readonly property string appClass: {
        if (hyprTop) {
            if (hyprTop.wayland && hyprTop.wayland.appId)
                return String(hyprTop.wayland.appId);
            if (hyprTop.lastIpcObject && hyprTop.lastIpcObject["class"])
                return String(hyprTop.lastIpcObject["class"]);
        }
        if (waylandTop && waylandTop.appId)
            return String(waylandTop.appId);
        return "";
    }
    readonly property string rawTitle: {
        if (hyprTop && hyprTop.title)
            return String(hyprTop.title).trim();
        if (waylandTop && waylandTop.title)
            return String(waylandTop.title).trim();
        return "";
    }
    readonly property bool hasApp: rawTitle !== "" || appClass !== ""
    readonly property bool showIcon: (widgetConfig && widgetConfig.showIcon !== undefined) ? Boolean(widgetConfig.showIcon) : true
    readonly property bool showLabel: (widgetConfig && widgetConfig.showLabel !== undefined) ? Boolean(widgetConfig.showLabel) : true
    readonly property int maxWidth: Math.max(60, Math.min(360, Math.round(Number(widgetConfig && widgetConfig.maxWidth) || (compact ? 120 : 180))))
    readonly property string fallbackText: (widgetConfig && widgetConfig.fallbackText !== undefined) ? String(widgetConfig.fallbackText) : "Desktop"
    readonly property string displayTitle: hasApp ? (rawTitle !== "" ? rawTitle : appClass) : fallbackText
    readonly property string iconPath: {
        if (appClass === "")
            return "";
        const entry = DesktopEntries.heuristicLookup(appClass);
        if (entry && entry.icon) {
            if (entry.icon.startsWith("/"))
                return "file://" + entry.icon;
            const resolved = Quickshell.iconPath(entry.icon, true);
            if (resolved)
                return resolved;
        }
        return Quickshell.iconPath(appClass.toLowerCase(), true) || "";
    }
    readonly property bool transparentIdle: root.flat || root.compact
    readonly property int horizPad: root.compact ? Constants.size2Xs : Constants.sizeXs
    readonly property int iconPx: root.compact ? 13 : 15
    readonly property int maxTextWidth: Math.max(
        24,
        root.maxWidth - (horizPad * 2) - (root.showIcon ? (iconPx + Constants.size2Xs) : 0)
    )

    implicitHeight: root.compact ? 22 : SettingsService.barWidgetHeight
    implicitWidth: Math.min(
        root.maxWidth,
        Math.max(
            implicitHeight,
            row.implicitWidth + (horizPad * 2)
        )
    )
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
    clip: true

    RowLayout {
        id: row

        anchors.centerIn: parent
        spacing: Constants.size2Xs

        Item {
            visible: root.showIcon
            Layout.preferredWidth: root.iconPx
            Layout.preferredHeight: root.iconPx
            Layout.alignment: Qt.AlignVCenter

            Image {
                id: appIcon

                anchors.fill: parent
                source: root.hasApp ? root.iconPath : ""
                sourceSize: Qt.size(32, 32)
                fillMode: Image.PreserveAspectFit
                smooth: !Tokens.pixelMode
                mipmap: !Tokens.pixelMode
                asynchronous: true
                visible: root.hasApp && status === Image.Ready && String(source) !== ""
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: "pixel-window"
                iconSize: root.iconPx
                iconColor: root.hasApp ? Tokens.accent : Tokens.textMuted
                flat: true
                visible: !root.hasApp || appIcon.status !== Image.Ready || String(appIcon.source) === ""
            }
        }

        ThemedText {
            id: titleText

            visible: root.showLabel && root.displayTitle !== ""
            text: root.displayTitle
            customSize: root.compact ? 11 : Constants.sizeSm
            font.weight: Font.DemiBold
            color: root.hasApp ? Tokens.textPrimary : Tokens.textMuted
            elide: Text.ElideRight
            maximumLineCount: 1
            Layout.alignment: Qt.AlignVCenter
            Layout.maximumWidth: root.maxTextWidth
            Layout.preferredWidth: Math.min(implicitWidth, root.maxTextWidth)
        }
    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton
        onClicked: AppState.toggleWidget("islandOverview")
    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animFast
        }
    }
}
