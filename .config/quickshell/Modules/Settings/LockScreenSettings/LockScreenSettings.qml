import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Lock Screen"
    pageDescription: "Personalize the lock-screen background, clock and visibility."
    pageIcon: "pixel-lock"
    property int hypridleLockMinutes: 5
    property int hypridleScreenOffMinutes: 10
    property int hypridleSuspendMinutes: 30
    property int hypridleDimMinutes: 3
    property bool hypridleHasLock: false
    property bool hypridleHasScreenOff: false
    property bool hypridleHasSuspend: false
    property bool hypridleAutoDimSupported: false
    property bool hypridleAutoDimEnabled: false
    property bool hypridleBatterySuspendSupported: false
    property bool hypridleSuspendBatteryOnly: false
    property bool hypridleBusy: false
    property bool hypridleReceivedResponse: false
    property string hypridleProcessMode: "status"
    property string hypridleStatus: "Checking your Hypridle configuration…"
    property bool sddmSyncBusy: false
    property string sddmSyncStatus: ""

    function syncLockToSddm() {
        if (root.sddmSyncBusy || sddmSyncProc.running)
            return;
        root.sddmSyncBusy = true;
        root.sddmSyncStatus = "Syncing lock screen theme to SDDM…";
        sddmSyncProc.command = ["bash", XdgPaths.dataDir + "/sddm-theme/sync-sddm-wallpaper.sh"];
        sddmSyncProc.running = true;
    }

    function handleHypridleResponse(data) {
        let result;
        try {
            result = JSON.parse(data.trim());
        } catch (error) {
            root.hypridleStatus = "Could not read Hypridle's response. Check the Quickshell log.";
            root.hypridleBusy = false;
            root.hypridleReceivedResponse = true;
            return;
        }

        root.hypridleReceivedResponse = true;
        root.hypridleStatus = result.message || (result.ok ? "Hypridle configuration loaded." : "Could not inspect Hypridle configuration.");
        const actions = result.actions || ({});
        if (actions.lock) {
            root.hypridleHasLock = Boolean(actions.lock.found);
            if (actions.lock.found)
                root.hypridleLockMinutes = Math.max(1, Number(actions.lock.minutes));
        }
        if (actions.screen_off) {
            root.hypridleHasScreenOff = Boolean(actions.screen_off.found);
            if (actions.screen_off.found)
                root.hypridleScreenOffMinutes = Math.max(1, Number(actions.screen_off.minutes));
        }
        if (actions.suspend) {
            root.hypridleHasSuspend = Boolean(actions.suspend.found);
            if (actions.suspend.found)
                root.hypridleSuspendMinutes = Math.max(1, Number(actions.suspend.minutes));
        }
        root.hypridleAutoDimSupported = Boolean(result.auto_dim_supported);
        root.hypridleAutoDimEnabled = Boolean(result.auto_dim_enabled);
        if (result.dim_minutes !== undefined)
            root.hypridleDimMinutes = Math.max(1, Number(result.dim_minutes));
        root.hypridleBatterySuspendSupported = Boolean(result.battery_suspend_supported);
        root.hypridleSuspendBatteryOnly = Boolean(result.suspend_on_battery_only);
        root.hypridleBusy = false;
    }

    function loadHypridleConfig() {
        if (hypridleStatusProcess.running || hypridleApplyProcess.running)
            return;
        root.hypridleProcessMode = "status";
        root.hypridleReceivedResponse = false;
        root.hypridleStatus = "Checking your Hypridle configuration…";
        hypridleStatusProcess.running = true;
    }

    function applyHypridleConfig() {
        if (root.hypridleBusy || !(root.hypridleHasLock || root.hypridleHasScreenOff || root.hypridleHasSuspend || root.hypridleAutoDimSupported))
            return;
        if (root.hypridleAutoDimSupported && root.hypridleAutoDimEnabled && root.hypridleHasLock && root.hypridleDimMinutes > root.hypridleLockMinutes) {
            root.hypridleStatus = "Please set the auto-dim timeout earlier than (or equal to) the lock timeout.";
            return;
        }
        if (root.hypridleHasLock && root.hypridleHasScreenOff && root.hypridleLockMinutes > root.hypridleScreenOffMinutes) {
            root.hypridleStatus = "Please set the lock timeout earlier than display-off so the session is locked before the screen turns off.";
            return;
        }
        if (root.hypridleHasScreenOff && root.hypridleHasSuspend && root.hypridleScreenOffMinutes > root.hypridleSuspendMinutes) {
            root.hypridleStatus = "Please set display-off earlier than suspend so the display can turn off before the laptop suspends.";
            return;
        }
        if (root.hypridleHasLock && root.hypridleHasSuspend && root.hypridleLockMinutes > root.hypridleSuspendMinutes) {
            root.hypridleStatus = "Please set the lock timeout earlier than suspend so the session locks before sleep.";
            return;
        }
        root.hypridleBusy = true;
        root.hypridleProcessMode = "apply";
        root.hypridleReceivedResponse = false;
        root.hypridleStatus = "Updating Hypridle and restarting it…";
        const cmd = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/hypridle_settings.py",
            "apply",
            root.hypridleHasLock ? String(root.hypridleLockMinutes) : "-",
            root.hypridleHasScreenOff ? String(root.hypridleScreenOffMinutes) : "-",
            root.hypridleHasSuspend ? String(root.hypridleSuspendMinutes) : "-"
        ];
        if (root.hypridleAutoDimSupported) {
            cmd.push("--auto-dim=" + (root.hypridleAutoDimEnabled ? "true" : "false"));
            if (root.hypridleAutoDimEnabled)
                cmd.push("--dim-minutes=" + String(root.hypridleDimMinutes));
        }
        if (root.hypridleBatterySuspendSupported) {
            cmd.push("--battery-suspend=" + (root.hypridleSuspendBatteryOnly ? "true" : "false"));
        }
        hypridleApplyProcess.command = cmd;
        hypridleApplyProcess.running = true;
    }

    function openLockWallpaperDialog() {
        lockWallpaperDialogLoader.active = false;
        lockWallpaperDialogLoader.active = true;
    }

    function lockWallpaperFilename() {
        const raw = String(SettingsService.lockScreenCustomWallpaper || "").trim();
        if (raw === "")
            return "Using desktop wallpaper";
        const parts = raw.split("/");
        return parts[parts.length - 1] || raw;
    }

    Component.onCompleted: root.loadHypridleConfig()

    SettingsBentoGrid {
        id: lockGrid

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Layout & Widgets"
            icon: "pixel-sparkles"

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: Tokens.radiusSm
                    color: editHover.containsMouse ? Qt.lighter(Tokens.accent, 1.08) : Tokens.accent
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineContrast

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        SvgIcon {
                            icon: "pixel-sparkles"
                            iconSize: 14
                            crisp: true
                            iconColor: Tokens.surface0
                        }
                        ThemedText {
                            text: "Open Lock Screen Editor"
                            customSize: 12
                            font.bold: true
                            color: Tokens.surface0
                        }
                    }

                    MouseArea {
                        id: editHover

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SettingsService.playUiSound("ui-tick");
                            LockScreenWidgetRegistry.openEditor();
                        }
                    }
                }

                Rectangle {
                    readonly property bool hasCustom: SettingsService.lockScreenAuthX >= 0 || SettingsService.lockScreenClockX >= 0

                    width: resetLayoutTxt.implicitWidth + 20
                    height: 36
                    radius: Tokens.radiusSm
                    opacity: hasCustom ? 1.0 : 0.45
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineStrong

                    ThemedText {
                        id: resetLayoutTxt

                        anchors.centerIn: parent
                        text: "Reset Positions"
                        customSize: 11
                        font.bold: true
                        color: Tokens.textPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: parent.hasCustom
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            SettingsService.playUiSound("ui-tick");
                            SettingsService.resetLockScreenLayout();
                        }
                    }
                }
            }

            SettingSegmented {
                label: "Login Box Style"
                description: "Regular card with avatar & greeting, or a slim Compact password pill"
                model: [
                    { "text": "Regular", "value": "regular" },
                    { "text": "Compact", "value": "compact" }
                ]
                currentValue: SettingsService.lockScreenAuthStyle
                onActivated: (value) => SettingsService.lockScreenAuthStyle = value
            }

            SettingSpinBox {
                label: "Login Card Opacity"
                description: "Adjust transparency of the password box card"
                from: 25
                to: 100
                stepSize: 5
                suffix: "%"
                value: Math.round(SettingsService.lockScreenAuthOpacity * 100)
                defaultValue: 100
                onMoved: (val) => SettingsService.lockScreenAuthOpacity = Math.max(0.25, Math.min(1.0, Math.round(val) / 100))
            }

            SettingToggle {
                label: "Show Lock Mascot"
                description: "Display perched Pixel Shiero on the lock screen login card"
                checked: SettingsService.lockScreenShowMascot
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenShowMascot)
                        SettingsService.lockScreenShowMascot = checked;
                }
            }

            SettingToggle {
                label: "Show Lock Screen Widgets"
                description: "Render Veyra desktop widget plugins placed via the Lock Screen Editor"
                checked: SettingsService.lockScreenShowWidgets
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenShowWidgets)
                        SettingsService.lockScreenShowWidgets = checked;
                }
            }

            SettingToggle {
                label: "Show Corner Status HUD"
                description: "Show top-left and top-right status groups on the lock screen"
                checked: SettingsService.lockScreenShowCornerStatus
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenShowCornerStatus)
                        SettingsService.lockScreenShowCornerStatus = checked;
                }
            }

            SettingToggle {
                label: "Show Power Buttons"
                description: "Display bottom-right Suspend, Reboot, and Power Off pills with 2-click confirm"
                checked: SettingsService.lockScreenShowPowerButtons
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenShowPowerButtons)
                        SettingsService.lockScreenShowPowerButtons = checked;
                }
            }

            SettingSpinBox {
                label: "Passwordless Grace Period"
                description: "Unlock with any key or mouse movement right after locking (0s = disabled; strict/suspend locks skip grace)"
                from: 0
                to: 60
                stepSize: 5
                suffix: "s"
                value: SettingsService.lockScreenGraceSeconds
                defaultValue: 0
                onMoved: (val) => SettingsService.lockScreenGraceSeconds = Math.max(0, Math.min(60, Math.round(val)))
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Background"
            icon: "pixel-picture"

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                ThemedText {
                    text: "Dedicated Lock Wallpaper"
                    customSize: 12
                    font.weight: Font.DemiBold
                    color: Tokens.textPrimary
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: root.lockWallpaperFilename()
                    customSize: 11
                    color: SettingsService.lockScreenCustomWallpaper !== "" ? Tokens.accent : Tokens.textMuted
                    elide: Text.ElideMiddle
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    VeyraButton {
                        text: "Choose Lock Wallpaper"
                        variant: "secondary"
                        onClicked: root.openLockWallpaperDialog()
                    }

                    VeyraButton {
                        text: "Use Desktop"
                        variant: "ghost"
                        enabled: SettingsService.lockScreenCustomWallpaper !== ""
                        onClicked: SettingsService.lockScreenCustomWallpaper = ""
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    VeyraButton {
                        text: root.sddmSyncBusy ? "Syncing…" : "Sync to SDDM"
                        variant: "secondary"
                        enabled: !root.sddmSyncBusy
                        onClicked: root.syncLockToSddm()
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: root.sddmSyncStatus !== ""
                            ? root.sddmSyncStatus
                            : "Push lock wallpaper, palette, and appearance to SDDM"
                        customSize: 11
                        color: root.sddmSyncStatus !== "" ? Tokens.accent : Tokens.textMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }

            SettingSpinBox {
                label: "Wallpaper Blur"
                description: "Adjust how soft the current wallpaper looks behind the lock screen"
                from: 0
                to: 1
                stepSize: 0.1
                decimals: 1
                value: SettingsService.lockScreenBackgroundBlur
                defaultValue: 1
                onMoved: (val) => SettingsService.lockScreenBackgroundBlur = Math.max(0, Math.min(1, Number(val.toFixed(1))))
            }

            SettingSpinBox {
                label: "Background Dimming"
                description: "Darken the wallpaper to keep the lock screen text readable"
                from: 0
                to: 95
                stepSize: 5
                suffix: "%"
                value: Math.round(SettingsService.lockScreenBackgroundDim * 100)
                defaultValue: 70
                onMoved: (val) => SettingsService.lockScreenBackgroundDim = Math.max(0, Math.min(0.95, Math.round(val) / 100))
            }

            SettingToggle {
                label: "Adaptive Text Contrast"
                description: "Use high-contrast text colors matched to the wallpaper palette light/dark variant"
                checked: SettingsService.lockScreenAdaptiveContrast
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenAdaptiveContrast)
                        SettingsService.lockScreenAdaptiveContrast = checked;
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spaceMd

            AppGroup {
                Layout.fillWidth: true
                title: "Status Indicators"
                icon: "pixel-battery-charging"

                SettingToggle {
                    label: "Show Battery Status"
                    description: "Display the current battery percentage and charging state when available"
                    checked: SettingsService.lockScreenShowBattery
                    onCheckedChanged: {
                        if (checked !== SettingsService.lockScreenShowBattery)
                            SettingsService.lockScreenShowBattery = checked;
                    }
                }
            }

            AppGroup {
                Layout.fillWidth: true
                title: "Now Playing"
                icon: "pixel-music"

                SettingToggle {
                    label: "Show Music Information"
                    description: "Show the current track when a media player is available"
                    checked: SettingsService.lockScreenShowMedia
                    onCheckedChanged: {
                        if (checked !== SettingsService.lockScreenShowMedia)
                            SettingsService.lockScreenShowMedia = checked;
                    }
                }

                SettingToggle {
                    label: "Show Playback State"
                    description: "Show a small Playing or Paused label inside the music pill"
                    checked: SettingsService.lockScreenShowMediaState
                    onCheckedChanged: {
                        if (checked !== SettingsService.lockScreenShowMediaState)
                            SettingsService.lockScreenShowMediaState = checked;
                    }
                    enabled: SettingsService.lockScreenShowMedia
                    opacity: enabled ? 1 : 0.5
                }
            }
        }

        AppGroup {
            Layout.columnSpan: lockGrid.columns
            Layout.fillWidth: true
            title: "Clock & Date"
            icon: "pixel-timer"

            ThemedSelect {
                label: "Clock Style"
                description: "Choose the visual size of the lock-screen clock"
                model: ["classic", "compact", "minimal"]
                currentIndex: {
                    let idx = model.indexOf(SettingsService.lockScreenClockStyle);
                    return idx >= 0 ? idx : 0;
                }
                textMap: ({ "classic": "Classic", "compact": "Compact", "minimal": "Minimal" })
                onActivated: (index) => SettingsService.lockScreenClockStyle = model[index]
            }

            SettingSegmented {
                label: "Clock Layout"
                description: "Display hours and minutes side-by-side or stacked vertically."
                model: [
                    { "text": "Horizontal (HH:MM)", "value": "horizontal" },
                    { "text": "Stacked (HH / MM)", "value": "stacked" }
                ]
                currentValue: SettingsService.lockScreenClockLayout
                onActivated: (value) => SettingsService.lockScreenClockLayout = value
            }

            SettingSegmented {
                label: "Clock Font Weight"
                description: "Adjust the stroke weight of the lock screen clock digits."
                model: [
                    { "text": "Thin", "value": "thin" },
                    { "text": "Regular", "value": "regular" },
                    { "text": "Bold", "value": "bold" }
                ]
                currentValue: SettingsService.lockScreenClockWeight
                onActivated: (value) => SettingsService.lockScreenClockWeight = value
            }

            SettingToggle {
                label: "Show Clock"
                description: "Display the large clock on the lock screen"
                checked: SettingsService.lockScreenShowClock
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenShowClock)
                        SettingsService.lockScreenShowClock = checked;
                }
            }

            SettingToggle {
                label: "Show Date"
                description: "Display the date below the clock"
                checked: SettingsService.lockScreenShowDate
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenShowDate)
                        SettingsService.lockScreenShowDate = checked;
                }
            }

            SettingToggle {
                label: "24-hour Clock"
                description: "Use 24-hour time instead of AM/PM"
                checked: SettingsService.lockScreen24h
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreen24h)
                        SettingsService.lockScreen24h = checked;
                }
            }

            SettingToggle {
                label: "Show Seconds"
                description: "Add seconds to the lock screen clock"
                checked: SettingsService.lockScreenShowSeconds
                onCheckedChanged: {
                    if (checked !== SettingsService.lockScreenShowSeconds)
                        SettingsService.lockScreenShowSeconds = checked;
                }
            }
        }

        AppGroup {
            Layout.columnSpan: lockGrid.columns
            Layout.fillWidth: true
            title: "Hypridle"
            icon: "pixel-timer"

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font.family: Constants.fontFamily
                font.pixelSize: Constants.sizeSm
                color: Tokens.textMuted
                text: "Set how long the laptop must be idle before the lock screen, display-off action, and suspend action run. Controls only activate when Veyra can identify the matching listener in your existing hypridle.conf."
            }

            SettingSpinBox {
                label: "Lock Screen After"
                description: "Idle time before your configured lock action runs"
                from: 1
                to: 120
                stepSize: 1
                suffix: " min"
                value: root.hypridleLockMinutes
                defaultValue: 5
                enabled: root.hypridleHasLock && !root.hypridleBusy
                onMoved: (val) => root.hypridleLockMinutes = Math.round(val)
            }

            SettingSpinBox {
                label: "Turn Display Off After"
                description: "Idle time before your configured DPMS-off action runs"
                from: 1
                to: 180
                stepSize: 1
                suffix: " min"
                value: root.hypridleScreenOffMinutes
                defaultValue: 10
                enabled: root.hypridleHasScreenOff && !root.hypridleBusy
                onMoved: (val) => root.hypridleScreenOffMinutes = Math.round(val)
            }

            SettingSpinBox {
                label: "Suspend After"
                description: "Idle time before your configured suspend action runs"
                from: 1
                to: 480
                stepSize: 1
                suffix: " min"
                value: root.hypridleSuspendMinutes
                defaultValue: 30
                enabled: root.hypridleHasSuspend && !root.hypridleBusy
                onMoved: (val) => root.hypridleSuspendMinutes = Math.round(val)
            }

            SettingToggle {
                label: "Auto-Dim Screen Before Lock"
                description: "Dim the display brightness while idle before locking, then restore it on activity"
                checked: root.hypridleAutoDimEnabled
                enabled: root.hypridleAutoDimSupported && !root.hypridleBusy
                onToggled: (val) => root.hypridleAutoDimEnabled = val
            }

            SettingSpinBox {
                visible: root.hypridleAutoDimEnabled
                label: "Dim Screen After"
                description: "Idle time before dimming the backlight to 15%"
                from: 1
                to: 60
                stepSize: 1
                suffix: " min"
                value: root.hypridleDimMinutes
                defaultValue: 3
                enabled: root.hypridleAutoDimSupported && root.hypridleAutoDimEnabled && !root.hypridleBusy
                onMoved: (val) => root.hypridleDimMinutes = Math.round(val)
            }

            SettingToggle {
                label: "Only Auto-Suspend on Battery"
                description: "Skip automatic system suspend while plugged into AC power"
                checked: root.hypridleSuspendBatteryOnly
                enabled: root.hypridleBatterySuspendSupported && !root.hypridleBusy
                onToggled: (val) => root.hypridleSuspendBatteryOnly = val
            }

            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                font.family: Constants.fontFamily
                font.pixelSize: Constants.sizeSm
                color: Tokens.textMuted
                text: root.hypridleStatus
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraButton {
                    Layout.fillWidth: true
                    variant: "primary"
                    text: root.hypridleBusy ? "Applying…" : "Apply & Restart Hypridle"
                    enabled: !root.hypridleBusy && (root.hypridleHasLock || root.hypridleHasScreenOff || root.hypridleHasSuspend)
                    onClicked: root.applyHypridleConfig()
                }

                VeyraButton {
                    text: "Rescan"
                    enabled: !root.hypridleBusy && !hypridleStatusProcess.running && !hypridleApplyProcess.running
                    onClicked: root.loadHypridleConfig()
                }
            }

            Process {
                id: hypridleStatusProcess
                command: ["python3", Quickshell.shellDir + "/Scripts/system/hypridle_settings.py", "status"]

                stdout: SplitParser {
                    onRead: (data) => root.handleHypridleResponse(data)
                }
                stderr: SplitParser {
                    onRead: (data) => root.hypridleStatus = data.trim()
                }
                onExited: function(exitCode, exitStatus) {
                    if (exitCode !== 0 && !root.hypridleReceivedResponse)
                        root.hypridleStatus = "Hypridle inspection failed (exit " + exitCode + "). Check the Quickshell log.";
                }
            }

            Process {
                id: hypridleApplyProcess
                command: []

                stdout: SplitParser {
                    onRead: (data) => root.handleHypridleResponse(data)
                }
                stderr: SplitParser {
                    onRead: (data) => root.hypridleStatus = data.trim()
                }
                onExited: function(exitCode, exitStatus) {
                    if (exitCode !== 0 && !root.hypridleReceivedResponse) {
                        root.hypridleBusy = false;
                        root.hypridleStatus = "Applying Hypridle settings failed (exit " + exitCode + "). Check the Quickshell log.";
                    }
                }
            }
        }
    }

    Loader {
        id: lockWallpaperDialogLoader

        visible: false
        active: false
        sourceComponent: Component {
            FileDialog {
                title: "Choose Lock Screen Wallpaper"
                fileMode: FileDialog.OpenFile
                nameFilters: ["Images (*.png *.jpg *.jpeg *.webp)"]
                onAccepted: {
                    let picked = selectedFile.toString();
                    if (picked.startsWith("file://"))
                        picked = decodeURIComponent(picked.slice(7));
                    SettingsService.lockScreenCustomWallpaper = picked;
                    Qt.callLater(() => { lockWallpaperDialogLoader.active = false; });
                }
                onRejected: Qt.callLater(() => { lockWallpaperDialogLoader.active = false; })
                Component.onCompleted: open()
            }
        }
    }

    Process {
        id: sddmSyncProc

        property string lastLine: ""

        stdout: SplitParser {
            onRead: (data) => {
                const line = String(data || "").trim();
                if (line !== "")
                    sddmSyncProc.lastLine = line;
            }
        }
        stderr: SplitParser {
            onRead: (data) => {
                const line = String(data || "").trim();
                if (line !== "")
                    sddmSyncProc.lastLine = line;
            }
        }
        onStarted: sddmSyncProc.lastLine = ""
        onExited: function(exitCode) {
            root.sddmSyncBusy = false;
            if (sddmSyncProc.lastLine !== "")
                root.sddmSyncStatus = sddmSyncProc.lastLine;
            else
                root.sddmSyncStatus = exitCode === 0 ? "Synced to SDDM." : ("SDDM sync failed (exit " + exitCode + ").");
        }
    }
}
