import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray as QSSysTray
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Widgets.SystemTray
import qs.Modules.Clipboard
import qs.Modules.ControlCenter
import qs.Modules.Emoji
import qs.Modules.QuickNote
import qs.Modules.Launcher
import qs.Modules.Music
import qs.Modules.NotificationCenter
import qs.Modules.PowerMenu
import qs.Modules.ScreenCapture
import qs.Modules.WallpaperSelector

PanelWindow {
    id: root

    required property var notificationService
    readonly property int barHeight: Constants.size3Xl + 2
    readonly property int widgetOffset: barHeight + 8
    readonly property int edgeSpacing: 8
    readonly property bool isControlCenter: AppState.isWidgetOpen("controlCenter")
    readonly property bool isNotificationsCenter: AppState.isWidgetOpen("notificationsCenter")
    readonly property bool isQuickNote: AppState.isWidgetOpen("quicknote")
    readonly property bool isMusic: AppState.isWidgetOpen("music")
    readonly property bool isLauncher: AppState.isWidgetOpen("launcher")
    readonly property bool isClipboard: AppState.isWidgetOpen("clipboard")
    readonly property bool isWallpaper: AppState.isWidgetOpen("wallpaper")
    readonly property bool isEmoji: AppState.isWidgetOpen("emoji")
    readonly property bool isPowerMenu: AppState.isWidgetOpen("powerMenu")
    readonly property bool isScreenshot: AppState.isWidgetOpen("screenshot")
    readonly property bool isTray: (AppState.activeWidget || "").startsWith("systemTray_")
    readonly property string activeWidgetKey: {
        if (isControlCenter) return "controlCenter";
        if (isNotificationsCenter) return "notificationsCenter";
        if (isQuickNote) return "quicknote";
        if (isMusic) return "music";
        if (isTray) return "tray";
        if (isLauncher) return "launcher";
        if (isClipboard) return "clipboard";
        if (isWallpaper) return "wallpaper";
        if (isEmoji) return "emoji";
        if (isPowerMenu) return "powerMenu";
        if (isScreenshot) return "screenshot";
        return "";
    }
    readonly property bool hasAnyOpen: activeWidgetKey !== ""
    readonly property bool needsFocus: isLauncher || isClipboard || isWallpaper || isEmoji || isPowerMenu || isScreenshot || isQuickNote || AppState.textInputActive
    readonly property int activeTrayIndex: {
        let targetId = AppState.activeWidget && AppState.activeWidget.startsWith("systemTray_") ? AppState.activeWidget : "";
        if (targetId && targetId.startsWith("systemTray_")) {
            let parts = targetId.split("_");
            if (parts.length > 1) {
                let idx = parseInt(parts[1]);
                if (!isNaN(idx))
                    return idx;

            }
        }
        return -1;
    }
    readonly property var activeTrayItem: {
        if (!isTray)
            return null;

        if (AppState.activeTrayItem)
            return AppState.activeTrayItem;

        return getTrayItem(activeTrayIndex);
    }
    readonly property string activeTrayTitle: {
        let item = activeTrayItem;
        if (!item)
            return "Menu";

        let t = item.title ? item.title.toString().trim() : "";
        if (t !== "")
            return t;

        let tt = item.tooltipTitle ? item.tooltipTitle.toString().trim() : (item.toolTipTitle ? item.toolTipTitle.toString().trim() : "");
        if (tt !== "")
            return tt;

        let id = item.id ? item.id.toString().trim() : "";
        if (id !== "" && !id.startsWith("org.kde.StatusNotifier")) {
            let clean = id.replace(/_status_icon_\d+$/i, "").replace(/[-_]/g, " ");
            return clean.charAt(0).toUpperCase() + clean.slice(1);
        }
        return "Menu";
    }

    function getTrayItem(index) {
        if (index < 0)
            return null;

        let items = QSSysTray.SystemTray.items;
        if (!items)
            return null;

        if (items.values && index < items.values.length)
            return items.values[index];

        return null;
    }

    function activateLoadedPanel(panelItem) {
        if (!panelItem)
            return;
        const inner = panelItem.contentItem || null;
        if (!inner)
            return;
        if (typeof inner.resetLauncher === "function")
            inner.resetLauncher();
        if (typeof inner.resetClipboard === "function")
            inner.resetClipboard();
        if (typeof inner.resetWallpaperSelector === "function")
            inner.resetWallpaperSelector();
        if (typeof inner.resetEmoji === "function")
            inner.resetEmoji();
        if (typeof inner.resetPowerMenu === "function")
            inner.resetPowerMenu();
        if (typeof inner.resetScreenCapture === "function")
            inner.resetScreenCapture();

        if (root.isPowerMenu || root.isScreenshot) {
            Qt.callLater(() => {
                if (inner.initialFocusItem)
                    inner.initialFocusItem.forceActiveFocus();
            });
        } else if (inner.initialFocusItem) {
            inner.initialFocusItem.forceActiveFocus();
        }
    }

    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: needsFocus ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    focusable: needsFocus
    surfaceFormat.opaque: false
    color: "transparent"
    visible: SettingsService.settingsLoaded && DisplayProfileService.gameModeActive && root.hasAnyOpen
    onActiveWidgetKeyChanged: {
        if (activeWidgetKey !== "" && gamingPanelLoader.status === Loader.Ready && gamingPanelLoader.item)
            root.activateLoadedPanel(gamingPanelLoader.item);
    }
    // Keys is attached to visual Items, while this root is a PanelWindow.
    // Use a window shortcut and listen only while the overlay owns focus.
    Shortcut {
        sequence: "Escape"
        enabled: root.needsFocus && root.hasAnyOpen
        onActivated: AppState.closeAllWidgets()
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    QtObject {
        id: widgetProxy

        property bool isOpen: root.hasAnyOpen
        property int cornerRadius: 0
        property real openProgress: 1
        property real bounceProgress: 1

        function close() {
            AppState.closeAllWidgets();
        }

        onIsOpenChanged: {
            if (!isOpen && root.hasAnyOpen)
                AppState.closeAllWidgets();

        }
    }

    MouseArea {
        anchors.fill: parent
        anchors.topMargin: 34
        enabled: root.hasAnyOpen
        onClicked: {
            AppState.closeAllWidgets();
        }
    }

    Loader {
        id: gamingPanelLoader

        anchors.fill: parent
        active: root.activeWidgetKey !== ""
        sourceComponent: {
            switch (root.activeWidgetKey) {
            case "controlCenter":
                return ccComp;
            case "notificationsCenter":
                return ncComp;
            case "quicknote":
                return quickNoteComp;
            case "music":
                return musicComp;
            case "tray":
                return trayComp;
            case "launcher":
                return launcherComp;
            case "clipboard":
                return clipboardComp;
            case "wallpaper":
                return wallpaperComp;
            case "emoji":
                return emojiComp;
            case "powerMenu":
                return powerMenuComp;
            case "screenshot":
                return screenshotComp;
            default:
                return null;
            }
        }
        onLoaded: root.activateLoadedPanel(item)
    }

    Component {
        id: ccComp

        Item {
            property alias contentItem: ccContent
            anchors.fill: parent

            Rectangle {
                x: ccContainer.x + Tokens.cardShadowOffset
                y: ccContainer.y + Tokens.cardShadowOffset
                width: ccContainer.width
                height: ccContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: ccContainer

                anchors.top: parent.top
                anchors.topMargin: root.widgetOffset
                anchors.right: parent.right
                anchors.rightMargin: root.edgeSpacing
                width: Math.min(ccContent.implicitWidth + 24, root.width - 24)
                height: Math.min(ccContent.implicitHeight + 24, root.height - 48)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                ControlCenterContent {
                    id: ccContent

                    anchors.fill: parent
                    anchors.margins: 12
                    notificationService: root.notificationService
                    widget: widgetProxy
                }
            }
        }
    }

    Component {
        id: ncComp

        Item {
            property alias contentItem: ncContent
            anchors.fill: parent

            Rectangle {
                x: ncContainer.x + Tokens.cardShadowOffset
                y: ncContainer.y + Tokens.cardShadowOffset
                width: ncContainer.width
                height: ncContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: ncContainer

                anchors.top: parent.top
                anchors.topMargin: root.widgetOffset
                anchors.right: parent.right
                anchors.rightMargin: root.edgeSpacing
                width: Math.min(ncContent.implicitWidth + 24, root.width - 24)
                height: Math.min(ncContent.implicitHeight + 24, root.height - 48)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                NotificationCenter {
                    id: ncContent

                    anchors.fill: parent
                    anchors.margins: 12
                    notificationService: root.notificationService
                    controlCenterOpen: true
                }
            }
        }
    }

    Component {
        id: quickNoteComp

        Item {
            property alias contentItem: quickNoteContent
            anchors.fill: parent

            Rectangle {
                x: quickNoteContainer.x + Tokens.cardShadowOffset
                y: quickNoteContainer.y + Tokens.cardShadowOffset
                width: quickNoteContainer.width
                height: quickNoteContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: quickNoteContainer

                anchors.top: parent.top
                anchors.topMargin: root.widgetOffset
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(quickNoteContent.implicitWidth + 24, root.width - 24)
                height: Math.min(quickNoteContent.implicitHeight + 24, root.height - 48)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                QuickNoteWidget {
                    id: quickNoteContent

                    anchors.fill: parent
                    anchors.margins: 12
                }
            }
        }
    }

    Component {
        id: musicComp

        Item {
            property alias contentItem: musicContent
            anchors.fill: parent

            Rectangle {
                x: musicContainer.x + Tokens.cardShadowOffset
                y: musicContainer.y + Tokens.cardShadowOffset
                width: musicContainer.width
                height: musicContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: musicContainer

                anchors.top: parent.top
                anchors.topMargin: root.widgetOffset
                anchors.right: parent.right
                anchors.rightMargin: root.edgeSpacing
                width: Math.min(musicContent.implicitWidth + 24, root.width - 24)
                height: Math.min(musicContent.implicitHeight + 24, root.height - 48)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                MiniMusicWidget {
                    id: musicContent

                    anchors.fill: parent
                    anchors.margins: 12
                    widget: widgetProxy
                }
            }
        }
    }

    Component {
        id: trayComp

        Item {
            property alias contentItem: trayContent
            anchors.fill: parent

            Rectangle {
                x: trayContainer.x + Tokens.cardShadowOffset
                y: trayContainer.y + Tokens.cardShadowOffset
                width: trayContainer.width
                height: trayContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: trayContainer

                anchors.top: parent.top
                anchors.topMargin: root.widgetOffset
                anchors.right: parent.right
                anchors.rightMargin: root.edgeSpacing
                width: Math.min(300, root.width - 24)
                height: Math.min(340, root.height - 48)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                TrayMenu {
                    id: trayContent

                    anchors.fill: parent
                    anchors.margins: 8
                    menuHandle: (root.isTray && root.activeTrayItem) ? root.activeTrayItem.menu : null
                    title: root.activeTrayTitle
                    onBackRequested: {
                        if (AppState.activeWidget !== "")
                            AppState.closeWidget(AppState.activeWidget);

                    }
                    onCloseRequested: {
                        if (AppState.activeWidget !== "")
                            AppState.closeWidget(AppState.activeWidget);

                    }
                }
            }
        }
    }

    Component {
        id: launcherComp

        Item {
            property alias contentItem: launcherContent
            anchors.fill: parent

            Rectangle {
                x: launcherContainer.x + Tokens.cardShadowOffset
                y: launcherContainer.y + Tokens.cardShadowOffset
                width: launcherContainer.width
                height: launcherContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: launcherContainer

                anchors.centerIn: parent
                width: Math.min(launcherContent.implicitWidth + 32, root.width - 40)
                height: Math.min(launcherContent.implicitHeight + 32, root.height - 40)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                LauncherContent {
                    id: launcherContent

                    anchors.fill: parent
                    anchors.margins: Constants.sizeLg
                    widget: widgetProxy
                }
            }
        }
    }

    Component {
        id: clipboardComp

        Item {
            property alias contentItem: clipboardContent
            anchors.fill: parent

            Rectangle {
                x: clipboardContainer.x + Tokens.cardShadowOffset
                y: clipboardContainer.y + Tokens.cardShadowOffset
                width: clipboardContainer.width
                height: clipboardContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: clipboardContainer

                anchors.centerIn: parent
                width: Math.min(clipboardContent.implicitWidth + 32, root.width - 40)
                height: Math.min(clipboardContent.implicitHeight + 32, root.height - 40)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                ClipboardContent {
                    id: clipboardContent

                    anchors.fill: parent
                    anchors.margins: Constants.sizeLg
                    widget: widgetProxy
                }
            }
        }
    }

    Component {
        id: wallpaperComp

        Item {
            property alias contentItem: wallpaperContent
            anchors.fill: parent

            Rectangle {
                x: wallpaperContainer.x + Tokens.cardShadowOffset
                y: wallpaperContainer.y + Tokens.cardShadowOffset
                width: wallpaperContainer.width
                height: wallpaperContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: wallpaperContainer

                anchors.centerIn: parent
                width: Math.min(wallpaperContent.implicitWidth + 32, root.width - 40)
                height: Math.min(wallpaperContent.implicitHeight + 32, root.height - 40)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                WallpaperSelectorContent {
                    id: wallpaperContent

                    anchors.fill: parent
                    anchors.margins: Constants.sizeLg
                    widget: widgetProxy
                }
            }
        }
    }

    Component {
        id: emojiComp

        Item {
            property alias contentItem: emojiContent
            anchors.fill: parent

            Rectangle {
                x: emojiContainer.x + Tokens.cardShadowOffset
                y: emojiContainer.y + Tokens.cardShadowOffset
                width: emojiContainer.width
                height: emojiContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: emojiContainer

                anchors.centerIn: parent
                width: Math.min(emojiContent.implicitWidth + 32, root.width - 40)
                height: Math.min(emojiContent.implicitHeight + 32, root.height - 40)
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                EmojiContent {
                    id: emojiContent

                    anchors.fill: parent
                    anchors.margins: Constants.sizeLg
                    widget: widgetProxy
                }
            }
        }
    }

    Component {
        id: powerMenuComp

        Item {
            property alias contentItem: powerMenuContent
            anchors.fill: parent

            Rectangle {
                x: powerMenuContainer.x + Tokens.cardShadowOffset
                y: powerMenuContainer.y + Tokens.cardShadowOffset
                width: powerMenuContainer.width
                height: powerMenuContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: powerMenuContainer

                anchors.centerIn: parent
                width: powerMenuContent.implicitWidth
                height: powerMenuContent.implicitHeight
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                PowerMenuContent {
                    id: powerMenuContent

                    anchors.centerIn: parent
                    widget: widgetProxy
                }
            }
        }
    }

    Component {
        id: screenshotComp

        Item {
            property alias contentItem: screenshotContent
            anchors.fill: parent

            Rectangle {
                x: screenshotContainer.x + Tokens.cardShadowOffset
                y: screenshotContainer.y + Tokens.cardShadowOffset
                width: screenshotContainer.width
                height: screenshotContainer.height
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: screenshotContainer

                anchors.centerIn: parent
                width: screenshotContent.implicitWidth
                height: screenshotContent.implicitHeight
                color: Tokens.surface0
                radius: 0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }

                ScreenCaptureContent {
                    id: screenshotContent

                    anchors.centerIn: parent
                    widget: widgetProxy
                }
            }
        }
    }

    mask: Region {
        Region {
            x: 0
            y: 34
            width: root.hasAnyOpen ? root.width : 0
            height: root.hasAnyOpen ? Math.max(0, root.height - 34) : 0
        }

    }

}
