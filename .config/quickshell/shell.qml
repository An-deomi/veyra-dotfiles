import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import qs.Core
import qs.Core.Services
import qs.Core.Windows
import qs.Modules.Bar
import qs.Modules.Bar.Styles.Convex
import qs.Modules.Bar.Styles.Gaming
import qs.Modules.DesktopWidgets
import qs.Modules.Polkit
import qs.Modules.Pixel
import qs.Modules.Welcome

ShellRoot {
    id: root

    // Never hot-reload QML while the session lock is held; tearing down an active
    // WlSessionLock drops ext_session_lock_v1 and triggers Hyprland's crashed-lockscreen UI.
    // Keep file watching off unless VEYRA_DEV=1 to avoid persistent QML inotify watchers.
    settings.watchFiles: !AppState.screenLocked && Quickshell.env("VEYRA_DEV") === "1"

    readonly property bool isGaming: DisplayProfileService.gameModeActive
    readonly property bool ecoVisualsMax: SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool isConvex: SettingsService.barStyle === "convex"
    readonly property bool onGamingWorkspace: Hyprland.focusedWorkspace !== null && Hyprland.focusedWorkspace.name === "gaming"
    readonly property PanelWindow barSurfaceWindow: barSurface
    // Eagerly initialize Quickshell's StatusNotifierWatcher at startup so tray apps
    // (including autostarted apps and Spotify) see an active tray host before any
    // lazy-loaded Island panel opens.
    readonly property var _eagerSystemTray: SystemTray.items
    property bool welcomeManuallyOpened: false
    readonly property bool welcomeActive: SettingsService.settingsLoaded
        && !AppState.screenLocked
        && ((!SettingsService.firstRunCompleted && !XdgPaths.safeTestMode) || root.welcomeManuallyOpened)

    IpcHandler {
        function open() {
            root.welcomeManuallyOpened = true;
        }

        function close() {
            root.welcomeManuallyOpened = false;
        }

        function toggle() {
            root.welcomeManuallyOpened = !root.welcomeManuallyOpened;
        }

        target: "welcome"
    }

    IpcHandler {
        function toggle(widgetId: string) {
            AppState.toggleWidget(widgetId);
        }

        function open(widgetId: string) {
            AppState.openWidget(widgetId);
        }

        function close(widgetId: string) {
            AppState.closeWidget(widgetId);
        }

        target: "widgets"
    }

    IpcHandler {
        function toggle() {
            AppState.toggleWidget("sysmon");
        }

        target: "sysmon"
    }

    IpcHandler {
        function toggle() {
            DisplayProfileService.nightLightActive = !DisplayProfileService.nightLightActive;
            IslandEventService.showEvent(
                "nightlight",
                "Night Light",
                DisplayProfileService.nightLightActive ? (DisplayProfileService.nightLightTemperature + "K") : "Off",
                "moon",
                -1,
                1450
            );
        }

        target: "nightLight"
    }

    IpcHandler {
        function cycle() {
            SettingsService.cycleScreenShader();
        }

        target: "screenShader"
    }

    IpcHandler {
        function sync() {
            RecorderService.syncStatus();
        }

        target: "recorder"
    }

    IpcHandler {
        function brightness(percent: int) {
            IslandEventService.notifyBrightness(percent);
        }

        target: "osd"
    }

    IpcHandler {
        function toggleEdit() {
            DesktopWidgetRegistry.editMode = !DesktopWidgetRegistry.editMode;
        }

        target: "desktopWidgets"
    }

    NotificationService {
        id: globalNotificationService
    }

    PanelWindow {
        id: barSurface

        surfaceFormat.opaque: false
        readonly property int barHeight: BarStyleConfig.barHeight(SettingsService.barStyle)
        readonly property int barMarginTop: BarStyleConfig.barMarginTop(SettingsService.barStyle)
        readonly property int barMarginSide: BarStyleConfig.barMarginSide(SettingsService.barStyle)

        WlrLayershell.layer: WlrLayer.Top
        color: "transparent"
        focusable: false
        implicitHeight: !SettingsService.settingsLoaded ? 0 : (barMarginTop + barHeight)
        visible: SettingsService.settingsLoaded && !root.isGaming && !root.onGamingWorkspace

        anchors {
            top: true
            left: true
            right: true
        }

        mask: Region {
        }

    }

    LazyLoader {
        id: gamingBarSurfaceLoader

        active: SettingsService.settingsLoaded && root.isGaming

        component: Component {
            PanelWindow {
                id: gamingBarSurface

                surfaceFormat.opaque: false
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.exclusiveZone: Constants.size3Xl + 2
                color: Theme.bg
                focusable: false
                implicitHeight: Constants.size3Xl + 2
                visible: true

                anchors {
                    top: true
                    left: true
                    right: true
                }

                GamingBar {
                    anchors.fill: parent
                    notificationService: globalNotificationService
                }
            }
        }
    }

    LazyLoader {
        id: barOverlayLoader

        active: SettingsService.settingsLoaded && !root.isConvex && !root.isGaming && !root.onGamingWorkspace

        component: Component {
            BarOverlayWindow {
                notificationService: globalNotificationService
                barSurface: root.barSurfaceWindow
            }
        }
    }

    LazyLoader {
        id: convexDesktopLoader

        active: SettingsService.settingsLoaded && root.isConvex && !root.isGaming && !root.onGamingWorkspace

        component: Component {
            ConvexDesktop {
                notificationService: globalNotificationService
            }
        }
    }

    LazyLoader {
        id: gamingOverlayLoader

        active: SettingsService.settingsLoaded && (root.isGaming || root.onGamingWorkspace)

        component: Component {
            GamingOverlay {
                notificationService: globalNotificationService
            }
        }
    }

    PolkitDialog {
    }

    LazyLoader {
        id: welcomeLoader

        active: root.welcomeActive

        component: Component {
            WelcomeDialog {
                onDismissed: root.welcomeManuallyOpened = false
            }
        }
    }

    LazyLoader {
        id: desktopWidgetsLoader

        active: SettingsService.settingsLoaded
            && DesktopWidgetRegistry.loaded
            && DesktopWidgetRegistry.hasActiveWidgets
            && !root.isGaming

        component: Component {
            DesktopWidgetsLayer {
                gamingWorkspaceHidden: root.onGamingWorkspace
            }
        }
    }

    ShellModules {
        id: shellModules
        notificationService: globalNotificationService
    }

    LazyLoader {
        id: bossArenaLoader

        active: SettingsService.settingsLoaded && SettingsService.bossArenaBannerEnabled

        component: Component {
            BossArenaOverlay {
                arenaActive: root.onGamingWorkspace || root.isGaming
            }
        }
    }

    LazyLoader {
        id: companionOverlayLoader

        active: SettingsService.settingsLoaded
            && SettingsService.companionType !== "off"
            && SettingsService.companionMode === "floating"
            && !root.isGaming
            && !root.onGamingWorkspace

        component: Component {
            CompanionOverlay {
            }
        }
    }

}
