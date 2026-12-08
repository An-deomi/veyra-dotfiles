import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Windows
import qs.Modules.Settings.AudioSettings
import qs.Modules.Settings.BarSettings
import qs.Modules.Settings.BluetoothSettings
import qs.Modules.Settings.Components
import qs.Modules.Settings.HotspotSettings
import qs.Modules.Settings.InputAndClipboardSettings
import qs.Modules.Settings.IntegrationsSettings
import qs.Modules.Settings.LockScreenSettings
import qs.Modules.Settings.MouseSettings
import qs.Modules.Settings.NotificationsSettings
import qs.Modules.Settings.ScreenCaptureSettings
import qs.Modules.Settings.DefaultAppsSettings
import qs.Modules.Settings.PersonalizationSettings
import qs.Modules.Settings.PowerSettings
import qs.Modules.Settings.StartupSettings
import qs.Modules.Settings.SystemInfo
import qs.Modules.Settings.WallpaperSettings
import qs.Modules.Settings.WifiSettings
import qs.Modules.Settings.WindowSettings
import qs.Modules.Settings.HyprlandTools
import qs.Modules.Settings.ThemeStudio
import qs.Modules.Settings.DesktopWidgetsSettings

AppWindow {
    id: root

    // Live NotificationService supplied by ShellModules.
    property var notificationService: null

    // Index 2 is the single Hyprland page. Index 3 remains an alias for older
    // internal tab references created by previous Veyra versions.
    property var pageComponents: [personalizationComp, barSettingsComp, windowComp, windowComp, integrationsComp, mouseComp, inputAndClipboardComp, systemInfoComp, wallpaperComp, lockScreenComp, notificationsComp, screenCaptureComp, defaultAppsComp, powerComp, startupComp, wifiComp, hyprToolsComp, themeStudioComp, hotspotComp, bluetoothComp, audioComp, desktopWidgetsComp]
    property int activeTab: 0
    property bool allGroupsCollapsed: false
    readonly property var navOrder: [0, 17, 8, 1, 21, 15, 18, 19, 2, 16, 5, 6, 9, 20, 11, 13, 14, 4, 12, 10, 7]
    onActiveTabChanged: allGroupsCollapsed = false
    readonly property var tabMetadata: ({
        "0": {
            "title": "Appearance",
            "subtitle": "System typography and application theme integrations",
            "category": "PERSONALIZATION",
            "icon": "color-palette"
        },
        "1": {
            "title": "Shell",
            "subtitle": "Configure Veyra's panels, widgets, and shell appearance",
            "category": "VEYRA SHELL",
            "icon": "bar"
        },
        "2": {
            "title": "Hyprland",
            "subtitle": "Manage layouts, windows, compositor effects, and motion",
            "category": "COMPOSITOR",
            "icon": "monitor"
        },
        "3": {
            "title": "Hyprland",
            "subtitle": "Manage layouts, windows, compositor effects, and motion",
            "category": "COMPOSITOR",
            "icon": "monitor"
        },
        "4": {
            "title": "Integrations & Apps",
            "subtitle": "Weather service, GitHub status, notifications, and launcher",
            "category": "APPS & SERVICES",
            "icon": "apps"
        },
        "5": {
            "title": "Mouse & Touchpad",
            "subtitle": "Cursor speed, acceleration, scrolling, and touchpad gestures",
            "category": "INPUT",
            "icon": "cursor"
        },
        "6": {
            "title": "Keyboard & Clipboard",
            "subtitle": "Keyboard layouts, repeat delay, and clipboard history",
            "category": "INPUT",
            "icon": "keyboard"
        },
        "7": {
            "title": "About System",
            "subtitle": "Hardware specifications, kernel, and software environment",
            "category": "ABOUT",
            "icon": "info"
        },
        "8": {
            "title": "Wallpaper",
            "subtitle": "Screen crop preview, scaling modes, transitions, and shuffle",
            "category": "PERSONALIZATION",
            "icon": "picture"
        },
        "9": {
            "title": "Lock Screen",
            "subtitle": "Configure lock screen appearance, idle timeouts, and power behavior",
            "category": "SYSTEM",
            "icon": "lock"
        },
        "10": {
            "title": "Notifications",
            "subtitle": "Popups, do not disturb, grouping, and notification history",
            "category": "APPS & SERVICES",
            "icon": "bell"
        },
        "11": {
            "title": "Screen Capture",
            "subtitle": "Recording audio sources and output resolution",
            "category": "SYSTEM",
            "icon": "record-icon"
        },
        "12": {
            "title": "Default Apps",
            "subtitle": "Choose the apps used by Veyra and the Linux desktop",
            "category": "APPS & SERVICES",
            "icon": "apps"
        },
        "13": {
            "title": "Power & Battery",
            "subtitle": "Performance profiles and battery health at a glance",
            "category": "SYSTEM",
            "icon": "battery-charging"
        },
        "14": {
            "title": "Startup Applications",
            "subtitle": "Choose which desktop applications start with your session",
            "category": "SYSTEM",
            "icon": "rocket"
        },
        "15": {
            "title": "Wi-Fi & Network",
            "subtitle": "Connect to wireless networks, share Wi-Fi QR codes, and manage saved profiles",
            "category": "CONNECTIVITY",
            "icon": "wifi"
        },
        "16": {
            "title": "Window Rules & Displays",
            "subtitle": "Configure per-app behavior and saved monitor layouts",
            "category": "COMPOSITOR",
            "icon": "monitor-cog"
        },
        "17": {
            "title": "Theme Studio",
            "subtitle": "Build, preview, and save Veyra color palettes",
            "category": "PERSONALIZATION",
            "icon": "palette"
        },
        "18": {
            "title": "Hotspot",
            "subtitle": "Share your connection, monitor devices, and configure routing",
            "category": "CONNECTIVITY",
            "icon": "network"
        },
        "19": {
            "title": "Bluetooth",
            "subtitle": "Pair, connect, and manage wireless Bluetooth devices",
            "category": "CONNECTIVITY",
            "icon": "bluetooth"
        },
        "20": {
            "title": "Sound & Audio",
            "subtitle": "Output speakers, microphones, and per-application volume",
            "category": "SYSTEM",
            "icon": "volume"
        },
        "21": {
            "title": "Desktop & Widgets",
            "subtitle": "Clock, calendar, sticky notes, and desktop audio visualizer",
            "category": "VEYRA SHELL",
            "icon": "widgets"
        }
    })
    readonly property var currentTabMeta: tabMetadata[activeTab] || tabMetadata[0]

    // Open as a compact utility window instead of filling the entire monitor.
    implicitWidth: 1180
    implicitHeight: 760
    minimumSize: Qt.size(920, 600)
    maximumSize: Qt.size(1440, 920)

    widgetId: "veyra_settings"
    windowTitle: "Veyra Settings"
    contentPadding: 0
    onIsOpenChanged: {
        if (isOpen) {
            if (AppState.pendingSettingsTab !== -1) {
                activeTab = AppState.pendingSettingsTab;
                AppState.pendingSettingsTab = -1;
            } else {
                activeTab = 0;
            }
        }
    }

    // Hands a search jump to whichever page is on screen once it settled.
    Timer {
        id: jumpTimer

        property string label: ""
        property string group: ""

        interval: 0

        onTriggered: {
            AppState.pendingSettingLabel = label;
            AppState.pendingSettingGroup = group;
            if (pageLoader.item && typeof pageLoader.item.applyPendingFocus === "function")
                pageLoader.item.applyPendingFocus();
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 0

        SettingsSidebar {
            id: sidebar

            Layout.fillHeight: true
            activeTab: root.activeTab
            onTabClicked: (id) => {
                root.activeTab = id;
            }
            onSettingClicked: (page, label, group) => {
                let samePage = root.activeTab === page;
                root.activeTab = page;
                // After a tab change the old page is still alive for the
                // crossfade and could eat the request, so wait for the
                // transition to finish before handing it over.
                jumpTimer.label = label;
                jumpTimer.group = group;
                jumpTimer.interval = samePage ? 0 : 420;
                jumpTimer.restart();
            }
        }

        ColumnLayout {
            id: contentContainer

            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            AppHeader {
                title: root.currentTabMeta.title
                category: root.currentTabMeta.category
                subtitle: root.currentTabMeta.subtitle
                icon: root.currentTabMeta.icon || ""
                showDivider: true

                Rectangle {
                    visible: Boolean(pageLoader.item && typeof pageLoader.item.setAllCollapsed === "function")
                    implicitWidth: foldRow.implicitWidth + Constants.sizeMd * 2
                    implicitHeight: 30
                    radius: Chrome.radiusSm
                    color: foldHover.hovered ? Chrome.accentTint : Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: foldHover.hovered ? Chrome.accentTintStrong : Chrome.borderColor

                    Behavior on color { ColorAnimation { duration: Constants.animFast } }

                    RowLayout {
                        id: foldRow
                        anchors.centerIn: parent
                        spacing: 5
                        SvgIcon {
                            icon: root.allGroupsCollapsed ? "chevron-down" : "chevron-up"
                            iconSize: 13
                            flat: true
                            iconColor: foldHover.hovered ? Theme.accent : Theme.muted
                        }
                        ThemedText {
                            text: root.allGroupsCollapsed ? "Expand all" : "Collapse all"
                            customSize: Constants.sizeXs + 1
                            font.weight: Font.DemiBold
                            color: foldHover.hovered ? Theme.accent : Theme.fg
                        }
                    }

                    HoverHandler { id: foldHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            root.allGroupsCollapsed = !root.allGroupsCollapsed;
                            if (pageLoader.item && typeof pageLoader.item.setAllCollapsed === "function")
                                pageLoader.item.setAllCollapsed(root.allGroupsCollapsed);
                        }
                    }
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
                        pageLoader.sourceComponent = root.pageComponents[index];
                    }

                    Loader {
                        id: pageLoader

                        anchors.fill: parent
                        sourceComponent: personalizationComp
                    }

                }

            }

        }

    }

    Shortcut {
        sequence: "Ctrl+Tab"
        enabled: root.isOpen && root.pageComponents && root.pageComponents.length > 1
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
        enabled: root.isOpen && root.pageComponents && root.pageComponents.length > 1
        onActivated: {
            let currentIdx = root.navOrder.indexOf(root.activeTab);
            if (currentIdx === -1)
                currentIdx = 0;

            let prevIdx = (currentIdx - 1 + root.navOrder.length) % root.navOrder.length;
            root.activeTab = root.navOrder[prevIdx];
        }
    }

    Component {
        id: personalizationComp

        PersonalizationSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: barSettingsComp

        BarSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: windowComp

        WindowSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: integrationsComp

        IntegrationsSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: mouseComp

        MouseSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: inputAndClipboardComp

        InputAndClipboardSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: systemInfoComp

        SystemInfo {
            anchors.fill: parent
        }

    }

    Component {
        id: wallpaperComp

        WallpaperSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: lockScreenComp

        LockScreenSettings {
            anchors.fill: parent
        }

    }

    Component {
        id: notificationsComp

        NotificationsSettings {
            anchors.fill: parent
            notificationService: root.notificationService
        }

    }


    // Screen Capture settings page (v35)
    Component {
        id: screenCaptureComp

        ScreenCaptureSettings {
            anchors.fill: parent
        }
    }

    Component {
        id: defaultAppsComp

        DefaultAppsSettings {
            anchors.fill: parent
        }
    }

    Component {
        id: powerComp

        PowerSettings {
            anchors.fill: parent
        }
    }

    Component {
        id: startupComp

        StartupSettings {
            anchors.fill: parent
        }
    }


    Component {
        id: hyprToolsComp

        HyprlandToolsSettings {
            anchors.fill: parent
        }
    }


    Component {
        id: themeStudioComp

        ThemeStudioSettings {
            anchors.fill: parent
        }
    }

    Component {
        id: wifiComp

        WifiSettings {
            anchors.fill: parent
            windowOpen: root.isOpen
        }
    }

    Component {
        id: hotspotComp

        HotspotSettings {
            anchors.fill: parent
            windowOpen: root.isOpen
        }
    }

    Component {
        id: bluetoothComp

        BluetoothSettings {
            anchors.fill: parent
            windowOpen: root.isOpen
        }
    }

    Component {
        id: audioComp

        AudioSettings {
            anchors.fill: parent
            windowOpen: root.isOpen
        }
    }

    Component {
        id: desktopWidgetsComp

        DesktopWidgetsSettings {
            anchors.fill: parent
        }
    }

}
