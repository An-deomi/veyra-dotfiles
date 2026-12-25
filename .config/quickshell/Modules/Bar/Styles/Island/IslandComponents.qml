import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Services
import qs.Modules.Bar.Widgets.Clock as ClockModule
import qs.Modules.Bar.Widgets.SystemTray as TrayModule
import qs.Modules.Bar.Components as BarComponents
import qs.Modules.Clipboard as ClipboardModule
import qs.Modules.ControlCenter as ControlCenterModule
import qs.Modules.Emoji as EmojiModule
import qs.Modules.QuickNote as QuickNoteModule
import qs.Modules.Launcher as LauncherModule
import qs.Modules.Music as MusicModule
import qs.Modules.NotificationCenter as NotificationCenterModule
import qs.Modules.PowerMenu as PowerMenuModule
import qs.Modules.ScreenCapture as ScreenCaptureModule
import qs.Modules.WallpaperSelector as WallpaperModule

Item {
    id: root

    required property var islandBar
    required property var notificationService
    property var measuredSizes: ({})

    function recordSize(panel, item) {
        if (!panel || !item || !(item.implicitWidth > 0 && item.implicitHeight > 0))
            return;
        const prev = root.measuredSizes[panel];
        if (prev && Math.abs(prev.w - item.implicitWidth) < 1 && Math.abs(prev.h - item.implicitHeight) < 1)
            return;
        const next = Object.assign({}, root.measuredSizes);
        next[panel] = { "w": Math.round(item.implicitWidth), "h": Math.round(item.implicitHeight) };
        root.measuredSizes = next;
    }

    function getFallbackSize(panel) {
        if (panel && panel.indexOf("systemTray_") === 0)
            return { "w": 300, "h": 340 };
        switch (panel) {
        case "controlCenter":
            return { "w": 592, "h": 396 };
        case "clock":
            return { "w": 620, "h": 340 };
        case "quicknote":
            return { "w": 384, "h": 300 };
        case "notificationsCenter":
            return { "w": 424, "h": 492 };
        case "music":
            return { "w": 380, "h": 156 };
        case "launcher":
            return { "w": 660, "h": 440 };
        case "clipboard":
            return { "w": 560, "h": 440 };
        case "wallpaper":
            return { "w": 940, "h": 310 };
        case "emoji":
            return { "w": 564, "h": 420 };
        case "screenshot":
            return { "w": 460, "h": 164 };
        case "powerMenu":
            return { "w": 448, "h": 164 };
        case "sysmon":
            return { "w": 356, "h": 340 };
        case "islandOverview":
            return { "w": 468, "h": 320 };
        default:
            return null;
        }
    }

    function getTargetPadding(panel) {
        if (panel === "" || panel === "screenshot" || panel === "powerMenu")
            return 0;

        return Constants.sizeLg;
    }

    function getTargetWidth(panel, item, idleContentW) {
        let pad = getTargetPadding(panel);
        if (item && item.implicitWidth > 0)
            return item.implicitWidth + (pad * 2);

        const cached = panel ? root.measuredSizes[panel] : null;
        if (cached && cached.w > 0)
            return cached.w + (pad * 2);

        const fallback = getFallbackSize(panel);
        if (fallback && fallback.w > 0)
            return fallback.w + (pad * 2);

        let w = Math.round(idleContentW) + 24;
        return (w % 2 === 0) ? w : (w + 1);
    }

    function getTargetHeight(panel, item) {
        let pad = getTargetPadding(panel);
        if (item && item.implicitHeight > 0)
            return item.implicitHeight + (pad * 2);

        const cached = panel ? root.measuredSizes[panel] : null;
        if (cached && cached.h > 0)
            return cached.h + (pad * 2);

        const fallback = getFallbackSize(panel);
        if (fallback && fallback.h > 0)
            return fallback.h + (pad * 2);

        return 36;
    }

    function getContentWidth(panel, item) {
        let pad = getTargetPadding(panel);
        return Math.max(0, getTargetWidth(panel, item, 0) - (pad * 2));
    }

    function getContentHeight(panel, item) {
        let pad = getTargetPadding(panel);
        return Math.max(0, getTargetHeight(panel, item) - (pad * 2));
    }

    function getTargetRadius(panel) {
        if (panel === "")
            return getTargetHeight("", null) / 2;

        if (panel === "screenshot" || panel === "powerMenu") {
            let optionRadius = Constants.sizeSm;
            return optionRadius + getTargetPadding(panel);
        }
        return Constants.size3Xl;
    }

    function getComponent(panelName) {
        if (panelName && panelName.indexOf("systemTray_") === 0)
            return trayMenuComp;

        if (panelName === "sysmon")
            return sysmonComp;

        switch (panelName) {
        case "islandOverview":
            return overviewComp;
        case "clock":
            return clockComp;
        case "quicknote":
            return quickNoteComp;
        case "controlCenter":
            return controlCenterComp;
        case "notificationsCenter":
            return notificationsCenterComp;
        case "music":
            return musicComp;
        case "launcher":
            return launcherComp;
        case "clipboard":
            return clipboardComp;
        case "wallpaper":
            return wallpaperComp;
        case "emoji":
            return emojiComp;
        case "screenshot":
            return screenshotComp;
        case "powerMenu":
            return powerMenuComp;
        default:
            return null;
        }
    }

    Component {
        id: trayMenuComp

        TrayModule.TrayMenu {
            readonly property var trayItem: AppState.activeTrayItem

            implicitWidth: 300
            implicitHeight: 340
            menuHandle: trayItem ? trayItem.menu : null
            title: (trayItem && trayItem.title && trayItem.title.toString().trim() !== "") ? trayItem.title.toString().trim() : "Menu"
            onMenuHandleChanged: resetToRoot()
            onBackRequested: AppState.closeWidget(AppState.activeWidget)
            onCloseRequested: AppState.closeWidget(AppState.activeWidget)
        }

    }

    Component {
        id: sysmonComp

        BarComponents.SysMonPanel {
        }

    }

    Component {
        id: overviewComp

        IslandOverview {
            widget: root.islandBar
        }

    }

    Component {
        id: clockComp

        ClockModule.ClockContent {
            widget: root.islandBar
        }

    }

    Component {
        id: quickNoteComp

        QuickNoteModule.QuickNoteWidget {
        }

    }

    Component {
        id: controlCenterComp

        IslandControlCenterContent {
            widget: root.islandBar
            notificationService: root.notificationService
        }

    }

    Component {
        id: notificationsCenterComp

        NotificationCenterModule.NotificationCenter {
            notificationService: root.notificationService
            controlCenterOpen: true
        }

    }

    Component {
        id: musicComp

        MusicModule.MiniMusicWidget {
            widget: root.islandBar
        }

    }

    Component {
        id: launcherComp

        LauncherModule.LauncherContent {
            widget: root.islandBar
        }

    }

    Component {
        id: clipboardComp

        ClipboardModule.ClipboardContent {
            widget: root.islandBar
        }

    }

    Component {
        id: wallpaperComp

        WallpaperModule.WallpaperSelectorContent {
            widget: root.islandBar
        }

    }

    Component {
        id: emojiComp

        EmojiModule.EmojiContent {
            widget: root.islandBar
        }

    }

    Component {
        id: screenshotComp

        ScreenCaptureModule.ScreenCaptureContent {
            widget: root.islandBar
        }

    }

    Component {
        id: powerMenuComp

        PowerMenuModule.PowerMenuContent {
            widget: root.islandBar
        }

    }

}
