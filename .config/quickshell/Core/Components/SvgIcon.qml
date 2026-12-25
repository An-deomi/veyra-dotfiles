import QtQuick
import QtQuick.Controls.impl
import Quickshell
import qs.Core
import qs.Core.Services

Rectangle {
    id: root

    property string icon: ""
    property bool isActive: false
    property color iconColor: isActive ? Theme.fg : Theme.fg
    property bool flat: false
    property color bgColor: isActive ? Theme.accent : (flat ? "transparent" : Theme.bg)
    property int iconSize: Constants.sizeLg
    property bool isCircle: false
    property bool useOriginalColors: false
    property bool crisp: false
    property bool useShippedFallback: false
    readonly property bool _effectiveCrisp: root.crisp || (typeof root.icon === "string" && root.icon.startsWith("pixel-"))
    readonly property int scaledIconSize: Math.round(iconSize * SettingsService.fontScale)
    readonly property int status: iconImage.status

    signal clicked(var mouse)

    onIconChanged: useShippedFallback = false

    Connections {
        target: Theme
        function onThemeApplied() {
            root.useShippedFallback = false;
        }
    }

    color: root.bgColor
    implicitWidth: flat ? scaledIconSize : scaledIconSize + Constants.sizeLg
    implicitHeight: flat ? scaledIconSize : scaledIconSize + Constants.sizeLg
    radius: isCircle ? implicitWidth / 2 : Constants.sizeXs

    ColorImage {
        id: iconImage

        anchors.centerIn: parent
        asynchronous: true
        source: {
            if (!root.icon)
                return "";

            if (root.icon.startsWith("image://") || root.icon.startsWith("file://"))
                return root.icon;

            if (root.icon.startsWith("/"))
                return "file://" + root.icon;

            // Prefer wallpaper-colored copies written by the theme engine;
            // fall back declaratively to shipped defaults without breaking bindings.
            const baseDir = root.useShippedFallback ? Quickshell.shellDir : XdgPaths.dataDir;
            return "file://" + baseDir + "/assets/" + root.icon + ".svg";
        }
        onStatusChanged: {
            if (status === Image.Error && !root.useShippedFallback && root.icon !== ""
                    && !root.icon.startsWith("image://") && !root.icon.startsWith("file://") && !root.icon.startsWith("/")) {
                root.useShippedFallback = true;
            }
        }
        width: root.scaledIconSize
        height: root.scaledIconSize
        sourceSize.width: root.scaledIconSize
        sourceSize.height: root.scaledIconSize
        fillMode: Image.PreserveAspectFit
        smooth: !root._effectiveCrisp
        mipmap: !root._effectiveCrisp
        defaultColor: "transparent"
        color: root.useOriginalColors ? "transparent" : Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, 1)
        opacity: root.useOriginalColors ? 1.0 : root.iconColor.a
    }

}
