import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core

// Shared JSON persistence, schema-version guard, corrupt-file backup,
// and restart-after-write IPC coordinator for SettingsService.
Item {
    id: storage

    property bool settingsLoaded: false
    // Bumped whenever the meaning of a stored key changes. A file written by a
    // newer build is never overwritten with this build's defaults, and a file
    // that failed to parse is never rewritten either, so a bad or future file
    // cannot silently reset every setting.
    readonly property int supportedPrefsVersion: 1
    property bool settingsWriteBlocked: false
    property string settingsLoadIssue: ""
    property bool settingsBlockWarned: false
    // Tracks whether the settings loader completed process exit and stdout stream.
    property bool settingsLoadDataReceived: false
    property bool _settingsLoadExited: false
    property bool _settingsLoadStreamDone: false
    property int _settingsLoadExitCode: -1
    // Super+R waits for the latest successful settings write before restarting Quickshell.
    property bool settingsRestartAfterWrite: false
    property bool settingsRestartWriteStarted: false
    property bool restartBlocked: false
    property bool _reloadingFromDisk: false
    readonly property bool isSettingsLoading: settingsLoader.running

    signal collectPayload(var data)
    signal applyPayload(var prefs)
    signal loadFallback()
    signal loadFinished()

    function saveSettings() {
        if (storage._reloadingFromDisk)
            return;
        if (settingsWriteBlocked) {
            if (!settingsBlockWarned) {
                settingsBlockWarned = true;
                console.warn("Veyra: settings are read-only this session (" + settingsLoadIssue + "); changes are not written to disk.");
            }
            return;
        }
        saveTimer.restart();
    }

    function load() {
        if (!settingsLoaded && !isSettingsLoading) {
            storage._settingsLoadExited = false;
            storage._settingsLoadStreamDone = false;
            storage._settingsLoadExitCode = -1;
            storage.settingsLoadDataReceived = false;
            settingsLoader.running = true;
        }
    }

    function reloadFromDisk() {
        if (settingsLoader.running || settingsSaver.running || saveTimer.running)
            return;
        storage._reloadingFromDisk = true;
        storage._settingsLoadExited = false;
        storage._settingsLoadStreamDone = false;
        storage._settingsLoadExitCode = -1;
        storage.settingsLoadDataReceived = false;
        settingsLoader.running = true;
    }

    function finishSettingsLoad() {
        if (!storage._settingsLoadExited || !storage._settingsLoadStreamDone)
            return;

        const exitCode = storage._settingsLoadExitCode;
        const rawText = (settingsLoaderStdout.text || "").trim();

        if (exitCode !== 0 || rawText === "") {
            if (exitCode === 0)
                console.warn("Veyra: settings file was empty; keeping it untouched and using defaults.");
            else
                console.warn("Veyra: settings file could not be read; keeping it untouched and using defaults (exit " + exitCode + ").");

            // Never overwrite the preferences file after a failed read:
            // a transient error must not erase the user's settings.
            storage.loadFallback();
            storage._reloadingFromDisk = false;
            storage.settingsLoaded = true;
            storage.loadFinished();
            return;
        }

        storage.settingsLoadDataReceived = true;
        try {
            let prefs = JSON.parse(rawText);
            let storedVersion = Number(prefs.schemaVersion);
            if (Number.isFinite(storedVersion) && storedVersion > storage.supportedPrefsVersion) {
                storage.settingsWriteBlocked = true;
                storage.settingsLoadIssue = "file uses schema v" + storedVersion + ", newer than v" + storage.supportedPrefsVersion;
                console.warn("Veyra: " + storage.settingsLoadIssue + "; keeping it untouched.");
            }
            storage.applyPayload(prefs);
        } catch (e) {
            console.error("Error loading settings: " + e);
            // Preserve the corrupt file for manual recovery and
            // leave defaults in memory; do not overwrite it.
            storage.settingsWriteBlocked = true;
            storage.settingsLoadIssue = "file could not be parsed";
            saveTimer.stop();
            corruptSettingsBackupProc.running = true;
            storage.loadFallback();
        }
        storage._reloadingFromDisk = false;
        storage.settingsLoaded = true;
        storage.loadFinished();
    }

    Timer {
        id: saveTimer

        interval: 100
        repeat: false
        onTriggered: {
            // A save requested before the file finished loading must not write
            // defaults over a file we could not read or one from a newer build.
            if (storage.settingsWriteBlocked) {
                if (!storage.settingsBlockWarned) {
                    storage.settingsBlockWarned = true;
                    console.warn("Veyra: settings are read-only this session (" + storage.settingsLoadIssue + "); changes are not written to disk.");
                }
                return;
            }
            // Wait for an in-flight atomic writer instead of killing it.
            if (settingsSaver.running) {
                saveTimer.restart();
                return;
            }
            storage.settingsRestartWriteStarted = storage.settingsRestartAfterWrite;
            let data = {
                "schemaVersion": storage.supportedPrefsVersion
            };
            storage.collectPayload(data);
            settingsSaver.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/system/write_text.py",
                XdgPaths.stateDir + "/settings_prefs.json",
                "600"
            ];
            settingsSaver.running = true;
            settingsSaver.write(JSON.stringify(data) + "\n");
        }
    }

    IpcHandler {
        target: "veyraSettingsRestart"

        function restart() {
            if (storage.restartBlocked) {
                console.warn("Veyra restart canceled: screen is locked.");
                return;
            }
            if (!storage.settingsLoaded) {
                console.error("Veyra restart canceled: settings have not finished loading.");
                return;
            }
            storage.settingsRestartAfterWrite = true;
            storage.settingsRestartWriteStarted = false;
            saveTimer.stop();
            saveTimer.restart();
        }
    }

    Process {
        id: settingsLoader

        command: ["bash", "-c", XdgPaths.migrateCatSnippet, "veyra-settings-loader", XdgPaths.stateDir + "/settings_prefs.json", XdgPaths.cacheDir + "/settings_prefs.json"]
        onExited: function(exitCode) {
            storage._settingsLoadExitCode = exitCode;
            storage._settingsLoadExited = true;
            storage.finishSettingsLoad();
        }

        stdout: StdioCollector {
            id: settingsLoaderStdout
            onStreamFinished: {
                storage._settingsLoadStreamDone = true;
                storage.finishSettingsLoad();
            }
        }
    }

    Process {
        id: corruptSettingsBackupProc

        command: [
            "bash",
            "-c",
            "f=\"$1\"; b=\"\"; if [ -e \"$f\" ]; then b=\"$f.bak-$(date +%Y%m%d-%H%M%S)\"; mv -- \"$f\" \"$b\" || exit 0; fi; if [ -n \"$b\" ]; then notify-send -u critical -a Veyra 'Veyra: settings could not be read' \"Kept as $(basename \"$b\") — defaults are in use this session.\" >/dev/null 2>&1 || true; fi",
            "veyra-settings-backup",
            XdgPaths.stateDir + "/settings_prefs.json"
        ]
    }

    Process {
        id: standaloneSyncProc

        command: ["qs", "-p", Quickshell.shellDir, "ipc", "call", "veyraSync", "reloadSettings"]
    }

    Process {
        id: settingsSaver

        stdinEnabled: true
        onExited: (exitCode) => {
            if (exitCode === 0 && XdgPaths.standaloneWindowMode && !saveTimer.running)
                standaloneSyncProc.startDetached();
            if (!storage.settingsRestartAfterWrite || !storage.settingsRestartWriteStarted)
                return;
            storage.settingsRestartWriteStarted = false;
            if (exitCode !== 0) {
                storage.settingsRestartAfterWrite = false;
                console.error("Veyra restart canceled: settings writer failed with exit code " + exitCode);
                return;
            }
            // A newer save may have been queued while this write was running.
            // Let that timer write the newest snapshot before restarting.
            if (saveTimer.running)
                return;

            storage.settingsRestartAfterWrite = false;
            settingsRestartProc.startDetached();
        }
    }

    // Detached so the restart command survives the current Quickshell instance.
    // Scope the kill to this config path so other Quickshell instances are untouched.
    Process {
        id: settingsRestartProc

        command: ["bash", "-c", "sleep 0.25; qs kill -p \"$1\" >/dev/null 2>&1 || true; exec qs -p \"$1\"", "veyra-restart", Quickshell.shellDir]
    }
}
