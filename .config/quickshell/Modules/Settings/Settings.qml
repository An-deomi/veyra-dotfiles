import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Windows
import qs.Modules.Settings.BarSettings
import qs.Modules.Settings.Components
import qs.Modules.Settings.ThemeStudio
import qs.Modules.Settings.WallpaperSettings

AppWindow {
    id: root

    // Live NotificationService supplied by ShellModules.
    property var notificationService: null

    // Index 2 is the single Hyprland page. Index 3 remains an alias for older
    // internal tab references created by previous Veyra versions.
    readonly property var pageUrls: [
        "PersonalizationSettings/PersonalizationSettings.qml",
        "BarSettings/BarSettings.qml",
        "WindowSettings/WindowSettings.qml",
        "WindowSettings/WindowSettings.qml",
        "IntegrationsSettings/IntegrationsSettings.qml",
        "MouseSettings/MouseSettings.qml",
        "InputAndClipboardSettings/InputAndClipboardSettings.qml",
        "SystemInfo/SystemInfo.qml",
        "WallpaperSettings/WallpaperSettings.qml",
        "LockScreenSettings/LockScreenSettings.qml",
        "NotificationsSettings/NotificationsSettings.qml",
        "ScreenCaptureSettings/ScreenCaptureSettings.qml",
        "DefaultAppsSettings/DefaultAppsSettings.qml",
        "PowerSettings/PowerSettings.qml",
        "StartupSettings/StartupSettings.qml",
        "WifiSettings/WifiSettings.qml",
        "HyprlandTools/HyprlandToolsSettings.qml",
        "ThemeStudio/ThemeStudioSettings.qml",
        "HotspotSettings/HotspotSettings.qml",
        "BluetoothSettings/BluetoothSettings.qml",
        "AudioSettings/AudioSettings.qml",
        "DesktopWidgetsSettings/DesktopWidgetsSettings.qml"
    ]

    function pageUrlForTab(tabIndex) {
        const rel = root.pageUrls[tabIndex] || root.pageUrls[0];
        return Qt.resolvedUrl(rel);
    }

    function loadTab(tabIndex) {
        const idx = (tabIndex >= 0 && tabIndex < root.pageUrls.length) ? tabIndex : 0;
        const curSource = pageLoader.source.toString();
        if (idx === 1) {
            if (pageLoader.sourceComponent === barSettingsComp && curSource === "")
                return;
            pageLoader.source = "";
            pageLoader.sourceComponent = barSettingsComp;
        } else if (idx === 8) {
            if (pageLoader.sourceComponent === wallpaperComp && curSource === "")
                return;
            pageLoader.source = "";
            pageLoader.sourceComponent = wallpaperComp;
        } else if (idx === 17) {
            if (pageLoader.sourceComponent === themeStudioComp && curSource === "")
                return;
            pageLoader.source = "";
            pageLoader.sourceComponent = themeStudioComp;
        } else {
            const targetUrl = root.pageUrlForTab(idx);
            if (pageLoader.sourceComponent === null && curSource === targetUrl.toString())
                return;
            pageLoader.sourceComponent = null;
            pageLoader.source = targetUrl;
        }
    }
    property int activeTab: 0
    property string activeCategoryId: "personalization"
    property var lastTabByCategory: ({})
    property bool allGroupsCollapsed: false
    readonly property var defaultExpandedTabs: [0, 1, 2, 17, 21]
    readonly property var navOrder: [0, 17, 8, 1, 21, 15, 18, 19, 2, 16, 5, 6, 9, 20, 11, 13, 14, 4, 12, 10, 7]

    readonly property var sections: [
        {
            id: "personalization",
            label: "Personalization",
            icon: "pixel-palette",
            items: [
                { id: 0, label: "Appearance", icon: "pixel-palette", blurb: "Fonts & theme sync", keywords: "font typography app templates" },
                { id: 17, label: "Theme Studio", icon: "pixel-sparkles", blurb: "Palettes & rice profiles", keywords: "theme colors palette accent wallpaper presets preview import export pixel shiero kuro cat companion boss arena launcher npc" },
                { id: 8, label: "Wallpaper", icon: "pixel-picture", blurb: "Crop, motion & shuffle", keywords: "background image transition shuffle" }
            ]
        },
        {
            id: "shell",
            label: "Veyra Shell",
            icon: "pixel-bar",
            items: [
                { id: 1, label: "Shell", icon: "pixel-bar", blurb: "Bar style, slots & clock", keywords: "quickshell panel bar widgets island tray opacity companion shiero kuro cat floating overlay" },
                { id: 21, label: "Desktop Widgets", icon: "pixel-layers", blurb: "Canvas widgets & plugins", keywords: "desktop widgets plugins vinyl player pixel weather pixel visualizer edit mode drag canvas overlay audio bars" }
            ]
        },
        {
            id: "connectivity",
            label: "Connectivity",
            icon: "pixel-wifi",
            items: [
                { id: 15, label: "Wi-Fi & Network", icon: "pixel-wifi", blurb: "Networks, VPN & QR", keywords: "wifi wireless network internet ethernet vpn saved password qr" },
                { id: 18, label: "Hotspot", icon: "pixel-hotspot", blurb: "Share connection & clients", keywords: "hotspot tethering access point share internet vpn qr devices" },
                { id: 19, label: "Bluetooth", icon: "pixel-bluetooth", blurb: "Pair & manage devices", keywords: "bluetooth wireless headphones audio keyboard mouse pair devices rfkill" }
            ]
        },
        {
            id: "compositor",
            label: "Compositor",
            icon: "pixel-monitor",
            items: [
                { id: 2, label: "Hyprland", icon: "pixel-monitor", blurb: "Tiling, borders & blur", keywords: "window layout dwindle master gaps blur opacity shadows animations effects borders" },
                { id: 16, label: "Window Rules & Displays", icon: "pixel-window", blurb: "Rules & monitor layouts", keywords: "window rules application class title float pin opacity blur shadow animation monitor display resolution refresh rate scale rotation profile" }
            ]
        },
        {
            id: "input",
            label: "Input",
            icon: "pixel-cursor",
            items: [
                { id: 5, label: "Mouse & Touchpad", icon: "pixel-cursor", blurb: "Speed, scroll & gestures", keywords: "pointer sensitivity scrolling gestures" },
                { id: 6, label: "Keyboard & Clipboard", icon: "pixel-keyboard", blurb: "Layouts, repeat & history", keywords: "layout repeat shortcuts clipboard" }
            ]
        },
        {
            id: "system",
            label: "System",
            icon: "pixel-sliders",
            items: [
                { id: 9, label: "Lock Screen", icon: "pixel-lock", blurb: "Appearance & idle rules", keywords: "idle timeout lock appearance" },
                { id: 20, label: "Sound & Audio", icon: "pixel-volume", blurb: "Devices & app volume", keywords: "audio sound volume speaker headphones microphone pipewire output input stream" },
                { id: 11, label: "Screen Capture", icon: "pixel-video", blurb: "Recording & audio inputs", keywords: "screenshot recording audio" },
                { id: 13, label: "Power & Battery", icon: "pixel-power-eco", blurb: "Profiles & battery health", keywords: "performance profile energy" },
                { id: 14, label: "Startup Applications", icon: "pixel-rocket", blurb: "Session launch entries", keywords: "autostart login launch" }
            ]
        },
        {
            id: "apps",
            label: "Apps & Services",
            icon: "pixel-apps",
            items: [
                { id: 4, label: "Integrations & Apps", icon: "pixel-apps", blurb: "Music player & quotes", keywords: "music player quotes services" },
                { id: 12, label: "Default Apps", icon: "pixel-window", blurb: "Browser, terminal & editor", keywords: "browser terminal editor file manager" },
                { id: 10, label: "Notifications", icon: "pixel-bell", blurb: "Popups, DND & history", keywords: "do not disturb popup history" }
            ]
        },
        {
            id: "about",
            label: "About",
            icon: "pixel-info",
            bottom: true,
            items: [
                { id: 7, label: "About System", icon: "pixel-info", blurb: "Hardware, kernel & stack", keywords: "hardware kernel system information" }
            ]
        }
    ]

    readonly property var tabMetadata: ({
        "0": {
            "title": "Appearance",
            "subtitle": "System typography and application theme integrations",
            "category": "PERSONALIZATION",
            "icon": "pixel-palette"
        },
        "1": {
            "title": "Shell",
            "subtitle": "Configure Veyra's panels, widgets, and shell appearance",
            "category": "VEYRA SHELL",
            "icon": "pixel-bar"
        },
        "2": {
            "title": "Hyprland",
            "subtitle": "Manage layouts, windows, compositor effects, and motion",
            "category": "COMPOSITOR",
            "icon": "pixel-monitor"
        },
        "3": {
            "title": "Hyprland",
            "subtitle": "Manage layouts, windows, compositor effects, and motion",
            "category": "COMPOSITOR",
            "icon": "pixel-monitor"
        },
        "4": {
            "title": "Integrations & Apps",
            "subtitle": "Music player and quote integrations",
            "category": "APPS & SERVICES",
            "icon": "pixel-apps"
        },
        "5": {
            "title": "Mouse & Touchpad",
            "subtitle": "Cursor speed, acceleration, scrolling, and touchpad gestures",
            "category": "INPUT",
            "icon": "pixel-cursor"
        },
        "6": {
            "title": "Keyboard & Clipboard",
            "subtitle": "Keyboard layouts, repeat delay, and clipboard history",
            "category": "INPUT",
            "icon": "pixel-keyboard"
        },
        "7": {
            "title": "About System",
            "subtitle": "Hardware specifications, kernel, and software environment",
            "category": "ABOUT",
            "icon": "pixel-info"
        },
        "8": {
            "title": "Wallpaper",
            "subtitle": "Screen crop preview, scaling modes, transitions, and shuffle",
            "category": "PERSONALIZATION",
            "icon": "pixel-picture"
        },
        "9": {
            "title": "Lock Screen",
            "subtitle": "Configure lock screen appearance, idle timeouts, and power behavior",
            "category": "SYSTEM",
            "icon": "pixel-lock"
        },
        "10": {
            "title": "Notifications",
            "subtitle": "Popups, do not disturb, grouping, and notification history",
            "category": "APPS & SERVICES",
            "icon": "pixel-bell"
        },
        "11": {
            "title": "Screen Capture",
            "subtitle": "Recording audio sources and output resolution",
            "category": "SYSTEM",
            "icon": "pixel-video"
        },
        "12": {
            "title": "Default Apps",
            "subtitle": "Choose the apps used by Veyra and the Linux desktop",
            "category": "APPS & SERVICES",
            "icon": "pixel-window"
        },
        "13": {
            "title": "Power & Battery",
            "subtitle": "Performance profiles and battery health at a glance",
            "category": "SYSTEM",
            "icon": "pixel-power-eco"
        },
        "14": {
            "title": "Startup Applications",
            "subtitle": "Choose which desktop applications start with your session",
            "category": "SYSTEM",
            "icon": "pixel-rocket"
        },
        "15": {
            "title": "Wi-Fi & Network",
            "subtitle": "Connect to wireless networks, share Wi-Fi QR codes, and manage saved profiles",
            "category": "CONNECTIVITY",
            "icon": "pixel-wifi"
        },
        "16": {
            "title": "Window Rules & Displays",
            "subtitle": "Configure per-app behavior and saved monitor layouts",
            "category": "COMPOSITOR",
            "icon": "pixel-window"
        },
        "17": {
            "title": "Theme Studio",
            "subtitle": "Build, preview, and save Veyra color palettes",
            "category": "PERSONALIZATION",
            "icon": "pixel-sparkles"
        },
        "18": {
            "title": "Hotspot",
            "subtitle": "Share your connection, monitor devices, and configure routing",
            "category": "CONNECTIVITY",
            "icon": "pixel-hotspot"
        },
        "19": {
            "title": "Bluetooth",
            "subtitle": "Pair, connect, and manage wireless Bluetooth devices",
            "category": "CONNECTIVITY",
            "icon": "pixel-bluetooth"
        },
        "20": {
            "title": "Sound & Audio",
            "subtitle": "Output speakers, microphones, and per-application volume",
            "category": "SYSTEM",
            "icon": "pixel-volume"
        },
        "21": {
            "title": "Desktop Widgets",
            "subtitle": "Place, scale, and manage drop-in desktop canvas widgets",
            "category": "VEYRA SHELL",
            "icon": "pixel-layers"
        }
    })
    readonly property var currentTabMeta: tabMetadata[activeTab] || tabMetadata[0]

    function categoryIdForTab(tabId) {
        const normalized = (tabId === 3) ? 2 : tabId;
        for (let i = 0; i < root.sections.length; i++) {
            const sec = root.sections[i];
            for (let j = 0; j < sec.items.length; j++) {
                if (sec.items[j].id === normalized)
                    return sec.id;
            }
        }
        return "personalization";
    }

    function selectCategory(catId) {
        if (sidebar.filterText !== "")
            sidebar.clearSearch();
        for (let i = 0; i < root.sections.length; i++) {
            const sec = root.sections[i];
            if (sec.id !== catId)
                continue;
            const remembered = root.lastTabByCategory[catId];
            if (remembered !== undefined && sec.items.some((entry) => entry.id === remembered)) {
                root.activeTab = remembered;
                return;
            }
            if (sec.items.length > 0)
                root.activeTab = sec.items[0].id;
            return;
        }
    }

    function stepWithinCategory(delta) {
        const normalized = (root.activeTab === 3) ? 2 : root.activeTab;
        for (let i = 0; i < root.sections.length; i++) {
            const sec = root.sections[i];
            if (sec.id !== root.activeCategoryId || !sec.items || sec.items.length <= 1)
                continue;
            for (let j = 0; j < sec.items.length; j++) {
                if (sec.items[j].id === normalized) {
                    const nextIdx = (j + delta + sec.items.length) % sec.items.length;
                    root.activeTab = sec.items[nextIdx].id;
                    return;
                }
            }
        }
    }

    onActiveTabChanged: {
        const normalized = (activeTab === 3) ? 2 : activeTab;
        const catId = categoryIdForTab(normalized);
        activeCategoryId = catId;
        const nextMap = Object.assign({}, lastTabByCategory);
        nextMap[catId] = normalized;
        lastTabByCategory = nextMap;
        allGroupsCollapsed = defaultExpandedTabs.indexOf(normalized) === -1;
    }

    // Open as a compact utility window instead of filling the entire monitor.
    implicitWidth: 1060
    implicitHeight: 720
    minimumSize: Qt.size(820, 540)
    maximumSize: Qt.size(1440, 920)

    widgetId: "veyra_settings"
    windowTitle: "Veyra Settings"
    contentPadding: 0
    onIsOpenChanged: {
        if (isOpen) {
            sidebar.clearSearch();
            const targetTab = (AppState.pendingSettingsTab !== -1) ? AppState.pendingSettingsTab : 0;
            AppState.pendingSettingsTab = -1;
            activeTab = targetTab;
            root.loadTab(targetTab);
        }
    }

    // Hands a search jump to whichever page is on screen once it settled.
    Timer {
        id: jumpTimer

        property string label: ""
        property string group: ""
        property string subTab: ""

        interval: 0

        onTriggered: {
            AppState.pendingSettingLabel = label;
            AppState.pendingSettingGroup = group;
            AppState.pendingSettingSubTab = subTab;
            if (pageLoader.status === Loader.Ready && pageLoader.item && typeof pageLoader.item.applyPendingFocus === "function") {
                pageLoader.pendingFocusApply = false;
                pageLoader.item.applyPendingFocus();
            } else {
                pageLoader.pendingFocusApply = true;
            }
        }
    }

    Connections {
        target: AppState

        function onPendingBarWidgetIdChanged() {
            if (AppState.pendingBarWidgetId !== "" && root.isOpen)
                root.activeTab = 1;
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 0

        SettingsRail {
            id: rail

            Layout.fillHeight: true
            sections: root.sections
            activeCategoryId: root.activeCategoryId
            onCategorySelected: (catId) => root.selectCategory(catId)
            onBrandClicked: {
                sidebar.clearSearch();
                root.activeTab = 0;
            }
            onSearchClicked: sidebar.focusSearch()
            onPaletteClicked: {
                sidebar.clearSearch();
                root.activeTab = 17;
            }
        }

        SettingsSidebar {
            id: sidebar

            Layout.fillHeight: true
            sections: root.sections
            activeCategoryId: root.activeCategoryId
            activeTab: root.activeTab
            onTabClicked: (id) => {
                root.activeTab = id;
            }
            onSettingClicked: (page, label, group, subTab) => {
                const advancedGroups = [
                    "Advanced Dwindle Options",
                    "Advanced Master Options",
                    "Per-App Opacity",
                    "Pointer & Focus Behavior",
                    "Display Sync & Gaming Performance",
                    "Bar Media Visualizer",
                    "Island Appearance",
                    "Convex Bar Surface",
                    "System Tray"
                ];
                if (advancedGroups.indexOf(group) !== -1 && !SettingsService.settingsAdvancedMode)
                    SettingsService.settingsAdvancedMode = true;
                let samePage = root.activeTab === page;
                root.activeTab = page;
                // After a tab change the old page is still alive for the
                // crossfade and could eat the request, so wait for the
                // transition to finish before handing it over.
                jumpTimer.label = label;
                jumpTimer.group = group;
                jumpTimer.subTab = subTab || "";
                jumpTimer.interval = samePage ? 0 : 420;
                jumpTimer.restart();
            }
        }

        ColumnLayout {
            id: contentContainer

            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            SettingsHeader {
                title: root.currentTabMeta.title
                category: root.currentTabMeta.category
                subtitle: root.currentTabMeta.subtitle
                icon: root.currentTabMeta.icon || ""
                showFoldButton: Boolean(pageLoader.item && typeof pageLoader.item.setAllCollapsed === "function")
                allGroupsCollapsed: root.allGroupsCollapsed
                onFoldToggled: {
                    root.allGroupsCollapsed = !root.allGroupsCollapsed;
                    if (pageLoader.item && typeof pageLoader.item.setAllCollapsed === "function")
                        pageLoader.item.setAllCollapsed(root.allGroupsCollapsed);
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                PageTransitionView {
                    anchors.fill: parent
                    activeIndex: root.activeTab
                    order: root.navOrder
                    onContentNeedsUpdate: (index) => {
                        root.loadTab(index);
                    }

                    Loader {
                        id: pageLoader

                        property bool pendingFocusApply: false

                        anchors.fill: parent
                        active: root.isOpen
                        asynchronous: true
                        source: root.pageUrlForTab(0)
                        onStatusChanged: {
                            if (status === Loader.Ready && pendingFocusApply) {
                                pendingFocusApply = false;
                                if (item && typeof item.applyPendingFocus === "function") {
                                    Qt.callLater(() => {
                                        if (pageLoader.item && typeof pageLoader.item.applyPendingFocus === "function")
                                            pageLoader.item.applyPendingFocus();
                                    });
                                }
                            }
                        }
                    }

                    Binding {
                        target: (pageLoader.status === Loader.Ready && pageLoader.item && "windowOpen" in pageLoader.item)
                            ? pageLoader.item
                            : null
                        property: "windowOpen"
                        value: root.isOpen
                    }

                    Binding {
                        target: (pageLoader.status === Loader.Ready && pageLoader.item && "notificationService" in pageLoader.item)
                            ? pageLoader.item
                            : null
                        property: "notificationService"
                        value: root.notificationService
                    }

                }

            }

        }

    }

    Shortcut {
        sequence: "Ctrl+Tab"
        enabled: root.isOpen && root.pageUrls && root.pageUrls.length > 1
        onActivated: {
            let currentIdx = root.navOrder.indexOf(root.activeTab);
            if (currentIdx === -1)
                currentIdx = 0;

            let nextIdx = (currentIdx + 1) % root.navOrder.length;
            root.activeTab = root.navOrder[nextIdx];
        }
    }

    Shortcut {
        sequence: "Ctrl+Shift+Tab"
        enabled: root.isOpen && root.pageUrls && root.pageUrls.length > 1
        onActivated: {
            let currentIdx = root.navOrder.indexOf(root.activeTab);
            if (currentIdx === -1)
                currentIdx = 0;

            let prevIdx = (currentIdx - 1 + root.navOrder.length) % root.navOrder.length;
            root.activeTab = root.navOrder[prevIdx];
        }
    }

    Shortcut {
        sequence: "Ctrl+K"
        enabled: root.isOpen
        onActivated: sidebar.focusSearch()
    }

    Shortcut {
        sequence: "Ctrl+F"
        enabled: root.isOpen
        onActivated: sidebar.focusSearch()
    }

    Shortcut {
        sequence: "Alt+Up"
        enabled: root.isOpen
        onActivated: root.stepWithinCategory(-1)
    }

    Shortcut {
        sequence: "Alt+Down"
        enabled: root.isOpen
        onActivated: root.stepWithinCategory(1)
    }

    Component {
        id: barSettingsComp
        BarSettings {}
    }

    Component {
        id: wallpaperComp
        WallpaperSettings {}
    }

    Component {
        id: themeStudioComp
        ThemeStudioSettings {}
    }

}
