import QtQuick
import Quickshell
import qs.Core
import qs.Core.Services

// Power, LockScreen, Notifications, Clipboard, Launcher, Default Apps, Audio/UI sounds, and Capture domain.
QtObject {
    id: cfg

    property bool loaded: false

    signal dirty()

    // Power & battery
    property bool adaptivePowerEnabled: true
    property bool autoBatteryEyeCandy: true
    property string autoBatteryEcoLevel: "balanced"
    property bool autoBatteryDim: true

    // Lock screen appearance preferences
    property bool lockScreenShowClock: true
    property bool lockScreenShowDate: true
    property bool lockScreenShowSeconds: false
    property bool lockScreen24h: true
    property bool lockScreenShowMedia: true
    property bool lockScreenShowMediaState: true
    property bool lockScreenShowBattery: true
    property string lockScreenClockStyle: "classic"
    property bool lockScreenAdaptiveContrast: true
    property real lockScreenBackgroundBlur: 1.0
    property real lockScreenBackgroundDim: 0.7
    property string lockScreenClockLayout: "horizontal"
    property string lockScreenClockWeight: "bold"
    property string lockScreenAuthStyle: "regular"
    property real lockScreenAuthOpacity: 1.0
    property int lockScreenAuthRadius: -1
    property bool lockScreenShowMascot: true
    property bool lockScreenShowWidgets: true
    property bool lockScreenShowCornerStatus: true
    property real lockScreenAuthX: -1
    property real lockScreenAuthY: -1
    property real lockScreenClockX: -1
    property real lockScreenClockY: -1
    property int lockScreenGraceSeconds: 0
    property string lockScreenCustomWallpaper: ""
    property bool lockScreenShowPowerButtons: false

    function resetLockScreenLayout() {
        cfg.lockScreenAuthX = -1;
        cfg.lockScreenAuthY = -1;
        cfg.lockScreenClockX = -1;
        cfg.lockScreenClockY = -1;
    }

    // Notification preferences
    property bool notificationsPopupsEnabled: true
    property bool notificationsDndEnabled: false
    property bool notificationsCriticalDuringDnd: true
    property bool notificationGroupingEnabled: true
    property bool notificationVisualNovelStyle: false
    property int notificationPopupDuration: 5
    property int notificationHistoryLimit: 50
    property bool notificationQuietHoursEnabled: false
    property bool notificationDndWhileMediaPlaying: false
    property int notificationQuietHoursStartHour: 22
    property int notificationQuietHoursEndHour: 7
    // Only explicit per-app mutes are stored; apps are allowed by default.
    // Keys are normalized lower-case app names, values are false for muted popups.
    property var notificationAppPopupRules: ({})

    // Audio feedback, clipboard, launcher, settings UI, integrations
    property bool uiSoundsEnabled: true
    property int clipboardMaxItems: 100
    property var pinnedLauncherApps: []
    property var recentLauncherApps: []
    property var collapsedSettingsSections: []
    property bool settingsAdvancedMode: false
    property string musicPlayer: "none"
    property string musicPlayerCommand: ""
    property string quoteCategory: "All"

    // Default application preferences used by Veyra and Linux MIME associations.
    property string defaultTerminalCommand: "kitty"
    property string defaultBrowserAppId: ""
    property string defaultCodingAppId: ""
    property string defaultFileManagerAppId: ""
    property string defaultTextEditorAppId: ""
    property string defaultImageViewerAppId: ""
    property string defaultVideoPlayerAppId: ""
    property string defaultMusicPlayerAppId: ""
    property string defaultPdfViewerAppId: ""

    // Screen Capture recording defaults (v35)
    property string screenRecordAudioSource: "output"
    property string screenRecordResolution: "source"
    property bool screenCaptureIncludeCursor: false

    // Indie pixel-art extras
    property bool bossArenaBannerEnabled: true
    property real bossArenaBannerDuration: 2.0
    property bool launcherNpcEnabled: true
    property bool uiSoundsMuteInGame: true
    property bool uiSoundsMuteInMedia: false
    property bool lyricsEnabled: true
    property bool gamingBarTelemetryEnabled: true
    // Defaults to true so existing installs upgrading never get interrupted;
    // settings_prefs.json.example seeds false for brand-new fresh installs.
    property bool firstRunCompleted: true

    function notificationAppKey(appName) {
        return String(appName || "").trim().toLowerCase();
    }

    function isNotificationAppEnabled(appName) {
        const key = notificationAppKey(appName);
        if (key === "")
            return true;
        return notificationAppPopupRules[key] !== false;
    }

    function setNotificationAppEnabled(appName, enabled) {
        const key = notificationAppKey(appName);
        if (key === "")
            return;
        const next = Object.assign({}, notificationAppPopupRules || {});
        if (enabled)
            delete next[key];
        else
            next[key] = false;
        notificationAppPopupRules = next;
    }

    function toggleLauncherPin(appId) {
        if (!appId)
            return;
        let next = (pinnedLauncherApps || []).slice();
        let index = next.indexOf(appId);
        if (index >= 0)
            next.splice(index, 1);
        else
            next.push(appId);
        pinnedLauncherApps = next;
        if (loaded)
            dirty();
    }

    function recordLauncherLaunch(appId) {
        if (!appId)
            return;
        let next = (recentLauncherApps || []).slice();
        const index = next.indexOf(appId);
        if (index >= 0)
            next.splice(index, 1);
        next.unshift(appId);
        if (next.length > 12)
            next = next.slice(0, 12);
        recentLauncherApps = next;
        if (loaded)
            dirty();
    }

    function playUiSound(kind) {
        if (!loaded || !uiSoundsEnabled || XdgPaths.safeTestMode)
            return;
        const isArena = kind === "arena-chime" || kind === "arena-exit";
        if (uiSoundsMuteInGame && DisplayProfileService.gameModeActive && !isArena)
            return;
        if (uiSoundsMuteInMedia && MprisService.isPlaying && !isArena)
            return;
        const userSoundBase = XdgPaths.dataDir + "/sounds/" + kind;
        const sfxDir = Quickshell.shellDir + "/assets/pixel/sfx/";
        const sounds = {
            "power-plug":   [userSoundBase + ".oga", userSoundBase + ".wav", "/usr/share/sounds/ocean/stereo/power-plug.oga", "/usr/share/sounds/freedesktop/stereo/power-plug.oga"],
            "power-unplug": [userSoundBase + ".oga", userSoundBase + ".wav", "/usr/share/sounds/ocean/stereo/power-unplug.oga", "/usr/share/sounds/freedesktop/stereo/power-unplug.oga"],
            "record-start": [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "record_start.wav", "/usr/share/sounds/freedesktop/stereo/device-added.oga"],
            "record-stop":  [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "record_stop.wav", "/usr/share/sounds/ocean/stereo/outcome-success.oga", "/usr/share/sounds/freedesktop/stereo/complete.oga"],
            "lock":         [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "lock.wav", "/usr/share/sounds/freedesktop/stereo/service-logout.oga"],
            "unlock":       [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "unlock.wav", "/usr/share/sounds/freedesktop/stereo/service-login.oga"],
            "timer-done":   [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "timer_done.wav", "/usr/share/sounds/ocean/stereo/alarm-clock-elapsed.oga", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"],
            "shiero-chirp": [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "shiero_chirp.wav", "/usr/share/sounds/ocean/stereo/button-pressed.oga"],
            "arena-chime":  [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "arena_chime.wav", "/usr/share/sounds/ocean/stereo/completion-success.oga"],
            "arena-exit":   [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "arena_exit.wav", "/usr/share/sounds/ocean/stereo/completion-success.oga"],
            "fav-heart":    [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "fav_heart.wav", "/usr/share/sounds/ocean/stereo/button-pressed.oga"],
            "ui-tick":      [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "ui_tick.wav", "/usr/share/sounds/ocean/stereo/button-pressed.oga"],
            "shutter":      [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "shutter.wav", "/usr/share/sounds/freedesktop/stereo/camera-shutter.oga"],
            "auth-fail":    [userSoundBase + ".oga", userSoundBase + ".wav", sfxDir + "auth_fail.wav", "/usr/share/sounds/freedesktop/stereo/dialog-error.oga"]
        };
        const candidates = sounds[kind];
        if (!candidates || candidates.length === 0)
            return;
        Quickshell.execDetached([
            "sh", "-c",
            'for f in "$@"; do if [ -r "$f" ]; then (if command -v pw-play >/dev/null 2>&1; then exec pw-play "$f"; elif command -v paplay >/dev/null 2>&1; then exec paplay "$f"; fi) >/dev/null 2>&1; exit 0; fi; done',
            "veyra-sound"
        ].concat(candidates));
    }

    function writeToPrefs(data) {
        data.adaptivePowerEnabled = cfg.adaptivePowerEnabled;
        data.clipboardMaxItems = cfg.clipboardMaxItems;
        data.musicPlayer = cfg.musicPlayer;
        data.musicPlayerCommand = cfg.musicPlayerCommand;
        data.quoteCategory = cfg.quoteCategory;
        data.lockScreenShowClock = cfg.lockScreenShowClock;
        data.lockScreenShowDate = cfg.lockScreenShowDate;
        data.lockScreenShowSeconds = cfg.lockScreenShowSeconds;
        data.lockScreen24h = cfg.lockScreen24h;
        data.lockScreenShowMedia = cfg.lockScreenShowMedia;
        data.lockScreenShowMediaState = cfg.lockScreenShowMediaState;
        data.lockScreenShowBattery = cfg.lockScreenShowBattery;
        data.lockScreenClockStyle = cfg.lockScreenClockStyle;
        data.lockScreenAdaptiveContrast = cfg.lockScreenAdaptiveContrast;
        data.lockScreenBackgroundBlur = cfg.lockScreenBackgroundBlur;
        data.lockScreenBackgroundDim = cfg.lockScreenBackgroundDim;
        data.notificationsPopupsEnabled = cfg.notificationsPopupsEnabled;
        data.notificationsDndEnabled = cfg.notificationsDndEnabled;
        data.notificationsCriticalDuringDnd = cfg.notificationsCriticalDuringDnd;
        data.notificationGroupingEnabled = cfg.notificationGroupingEnabled;
        data.notificationVisualNovelStyle = cfg.notificationVisualNovelStyle;
        data.notificationPopupDuration = cfg.notificationPopupDuration;
        data.notificationHistoryLimit = cfg.notificationHistoryLimit;
        data.notificationQuietHoursEnabled = cfg.notificationQuietHoursEnabled;
        data.notificationDndWhileMediaPlaying = cfg.notificationDndWhileMediaPlaying;
        data.notificationQuietHoursStartHour = cfg.notificationQuietHoursStartHour;
        data.notificationQuietHoursEndHour = cfg.notificationQuietHoursEndHour;
        data.notificationAppPopupRules = cfg.notificationAppPopupRules;
        data.pinnedLauncherApps = cfg.pinnedLauncherApps;
        data.recentLauncherApps = cfg.recentLauncherApps;
        data.collapsedSettingsSections = cfg.collapsedSettingsSections;
        data.settingsAdvancedMode = cfg.settingsAdvancedMode;
        data.screenRecordAudioSource = cfg.screenRecordAudioSource;
        data.screenRecordResolution = cfg.screenRecordResolution;
        data.defaultTerminalCommand = cfg.defaultTerminalCommand;
        data.defaultBrowserAppId = cfg.defaultBrowserAppId;
        data.defaultCodingAppId = cfg.defaultCodingAppId;
        data.defaultFileManagerAppId = cfg.defaultFileManagerAppId;
        data.defaultTextEditorAppId = cfg.defaultTextEditorAppId;
        data.defaultImageViewerAppId = cfg.defaultImageViewerAppId;
        data.defaultVideoPlayerAppId = cfg.defaultVideoPlayerAppId;
        data.defaultMusicPlayerAppId = cfg.defaultMusicPlayerAppId;
        data.defaultPdfViewerAppId = cfg.defaultPdfViewerAppId;
        data.screenCaptureIncludeCursor = cfg.screenCaptureIncludeCursor;
        data.uiSoundsEnabled = cfg.uiSoundsEnabled;
        data.lockScreenClockLayout = cfg.lockScreenClockLayout;
        data.lockScreenClockWeight = cfg.lockScreenClockWeight;
        data.lockScreenAuthStyle = cfg.lockScreenAuthStyle;
        data.lockScreenAuthOpacity = cfg.lockScreenAuthOpacity;
        data.lockScreenAuthRadius = cfg.lockScreenAuthRadius;
        data.lockScreenShowMascot = cfg.lockScreenShowMascot;
        data.lockScreenShowWidgets = cfg.lockScreenShowWidgets;
        data.lockScreenShowCornerStatus = cfg.lockScreenShowCornerStatus;
        data.lockScreenAuthX = cfg.lockScreenAuthX;
        data.lockScreenAuthY = cfg.lockScreenAuthY;
        data.lockScreenClockX = cfg.lockScreenClockX;
        data.lockScreenClockY = cfg.lockScreenClockY;
        data.lockScreenGraceSeconds = cfg.lockScreenGraceSeconds;
        data.lockScreenCustomWallpaper = cfg.lockScreenCustomWallpaper;
        data.lockScreenShowPowerButtons = cfg.lockScreenShowPowerButtons;
        data.autoBatteryEyeCandy = cfg.autoBatteryEyeCandy;
        data.autoBatteryEcoLevel = cfg.autoBatteryEcoLevel;
        data.autoBatteryDim = cfg.autoBatteryDim;
        data.bossArenaBannerEnabled = cfg.bossArenaBannerEnabled;
        data.bossArenaBannerDuration = cfg.bossArenaBannerDuration;
        data.launcherNpcEnabled = cfg.launcherNpcEnabled;
        data.uiSoundsMuteInGame = cfg.uiSoundsMuteInGame;
        data.uiSoundsMuteInMedia = cfg.uiSoundsMuteInMedia;
        data.lyricsEnabled = cfg.lyricsEnabled;
        data.gamingBarTelemetryEnabled = cfg.gamingBarTelemetryEnabled;
        data.firstRunCompleted = cfg.firstRunCompleted;
    }

    function loadFromPrefs(prefs) {
        if (prefs.uiSoundsEnabled !== undefined)
            cfg.uiSoundsEnabled = Boolean(prefs.uiSoundsEnabled);
        if (["horizontal", "stacked"].indexOf(prefs.lockScreenClockLayout) !== -1)
            cfg.lockScreenClockLayout = prefs.lockScreenClockLayout;
        if (["thin", "regular", "bold"].indexOf(prefs.lockScreenClockWeight) !== -1)
            cfg.lockScreenClockWeight = prefs.lockScreenClockWeight;
        if (prefs.autoBatteryEyeCandy !== undefined)
            cfg.autoBatteryEyeCandy = Boolean(prefs.autoBatteryEyeCandy);
        if (["light", "balanced", "max"].indexOf(prefs.autoBatteryEcoLevel) !== -1)
            cfg.autoBatteryEcoLevel = prefs.autoBatteryEcoLevel;
        if (prefs.autoBatteryDim !== undefined)
            cfg.autoBatteryDim = Boolean(prefs.autoBatteryDim);

        if (prefs.pinnedLauncherApps !== undefined)
            cfg.pinnedLauncherApps = prefs.pinnedLauncherApps;
        if (prefs.recentLauncherApps !== undefined)
            cfg.recentLauncherApps = prefs.recentLauncherApps;
        if (Array.isArray(prefs.collapsedSettingsSections))
            cfg.collapsedSettingsSections = prefs.collapsedSettingsSections;
        if (prefs.settingsAdvancedMode !== undefined)
            cfg.settingsAdvancedMode = Boolean(prefs.settingsAdvancedMode);
        if (["none", "output", "input", "both"].indexOf(prefs.screenRecordAudioSource) !== -1)
            cfg.screenRecordAudioSource = prefs.screenRecordAudioSource;
        if (["source", "1080p", "720p", "480p"].indexOf(prefs.screenRecordResolution) !== -1)
            cfg.screenRecordResolution = prefs.screenRecordResolution;
        if (prefs.screenCaptureIncludeCursor !== undefined)
            cfg.screenCaptureIncludeCursor = Boolean(prefs.screenCaptureIncludeCursor);
        if (typeof prefs.defaultTerminalCommand === "string" && prefs.defaultTerminalCommand !== "")
            cfg.defaultTerminalCommand = prefs.defaultTerminalCommand;
        if (typeof prefs.defaultBrowserAppId === "string")
            cfg.defaultBrowserAppId = prefs.defaultBrowserAppId;
        if (typeof prefs.defaultCodingAppId === "string")
            cfg.defaultCodingAppId = prefs.defaultCodingAppId;
        if (typeof prefs.defaultFileManagerAppId === "string")
            cfg.defaultFileManagerAppId = prefs.defaultFileManagerAppId;
        if (typeof prefs.defaultTextEditorAppId === "string")
            cfg.defaultTextEditorAppId = prefs.defaultTextEditorAppId;
        if (typeof prefs.defaultImageViewerAppId === "string")
            cfg.defaultImageViewerAppId = prefs.defaultImageViewerAppId;
        if (typeof prefs.defaultVideoPlayerAppId === "string")
            cfg.defaultVideoPlayerAppId = prefs.defaultVideoPlayerAppId;
        if (typeof prefs.defaultMusicPlayerAppId === "string")
            cfg.defaultMusicPlayerAppId = prefs.defaultMusicPlayerAppId;
        if (typeof prefs.defaultPdfViewerAppId === "string")
            cfg.defaultPdfViewerAppId = prefs.defaultPdfViewerAppId;

        if (typeof prefs.adaptivePowerEnabled === "boolean")
            cfg.adaptivePowerEnabled = prefs.adaptivePowerEnabled;
        if (prefs.clipboardMaxItems !== undefined)
            cfg.clipboardMaxItems = prefs.clipboardMaxItems;
        if (prefs.musicPlayer !== undefined)
            cfg.musicPlayer = prefs.musicPlayer;
        if (prefs.musicPlayerCommand !== undefined)
            cfg.musicPlayerCommand = prefs.musicPlayerCommand;
        if (prefs.quoteCategory !== undefined)
            cfg.quoteCategory = prefs.quoteCategory;

        if (prefs.lockScreenShowClock !== undefined)
            cfg.lockScreenShowClock = Boolean(prefs.lockScreenShowClock);
        if (prefs.lockScreenShowDate !== undefined)
            cfg.lockScreenShowDate = Boolean(prefs.lockScreenShowDate);
        if (prefs.lockScreenShowSeconds !== undefined)
            cfg.lockScreenShowSeconds = Boolean(prefs.lockScreenShowSeconds);
        if (prefs.lockScreen24h !== undefined)
            cfg.lockScreen24h = Boolean(prefs.lockScreen24h);
        if (prefs.lockScreenShowMedia !== undefined)
            cfg.lockScreenShowMedia = Boolean(prefs.lockScreenShowMedia);
        if (prefs.lockScreenShowMediaState !== undefined)
            cfg.lockScreenShowMediaState = Boolean(prefs.lockScreenShowMediaState);
        if (prefs.lockScreenShowBattery !== undefined)
            cfg.lockScreenShowBattery = Boolean(prefs.lockScreenShowBattery);
        if (prefs.lockScreenClockStyle !== undefined) {
            const style = String(prefs.lockScreenClockStyle);
            cfg.lockScreenClockStyle = ["classic", "compact", "minimal"].includes(style) ? style : "classic";
        }
        if (prefs.lockScreenAdaptiveContrast !== undefined)
            cfg.lockScreenAdaptiveContrast = Boolean(prefs.lockScreenAdaptiveContrast);
        if (prefs.lockScreenBackgroundBlur !== undefined)
            cfg.lockScreenBackgroundBlur = Math.max(0, Math.min(1, Number(prefs.lockScreenBackgroundBlur)));
        if (prefs.lockScreenBackgroundDim !== undefined)
            cfg.lockScreenBackgroundDim = Math.max(0, Math.min(0.95, Number(prefs.lockScreenBackgroundDim)));
        if (prefs.lockScreenAuthStyle !== undefined) {
            const authStyle = String(prefs.lockScreenAuthStyle);
            cfg.lockScreenAuthStyle = ["regular", "compact"].includes(authStyle) ? authStyle : "regular";
        }
        if (prefs.lockScreenAuthOpacity !== undefined && Number.isFinite(Number(prefs.lockScreenAuthOpacity)))
            cfg.lockScreenAuthOpacity = Math.max(0.25, Math.min(1.0, Number(prefs.lockScreenAuthOpacity)));
        if (prefs.lockScreenAuthRadius !== undefined && Number.isFinite(Number(prefs.lockScreenAuthRadius))) {
            const rad = Math.round(Number(prefs.lockScreenAuthRadius));
            cfg.lockScreenAuthRadius = rad < 0 ? -1 : Math.max(0, Math.min(32, rad));
        }
        if (prefs.lockScreenShowMascot !== undefined)
            cfg.lockScreenShowMascot = Boolean(prefs.lockScreenShowMascot);
        if (prefs.lockScreenShowWidgets !== undefined)
            cfg.lockScreenShowWidgets = Boolean(prefs.lockScreenShowWidgets);
        if (prefs.lockScreenShowCornerStatus !== undefined)
            cfg.lockScreenShowCornerStatus = Boolean(prefs.lockScreenShowCornerStatus);
        if (prefs.lockScreenAuthX !== undefined && Number.isFinite(Number(prefs.lockScreenAuthX))) {
            const ax = Number(prefs.lockScreenAuthX);
            cfg.lockScreenAuthX = ax < 0 ? -1 : Math.max(0, Math.min(1, ax));
        }
        if (prefs.lockScreenAuthY !== undefined && Number.isFinite(Number(prefs.lockScreenAuthY))) {
            const ay = Number(prefs.lockScreenAuthY);
            cfg.lockScreenAuthY = ay < 0 ? -1 : Math.max(0, Math.min(1, ay));
        }
        if (prefs.lockScreenClockX !== undefined && Number.isFinite(Number(prefs.lockScreenClockX))) {
            const cx = Number(prefs.lockScreenClockX);
            cfg.lockScreenClockX = cx < 0 ? -1 : Math.max(0, Math.min(1, cx));
        }
        if (prefs.lockScreenClockY !== undefined && Number.isFinite(Number(prefs.lockScreenClockY))) {
            const cy = Number(prefs.lockScreenClockY);
            cfg.lockScreenClockY = cy < 0 ? -1 : Math.max(0, Math.min(1, cy));
        }
        if (prefs.lockScreenGraceSeconds !== undefined && Number.isFinite(Number(prefs.lockScreenGraceSeconds)))
            cfg.lockScreenGraceSeconds = Math.max(0, Math.min(60, Math.round(Number(prefs.lockScreenGraceSeconds))));
        if (prefs.lockScreenCustomWallpaper !== undefined)
            cfg.lockScreenCustomWallpaper = String(prefs.lockScreenCustomWallpaper || "").trim();
        if (prefs.lockScreenShowPowerButtons !== undefined)
            cfg.lockScreenShowPowerButtons = Boolean(prefs.lockScreenShowPowerButtons);

        if (prefs.notificationsPopupsEnabled !== undefined)
            cfg.notificationsPopupsEnabled = Boolean(prefs.notificationsPopupsEnabled);
        if (prefs.notificationsDndEnabled !== undefined)
            cfg.notificationsDndEnabled = Boolean(prefs.notificationsDndEnabled);
        if (prefs.notificationsCriticalDuringDnd !== undefined)
            cfg.notificationsCriticalDuringDnd = Boolean(prefs.notificationsCriticalDuringDnd);
        if (prefs.notificationGroupingEnabled !== undefined)
            cfg.notificationGroupingEnabled = Boolean(prefs.notificationGroupingEnabled);
        if (prefs.notificationVisualNovelStyle !== undefined)
            cfg.notificationVisualNovelStyle = Boolean(prefs.notificationVisualNovelStyle);
        if (prefs.notificationPopupDuration !== undefined)
            cfg.notificationPopupDuration = Math.max(2, Math.min(15, Math.round(Number(prefs.notificationPopupDuration))));
        if (prefs.notificationHistoryLimit !== undefined)
            cfg.notificationHistoryLimit = Math.max(10, Math.min(100, Math.round(Number(prefs.notificationHistoryLimit))));
        if (prefs.notificationQuietHoursEnabled !== undefined)
            cfg.notificationQuietHoursEnabled = Boolean(prefs.notificationQuietHoursEnabled);
        if (prefs.notificationDndWhileMediaPlaying !== undefined)
            cfg.notificationDndWhileMediaPlaying = Boolean(prefs.notificationDndWhileMediaPlaying);
        if (prefs.notificationQuietHoursStartHour !== undefined)
            cfg.notificationQuietHoursStartHour = Math.max(0, Math.min(23, Math.round(Number(prefs.notificationQuietHoursStartHour))));
        if (prefs.notificationQuietHoursEndHour !== undefined)
            cfg.notificationQuietHoursEndHour = Math.max(0, Math.min(23, Math.round(Number(prefs.notificationQuietHoursEndHour))));
        if (prefs.notificationAppPopupRules !== undefined && prefs.notificationAppPopupRules !== null && typeof prefs.notificationAppPopupRules === "object" && !Array.isArray(prefs.notificationAppPopupRules)) {
            const validRules = {};
            for (const appKey in prefs.notificationAppPopupRules) {
                if (Object.prototype.hasOwnProperty.call(prefs.notificationAppPopupRules, appKey) && prefs.notificationAppPopupRules[appKey] === false)
                    validRules[String(appKey).trim().toLowerCase()] = false;
            }
            cfg.notificationAppPopupRules = validRules;
        }
        if (prefs.bossArenaBannerEnabled !== undefined)
            cfg.bossArenaBannerEnabled = Boolean(prefs.bossArenaBannerEnabled);
        if (prefs.bossArenaBannerDuration !== undefined && !isNaN(Number(prefs.bossArenaBannerDuration)))
            cfg.bossArenaBannerDuration = Math.max(0.5, Math.min(10.0, Math.round(Number(prefs.bossArenaBannerDuration) * 10) / 10));
        if (prefs.launcherNpcEnabled !== undefined)
            cfg.launcherNpcEnabled = Boolean(prefs.launcherNpcEnabled);
        if (prefs.uiSoundsMuteInGame !== undefined)
            cfg.uiSoundsMuteInGame = Boolean(prefs.uiSoundsMuteInGame);
        if (prefs.uiSoundsMuteInMedia !== undefined)
            cfg.uiSoundsMuteInMedia = Boolean(prefs.uiSoundsMuteInMedia);
        if (prefs.lyricsEnabled !== undefined)
            cfg.lyricsEnabled = Boolean(prefs.lyricsEnabled);
        if (prefs.gamingBarTelemetryEnabled !== undefined)
            cfg.gamingBarTelemetryEnabled = Boolean(prefs.gamingBarTelemetryEnabled);
        if (prefs.firstRunCompleted !== undefined)
            cfg.firstRunCompleted = Boolean(prefs.firstRunCompleted);
    }

    onAdaptivePowerEnabledChanged: {
        if (loaded) {
            dirty();
            Qt.callLater(SystemInfoService.syncAdaptiveProfile);
        }
    }
    onAutoBatteryEcoLevelChanged: { if (loaded) dirty(); }
    onAutoBatteryEyeCandyChanged: {
        if (loaded) {
            dirty();
            SystemInfoService.applyBatteryEcoRules(SystemInfoService.lastOnBatteryState, false);
        }
    }
    onAutoBatteryDimChanged: {
        if (loaded) {
            dirty();
            SystemInfoService.applyBatteryEcoRules(SystemInfoService.lastOnBatteryState, false);
        }
    }
    onScreenRecordAudioSourceChanged: { if (loaded) dirty(); }
    onScreenRecordResolutionChanged: { if (loaded) dirty(); }
    onScreenCaptureIncludeCursorChanged: { if (loaded) dirty(); }
    onCollapsedSettingsSectionsChanged: { if (loaded) dirty(); }
    onSettingsAdvancedModeChanged: { if (loaded) dirty(); }
    onDefaultTerminalCommandChanged: { if (loaded) dirty(); }
    onDefaultBrowserAppIdChanged: { if (loaded) dirty(); }
    onDefaultCodingAppIdChanged: { if (loaded) dirty(); }
    onDefaultFileManagerAppIdChanged: { if (loaded) dirty(); }
    onDefaultTextEditorAppIdChanged: { if (loaded) dirty(); }
    onDefaultImageViewerAppIdChanged: { if (loaded) dirty(); }
    onDefaultVideoPlayerAppIdChanged: { if (loaded) dirty(); }
    onDefaultMusicPlayerAppIdChanged: { if (loaded) dirty(); }
    onDefaultPdfViewerAppIdChanged: { if (loaded) dirty(); }
    onClipboardMaxItemsChanged: { if (loaded) dirty(); }
    onMusicPlayerChanged: { if (loaded) dirty(); }
    onMusicPlayerCommandChanged: { if (loaded) dirty(); }
    onQuoteCategoryChanged: { if (loaded) dirty(); }
    onUiSoundsEnabledChanged: { if (loaded) dirty(); }
    onLockScreenShowClockChanged: { if (loaded) dirty(); }
    onLockScreenShowDateChanged: { if (loaded) dirty(); }
    onLockScreenShowSecondsChanged: { if (loaded) dirty(); }
    onLockScreen24hChanged: { if (loaded) dirty(); }
    onLockScreenShowMediaChanged: { if (loaded) dirty(); }
    onLockScreenShowMediaStateChanged: { if (loaded) dirty(); }
    onLockScreenShowBatteryChanged: { if (loaded) dirty(); }
    onLockScreenClockStyleChanged: { if (loaded) dirty(); }
    onLockScreenAdaptiveContrastChanged: { if (loaded) dirty(); }
    onLockScreenBackgroundBlurChanged: { if (loaded) dirty(); }
    onLockScreenBackgroundDimChanged: { if (loaded) dirty(); }
    onLockScreenClockLayoutChanged: { if (loaded) dirty(); }
    onLockScreenClockWeightChanged: { if (loaded) dirty(); }
    onLockScreenAuthStyleChanged: { if (loaded) dirty(); }
    onLockScreenAuthOpacityChanged: { if (loaded) dirty(); }
    onLockScreenAuthRadiusChanged: { if (loaded) dirty(); }
    onLockScreenShowMascotChanged: { if (loaded) dirty(); }
    onLockScreenShowWidgetsChanged: { if (loaded) dirty(); }
    onLockScreenShowCornerStatusChanged: { if (loaded) dirty(); }
    onLockScreenAuthXChanged: { if (loaded) dirty(); }
    onLockScreenAuthYChanged: { if (loaded) dirty(); }
    onLockScreenClockXChanged: { if (loaded) dirty(); }
    onLockScreenClockYChanged: { if (loaded) dirty(); }
    onLockScreenGraceSecondsChanged: { if (loaded) dirty(); }
    onLockScreenCustomWallpaperChanged: { if (loaded) dirty(); }
    onLockScreenShowPowerButtonsChanged: { if (loaded) dirty(); }
    onNotificationsPopupsEnabledChanged: { if (loaded) dirty(); }
    onNotificationsDndEnabledChanged: { if (loaded) dirty(); }
    onNotificationsCriticalDuringDndChanged: { if (loaded) dirty(); }
    onNotificationGroupingEnabledChanged: { if (loaded) dirty(); }
    onNotificationVisualNovelStyleChanged: { if (loaded) dirty(); }
    onNotificationPopupDurationChanged: { if (loaded) dirty(); }
    onNotificationHistoryLimitChanged: { if (loaded) dirty(); }
    onNotificationQuietHoursEnabledChanged: { if (loaded) dirty(); }
    onNotificationDndWhileMediaPlayingChanged: { if (loaded) dirty(); }
    onNotificationQuietHoursStartHourChanged: { if (loaded) dirty(); }
    onNotificationQuietHoursEndHourChanged: { if (loaded) dirty(); }
    onNotificationAppPopupRulesChanged: { if (loaded) dirty(); }
    onBossArenaBannerEnabledChanged: { if (loaded) dirty(); }
    onBossArenaBannerDurationChanged: { if (loaded) dirty(); }
    onLauncherNpcEnabledChanged: { if (loaded) dirty(); }
    onUiSoundsMuteInGameChanged: { if (loaded) dirty(); }
    onUiSoundsMuteInMediaChanged: { if (loaded) dirty(); }
    onLyricsEnabledChanged: { if (loaded) dirty(); }
    onGamingBarTelemetryEnabledChanged: { if (loaded) dirty(); }
    onFirstRunCompletedChanged: { if (loaded) dirty(); }
}
