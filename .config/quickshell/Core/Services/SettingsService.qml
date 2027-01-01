pragma Singleton
import QtQuick
import Quickshell
import qs.Core
import qs.Core.Services
import qs.Core.Services.Settings

// Backward-compatible facade over domain-scoped settings stores under
// Core/Services/Settings/. New v2 modules can bind directly to
// SettingsService.bar, .theme, .hypr, or .system while existing callers
// continue using flat SettingsService.* bindings unchanged.
Item {
    id: settingsService

    readonly property alias storage: storage
    readonly property alias bar: barConfig
    readonly property alias theme: themeConfig
    readonly property alias hypr: hyprConfig
    readonly property alias system: systemConfig

    // Storage / persistence state
    property alias settingsLoaded: storage.settingsLoaded
    readonly property alias supportedPrefsVersion: storage.supportedPrefsVersion
    property alias settingsWriteBlocked: storage.settingsWriteBlocked
    property alias settingsLoadIssue: storage.settingsLoadIssue
    property alias settingsBlockWarned: storage.settingsBlockWarned
    property alias settingsLoadDataReceived: storage.settingsLoadDataReceived
    property alias settingsRestartAfterWrite: storage.settingsRestartAfterWrite
    property alias settingsRestartWriteStarted: storage.settingsRestartWriteStarted
    readonly property alias isSettingsLoading: storage.isSettingsLoading

    // Bar & Desktop Visualizer domain
    property alias shellBackgroundOpacity: barConfig.shellBackgroundOpacity
    property alias clock24h: barConfig.clock24h
    property alias clockSeconds: barConfig.clockSeconds
    property alias trayIconSize: barConfig.trayIconSize
    readonly property alias trayScale: barConfig.trayScale
    property alias clockShowDate: barConfig.clockShowDate
    property alias clockWeatherEnabled: barConfig.clockWeatherEnabled
    property alias clockWeatherLocation: barConfig.clockWeatherLocation
    property alias barMediaVisualizerEnabled: barConfig.barMediaVisualizerEnabled
    property alias desktopCavaEnabled: barConfig.desktopCavaEnabled
    property alias desktopCavaHeight: barConfig.desktopCavaHeight
    property alias desktopCavaWidth: barConfig.desktopCavaWidth
    property alias desktopCavaBarCount: barConfig.desktopCavaBarCount
    property alias desktopCavaSpacing: barConfig.desktopCavaSpacing
    property alias desktopCavaColorMode: barConfig.desktopCavaColorMode
    property alias desktopCavaStyle: barConfig.desktopCavaStyle
    property alias desktopCavaMirror: barConfig.desktopCavaMirror
    property alias desktopCavaGlow: barConfig.desktopCavaGlow
    property alias desktopCavaPeakCaps: barConfig.desktopCavaPeakCaps
    property alias desktopCavaAnyAudio: barConfig.desktopCavaAnyAudio
    property alias desktopCavaOpacity: barConfig.desktopCavaOpacity
    property alias desktopCavaBottomMargin: barConfig.desktopCavaBottomMargin
    property alias barStyle: barConfig.barStyle
    readonly property alias barIslandMode: barConfig.barIslandMode
    readonly property alias barConvexMode: barConfig.barConvexMode
    property alias barIslandExpanded: barConfig.barIslandExpanded
    property alias islandRightMode: barConfig.islandRightMode
    property alias islandAttachment: barConfig.islandAttachment
    property alias islandWidthScale: barConfig.islandWidthScale
    property alias islandHeight: barConfig.islandHeight
    property alias islandLeftWidthScale: barConfig.islandLeftWidthScale
    property alias islandLeftHeight: barConfig.islandLeftHeight
    property alias islandCenterWidthScale: barConfig.islandCenterWidthScale
    property alias islandCenterHeight: barConfig.islandCenterHeight
    property alias islandRightWidthScale: barConfig.islandRightWidthScale
    property alias islandRightHeight: barConfig.islandRightHeight
    property alias islandGap: barConfig.islandGap
    property alias islandCornerRadius: barConfig.islandCornerRadius
    property alias islandBackdropBlur: barConfig.islandBackdropBlur
    property alias islandBackgroundOpacity: barConfig.islandBackgroundOpacity
    property alias islandBorderEnabled: barConfig.islandBorderEnabled
    property alias islandBorderWidth: barConfig.islandBorderWidth
    property alias islandBorderColorMode: barConfig.islandBorderColorMode
    property alias islandShadowEnabled: barConfig.islandShadowEnabled
    property alias islandShadowStrength: barConfig.islandShadowStrength
    property alias convexBarHeight: barConfig.convexBarHeight
    property alias convexTopInset: barConfig.convexTopInset
    property alias convexCornerRadius: barConfig.convexCornerRadius
    property alias convexNotchFlare: barConfig.convexNotchFlare
    property alias convexBackdropBlur: barConfig.convexBackdropBlur
    property alias convexBackgroundOpacity: barConfig.convexBackgroundOpacity
    property alias convexBorderEnabled: barConfig.convexBorderEnabled
    property alias convexBorderWidth: barConfig.convexBorderWidth
    property alias convexBorderColorMode: barConfig.convexBorderColorMode
    property alias convexShadowEnabled: barConfig.convexShadowEnabled
    property alias convexFrameEnabled: barConfig.convexFrameEnabled
    property alias convexFrameSize: barConfig.convexFrameSize
    property alias islandLeftWidget: barConfig.islandLeftWidget
    property alias islandCenterWidget: barConfig.islandCenterWidget
    property alias barSlotL1: barConfig.barSlotL1
    property alias barSlotL2: barConfig.barSlotL2
    property alias barSlotL3: barConfig.barSlotL3
    property alias barSlotC1: barConfig.barSlotC1
    property alias barSlotC2: barConfig.barSlotC2
    property alias barSlotR1: barConfig.barSlotR1
    property alias barSlotR2: barConfig.barSlotR2
    property alias barSlotR3: barConfig.barSlotR3
    property alias barWidgetsLeft: barConfig.barWidgetsLeft
    property alias barWidgetsCenter: barConfig.barWidgetsCenter
    property alias barWidgetsRight: barConfig.barWidgetsRight
    property alias islandLeftWidgets: barConfig.islandLeftWidgets
    property alias islandRightWidgets: barConfig.islandRightWidgets
    property alias barWidgetConfigs: barConfig.barWidgetConfigs
    readonly property alias barWidgetHeight: barConfig.barWidgetHeight
    property alias pixelShieroEnabled: barConfig.pixelShieroEnabled
    property alias companionType: barConfig.companionType
    property alias companionMode: barConfig.companionMode
    property alias companionScale: barConfig.companionScale
    property alias companionPillBackdrop: barConfig.companionPillBackdrop
    property alias companionX: barConfig.companionX
    property alias companionY: barConfig.companionY
    property alias companionLocked: barConfig.companionLocked
    property alias barKbLayoutBadgeEnabled: barConfig.barKbLayoutBadgeEnabled
    property alias hiddenTrayApps: barConfig.hiddenTrayApps

    function isTrayItemHidden(trayItem) {
        return barConfig.isTrayItemHidden(trayItem);
    }

    // Theme & Appearance domain
    property alias fontFamily: themeConfig.fontFamily
    property alias fontScale: themeConfig.fontScale
    property alias wallpaperDirectory: themeConfig.wallpaperDirectory
    property alias animatedWallpaperPlayback: themeConfig.animatedWallpaperPlayback
    property alias pauseDesktopWhenCovered: themeConfig.pauseDesktopWhenCovered
    property alias cursorTheme: themeConfig.cursorTheme
    property alias cursorSize: themeConfig.cursorSize
    property alias matugenSchemeType: themeConfig.matugenSchemeType
    property alias matugenContrast: themeConfig.matugenContrast
    property alias darkSurfaceTint: themeConfig.darkSurfaceTint
    property alias appThemeZenBrowserEnabled: themeConfig.appThemeZenBrowserEnabled
    property alias appThemeHeroicEnabled: themeConfig.appThemeHeroicEnabled
    property alias appThemePapirusEnabled: themeConfig.appThemePapirusEnabled
    property alias appThemeTelegramEnabled: themeConfig.appThemeTelegramEnabled
    property alias appThemeVSCodiumEnabled: themeConfig.appThemeVSCodiumEnabled
    property alias appThemeSteamEnabled: themeConfig.appThemeSteamEnabled
    property alias dynamicThemeGtkEnabled: themeConfig.dynamicThemeGtkEnabled
    property alias dynamicThemeKColorSchemeEnabled: themeConfig.dynamicThemeKColorSchemeEnabled
    property alias dynamicThemeHyprlandEnabled: themeConfig.dynamicThemeHyprlandEnabled
    property alias dynamicThemeKittyEnabled: themeConfig.dynamicThemeKittyEnabled
    property alias dynamicThemeNeovimEnabled: themeConfig.dynamicThemeNeovimEnabled
    property alias dynamicThemeQtEnabled: themeConfig.dynamicThemeQtEnabled
    property alias dynamicThemeStarshipEnabled: themeConfig.dynamicThemeStarshipEnabled
    property alias dynamicThemeBtopEnabled: themeConfig.dynamicThemeBtopEnabled
    property alias dynamicThemeLazygitEnabled: themeConfig.dynamicThemeLazygitEnabled
    property alias dynamicThemeSvgAssetsEnabled: themeConfig.dynamicThemeSvgAssetsEnabled
    property alias pixelModeEnabled: themeConfig.pixelModeEnabled

    // Hyprland & Compositor domain
    property alias shadowGlowEnabled: hyprConfig.shadowGlowEnabled
    property alias shadowGlowMode: hyprConfig.shadowGlowMode
    property alias shadowGlowOpacity: hyprConfig.shadowGlowOpacity
    property alias hyprAnimCurve: hyprConfig.hyprAnimCurve
    property alias hyprAnimWindowStyle: hyprConfig.hyprAnimWindowStyle
    property alias hyprAnimWorkspaceStyle: hyprConfig.hyprAnimWorkspaceStyle
    property alias hyprAnimSpecialStyle: hyprConfig.hyprAnimSpecialStyle
    property alias hyprAnimLayerStyle: hyprConfig.hyprAnimLayerStyle
    property alias hyprAnimBorderSpin: hyprConfig.hyprAnimBorderSpin
    property alias hyprAnimBorderSpeed: hyprConfig.hyprAnimBorderSpeed
    property alias hyprAnimLayers: hyprConfig.hyprAnimLayers
    property alias hyprAnimWorkspaceWraparound: hyprConfig.hyprAnimWorkspaceWraparound
    property alias hyprAnimManualResizes: hyprConfig.hyprAnimManualResizes
    property alias hyprAnimMouseDragging: hyprConfig.hyprAnimMouseDragging
    property alias hyprBlurVariant: hyprConfig.hyprBlurVariant
    property alias hyprScreenShader: hyprConfig.hyprScreenShader
    property alias hyprBorderStyle: hyprConfig.hyprBorderStyle
    property alias hyprBorderAngle: hyprConfig.hyprBorderAngle
    property alias hyprSmartGaps: hyprConfig.hyprSmartGaps
    property alias hyprSmartBorderless: hyprConfig.hyprSmartBorderless
    property alias appOpacityBrowsers: hyprConfig.appOpacityBrowsers
    property alias appOpacityDiscord: hyprConfig.appOpacityDiscord
    property alias appOpacitySpotify: hyprConfig.appOpacitySpotify
    property alias appOpacityTelegram: hyprConfig.appOpacityTelegram
    property alias appOpacityDolphin: hyprConfig.appOpacityDolphin
    property alias appOpacityEditors: hyprConfig.appOpacityEditors
    property alias appOpacityMedia: hyprConfig.appOpacityMedia
    property alias terminalOpacityFoot: hyprConfig.terminalOpacityFoot
    property alias terminalOpacityKitty: hyprConfig.terminalOpacityKitty
    property alias enabledKbLayouts: hyprConfig.enabledKbLayouts
    readonly property alias keyboardLayoutCodes: hyprConfig.keyboardLayoutCodes
    property alias kbToggleShortcut: hyprConfig.kbToggleShortcut
    property alias kbCapsBehavior: hyprConfig.kbCapsBehavior
    property alias kbRepeatRate: hyprConfig.kbRepeatRate
    property alias kbRepeatDelay: hyprConfig.kbRepeatDelay
    property alias kbNumlockByDefault: hyprConfig.kbNumlockByDefault
    property alias gestureWorkspaceEnabled: hyprConfig.gestureWorkspaceEnabled
    property alias gestureWorkspaceInvert: hyprConfig.gestureWorkspaceInvert

    // System, LockScreen, Notifications, Launcher & Defaults domain
    property alias adaptivePowerEnabled: systemConfig.adaptivePowerEnabled
    property alias autoBatteryEyeCandy: systemConfig.autoBatteryEyeCandy
    property alias autoBatteryEcoLevel: systemConfig.autoBatteryEcoLevel
    property alias autoBatteryDim: systemConfig.autoBatteryDim
    property alias lockScreenShowClock: systemConfig.lockScreenShowClock
    property alias lockScreenShowDate: systemConfig.lockScreenShowDate
    property alias lockScreenShowSeconds: systemConfig.lockScreenShowSeconds
    property alias lockScreen24h: systemConfig.lockScreen24h
    property alias lockScreenShowMedia: systemConfig.lockScreenShowMedia
    property alias lockScreenShowMediaState: systemConfig.lockScreenShowMediaState
    property alias lockScreenShowBattery: systemConfig.lockScreenShowBattery
    property alias lockScreenClockStyle: systemConfig.lockScreenClockStyle
    property alias lockScreenAdaptiveContrast: systemConfig.lockScreenAdaptiveContrast
    property alias lockScreenBackgroundBlur: systemConfig.lockScreenBackgroundBlur
    property alias lockScreenBackgroundDim: systemConfig.lockScreenBackgroundDim
    property alias lockScreenClockLayout: systemConfig.lockScreenClockLayout
    property alias lockScreenClockWeight: systemConfig.lockScreenClockWeight
    property alias lockScreenAuthStyle: systemConfig.lockScreenAuthStyle
    property alias lockScreenAuthOpacity: systemConfig.lockScreenAuthOpacity
    property alias lockScreenAuthRadius: systemConfig.lockScreenAuthRadius
    property alias lockScreenShowMascot: systemConfig.lockScreenShowMascot
    property alias lockScreenShowWidgets: systemConfig.lockScreenShowWidgets
    property alias lockScreenShowCornerStatus: systemConfig.lockScreenShowCornerStatus
    property alias lockScreenAuthX: systemConfig.lockScreenAuthX
    property alias lockScreenAuthY: systemConfig.lockScreenAuthY
    property alias lockScreenClockX: systemConfig.lockScreenClockX
    property alias lockScreenClockY: systemConfig.lockScreenClockY
    property alias lockScreenGraceSeconds: systemConfig.lockScreenGraceSeconds
    property alias lockScreenCustomWallpaper: systemConfig.lockScreenCustomWallpaper
    property alias lockScreenShowPowerButtons: systemConfig.lockScreenShowPowerButtons
    property alias notificationsPopupsEnabled: systemConfig.notificationsPopupsEnabled
    property alias notificationsDndEnabled: systemConfig.notificationsDndEnabled
    property alias notificationsCriticalDuringDnd: systemConfig.notificationsCriticalDuringDnd
    property alias notificationGroupingEnabled: systemConfig.notificationGroupingEnabled
    property alias notificationVisualNovelStyle: systemConfig.notificationVisualNovelStyle
    property alias notificationPopupDuration: systemConfig.notificationPopupDuration
    property alias notificationHistoryLimit: systemConfig.notificationHistoryLimit
    property alias notificationQuietHoursEnabled: systemConfig.notificationQuietHoursEnabled
    property alias notificationDndWhileMediaPlaying: systemConfig.notificationDndWhileMediaPlaying
    property alias notificationQuietHoursStartHour: systemConfig.notificationQuietHoursStartHour
    property alias notificationQuietHoursEndHour: systemConfig.notificationQuietHoursEndHour
    property alias notificationAppPopupRules: systemConfig.notificationAppPopupRules
    property alias uiSoundsEnabled: systemConfig.uiSoundsEnabled
    property alias clipboardMaxItems: systemConfig.clipboardMaxItems
    property alias pinnedLauncherApps: systemConfig.pinnedLauncherApps
    property alias recentLauncherApps: systemConfig.recentLauncherApps
    property alias collapsedSettingsSections: systemConfig.collapsedSettingsSections
    property alias settingsAdvancedMode: systemConfig.settingsAdvancedMode
    property alias musicPlayer: systemConfig.musicPlayer
    property alias musicPlayerCommand: systemConfig.musicPlayerCommand
    property alias quoteCategory: systemConfig.quoteCategory
    property alias defaultTerminalCommand: systemConfig.defaultTerminalCommand
    property alias defaultBrowserAppId: systemConfig.defaultBrowserAppId
    property alias defaultCodingAppId: systemConfig.defaultCodingAppId
    property alias defaultFileManagerAppId: systemConfig.defaultFileManagerAppId
    property alias defaultTextEditorAppId: systemConfig.defaultTextEditorAppId
    property alias defaultImageViewerAppId: systemConfig.defaultImageViewerAppId
    property alias defaultVideoPlayerAppId: systemConfig.defaultVideoPlayerAppId
    property alias defaultMusicPlayerAppId: systemConfig.defaultMusicPlayerAppId
    property alias defaultPdfViewerAppId: systemConfig.defaultPdfViewerAppId
    property alias screenRecordAudioSource: systemConfig.screenRecordAudioSource
    property alias screenRecordResolution: systemConfig.screenRecordResolution
    property alias screenCaptureIncludeCursor: systemConfig.screenCaptureIncludeCursor
    property alias bossArenaBannerEnabled: systemConfig.bossArenaBannerEnabled
    property alias bossArenaBannerDuration: systemConfig.bossArenaBannerDuration
    property alias launcherNpcEnabled: systemConfig.launcherNpcEnabled
    property alias uiSoundsMuteInGame: systemConfig.uiSoundsMuteInGame
    property alias uiSoundsMuteInMedia: systemConfig.uiSoundsMuteInMedia
    property alias lyricsEnabled: systemConfig.lyricsEnabled
    property alias gamingBarTelemetryEnabled: systemConfig.gamingBarTelemetryEnabled
    property alias firstRunCompleted: systemConfig.firstRunCompleted

    function saveSettings() {
        storage.saveSettings();
    }

    function load() {
        storage.load();
    }

    function normalizeWallpaperDirectory(value) {
        return themeConfig.normalizeWallpaperDirectory(value);
    }

    function setWallpaperDirectory(value) {
        return themeConfig.setWallpaperDirectory(value);
    }

    function applyCursor(theme, size) {
        themeConfig.applyCursor(theme, size);
    }

    function applyFont(font, size) {
        themeConfig.applyFont(font, size);
    }

    function applyKeyboardLayouts() {
        hyprConfig.applyKeyboardLayouts();
    }

    function applyAnimationPreset(preset) {
        hyprConfig.applyAnimationPreset(preset);
    }

    function applyShadowGlow() {
        hyprConfig.applyShadowGlow();
    }

    function applyHyprAnimations() {
        hyprConfig.applyHyprAnimations();
    }

    function scheduleTerminalOpacitySync() {
        hyprConfig.scheduleTerminalOpacitySync();
    }

    function scheduleHyprRiceSync() {
        hyprConfig.scheduleHyprRiceSync();
    }

    function applyScreenShader() {
        hyprConfig.applyScreenShader();
    }

    function cycleScreenShader() {
        hyprConfig.cycleScreenShader();
    }

    function cycleDesktopVisualizerStyle() {
        barConfig.cycleDesktopVisualizerStyle();
    }

    function getLaneWidgets(laneId) {
        return barConfig.getLaneWidgets(laneId);
    }

    function setLaneWidgets(laneId, list) {
        barConfig.setLaneWidgets(laneId, list);
    }

    function addBarWidget(laneId, widgetType, initialConfig) {
        return barConfig.addBarWidget(laneId, widgetType, initialConfig);
    }

    function removeBarWidget(laneId, index) {
        return barConfig.removeBarWidget(laneId, index);
    }

    function moveBarWidget(laneId, index, delta) {
        return barConfig.moveBarWidget(laneId, index, delta);
    }

    function getWidgetConfig(instanceId) {
        return barConfig.getWidgetConfig(instanceId);
    }

    function setWidgetConfig(instanceId, patch) {
        barConfig.setWidgetConfig(instanceId, patch);
    }

    function resetLaneWidgets(laneId) {
        barConfig.resetLaneWidgets(laneId);
    }

    function findLaneForWidget(instanceId) {
        return barConfig.findLaneForWidget(instanceId);
    }

    function notificationAppKey(appName) {
        return systemConfig.notificationAppKey(appName);
    }

    function isNotificationAppEnabled(appName) {
        return systemConfig.isNotificationAppEnabled(appName);
    }

    function setNotificationAppEnabled(appName, enabled) {
        systemConfig.setNotificationAppEnabled(appName, enabled);
    }

    function toggleLauncherPin(appId) {
        systemConfig.toggleLauncherPin(appId);
    }

    function recordLauncherLaunch(appId) {
        systemConfig.recordLauncherLaunch(appId);
    }

    function playUiSound(kind) {
        systemConfig.playUiSound(kind);
    }

    function resetLockScreenLayout() {
        systemConfig.resetLockScreenLayout();
    }

    SettingsStorage {
        id: storage

        restartBlocked: AppState.screenLocked

        onCollectPayload: function(data) {
            systemConfig.writeToPrefs(data);
            barConfig.writeToPrefs(data);
            themeConfig.writeToPrefs(data);
            hyprConfig.writeToPrefs(data);

            data.powerProfile = SystemInfoService.powerProfile;
            data.animationSpeedFactor = HyprlandService.animationSpeedFactor;
            data.nightLightActive = DisplayProfileService.nightLightActive;
            data.caffeineActive = DisplayProfileService.caffeineActive;
            // Persist only a user-enabled Game Mode; daemon-only activation is temporary.
            data.gameModeActive = DisplayProfileService.gameModeActive && !DisplayProfileService.autoActivatedByDaemon;
            data.nightLightTemperature = DisplayProfileService.nightLightTemperature;
            data.keyboardLayout = HyprlandService.keyboardLayout;
            data.wpAutoShuffle = HyprlandService.wpAutoShuffle;
            data.wpShuffleInterval = HyprlandService.wpShuffleInterval;
            data.wpEnableTransitions = HyprlandService.wpEnableTransitions;
            data.wpTransitionType = HyprlandService.wpTransitionType;
            data.wpTransitionPos = HyprlandService.wpTransitionPos;
            data.wpTransitionStep = HyprlandService.wpTransitionStep;
            data.wpTransitionFps = HyprlandService.wpTransitionFps;
            data.wpTransitionAngle = HyprlandService.wpTransitionAngle;
            data.wpResizeMode = HyprlandService.wpResizeMode;
            data.wpCropGravity = HyprlandService.wpCropGravity;
            data.micMuted = AudioService.micMuted;
            data.micVolume = AudioService.micVolume;
        }

        onApplyPayload: function(prefs) {
            systemConfig.loadFromPrefs(prefs);

            const validPowerProfiles = ["power-saver", "balanced", "performance"];
            if (typeof prefs.powerProfile === "string" && validPowerProfiles.includes(prefs.powerProfile)) {
                SystemInfoService.powerProfile = prefs.powerProfile;
                if (!systemConfig.adaptivePowerEnabled)
                    SystemInfoService.applyProfile(prefs.powerProfile);
            } else if (!systemConfig.adaptivePowerEnabled) {
                SystemInfoService.applyProfile("balanced");
            }

            if (prefs.animationSpeedFactor !== undefined)
                HyprlandService.animationSpeedFactor = prefs.animationSpeedFactor;
            if (prefs.nightLightActive !== undefined)
                DisplayProfileService.nightLightActive = prefs.nightLightActive;
            if (prefs.caffeineActive !== undefined)
                DisplayProfileService.caffeineActive = prefs.caffeineActive;
            if (prefs.gameModeActive !== undefined)
                DisplayProfileService.gameModeActive = prefs.gameModeActive;
            if (prefs.nightLightTemperature !== undefined)
                DisplayProfileService.nightLightTemperature = prefs.nightLightTemperature;
            if (prefs.keyboardLayout !== undefined)
                HyprlandService.keyboardLayout = prefs.keyboardLayout;

            if (prefs.wpAutoShuffle !== undefined)
                HyprlandService.wpAutoShuffle = prefs.wpAutoShuffle;
            if (prefs.wpShuffleInterval !== undefined)
                HyprlandService.wpShuffleInterval = prefs.wpShuffleInterval;
            if (prefs.wpEnableTransitions !== undefined)
                HyprlandService.wpEnableTransitions = prefs.wpEnableTransitions;
            if (prefs.wpTransitionType !== undefined)
                HyprlandService.wpTransitionType = prefs.wpTransitionType;
            if (prefs.wpTransitionPos !== undefined)
                HyprlandService.wpTransitionPos = prefs.wpTransitionPos;
            if (prefs.wpTransitionStep !== undefined)
                HyprlandService.wpTransitionStep = prefs.wpTransitionStep;
            if (prefs.wpTransitionFps !== undefined)
                HyprlandService.wpTransitionFps = prefs.wpTransitionFps;
            if (prefs.wpTransitionAngle !== undefined)
                HyprlandService.wpTransitionAngle = prefs.wpTransitionAngle;
            if (prefs.wpResizeMode !== undefined)
                HyprlandService.wpResizeMode = prefs.wpResizeMode;
            if (prefs.wpCropGravity !== undefined)
                HyprlandService.wpCropGravity = prefs.wpCropGravity;

            if (prefs.micVolume !== undefined) {
                AudioService.micVolume = AudioService.hasPhysicalMic ? prefs.micVolume : 0;
                if (AudioService.hasPhysicalMic)
                    AudioService.setMicVolume(prefs.micVolume);
            }
            if (prefs.micMuted !== undefined) {
                AudioService.micMuted = AudioService.hasPhysicalMic ? prefs.micMuted : true;
                if (AudioService.hasPhysicalMic)
                    AudioService.setMicMuted(prefs.micMuted);
            }

            barConfig.loadFromPrefs(prefs);
            hyprConfig.loadFromPrefs(prefs);
            themeConfig.loadFromPrefs(prefs);
        }

        onLoadFallback: function() {
            if (!systemConfig.adaptivePowerEnabled)
                SystemInfoService.applyProfile("balanced");
            themeConfig.applyDefaults();
        }

        onLoadFinished: function() {
            Qt.callLater(SystemInfoService.syncAdaptiveProfile);
        }
    }

    BarConfig {
        id: barConfig

        loaded: storage.settingsLoaded
        onDirty: storage.saveSettings()
    }

    ThemeConfig {
        id: themeConfig

        loaded: storage.settingsLoaded
        onDirty: storage.saveSettings()
    }

    HyprConfig {
        id: hyprConfig

        loaded: storage.settingsLoaded
        onDirty: storage.saveSettings()
    }

    SystemConfig {
        id: systemConfig

        loaded: storage.settingsLoaded
        onDirty: storage.saveSettings()
    }

    Component.onCompleted: load()
}
