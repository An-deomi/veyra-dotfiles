import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core.Services
pragma Singleton

Singleton {
    id: root

    property var lines: []
    property bool hasLyrics: lines.length > 0
    property string currentLine: ""
    property string nextLine: ""
    property string _activeTrackKey: ""

    readonly property bool shouldTrack: SettingsService.lyricsEnabled && MprisService.isPlaying && MprisService.activePlayer !== null
    readonly property string _currentArtist: MprisService.activePlayer ? String(MprisService.activePlayer.trackArtist || "").trim() : ""
    readonly property string _currentTitle: MprisService.activePlayer ? String(MprisService.activePlayer.trackTitle || "").trim() : ""
    readonly property string computedTrackKey: (_currentTitle !== "") ? (_currentArtist + "||" + _currentTitle) : ""

    function _clear() {
        root.lines = [];
        root.currentLine = "";
        root.nextLine = "";
        root._activeTrackKey = "";
    }

    function _syncPosition() {
        if (!root.hasLyrics || !MprisService.activePlayer) {
            root.currentLine = "";
            root.nextLine = "";
            return;
        }
        const posMs = Math.max(0, Number(MprisService.activePlayer.position || 0) * 1000);
        const arr = root.lines;
        let lo = 0;
        let hi = arr.length - 1;
        let best = -1;
        while (lo <= hi) {
            const mid = (lo + hi) >> 1;
            if (arr[mid].ms <= posMs) {
                best = mid;
                lo = mid + 1;
            } else {
                hi = mid - 1;
            }
        }
        root.currentLine = best >= 0 ? String(arr[best].text || "") : "";
        root.nextLine = (best + 1 >= 0 && best + 1 < arr.length) ? String(arr[best + 1].text || "") : "";
    }

    function _refreshTrack() {
        if (!root.shouldTrack || root.computedTrackKey === "") {
            if (!SettingsService.lyricsEnabled || root.computedTrackKey === "")
                root._clear();
            return;
        }
        if (root.computedTrackKey === root._activeTrackKey)
            return;
        root._activeTrackKey = root.computedTrackKey;
        root.lines = [];
        root.currentLine = "";
        root.nextLine = "";
        fetchProc.running = false;
        fetchProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/music/fetch_lyrics.py",
            root._currentArtist,
            root._currentTitle
        ];
        fetchProc.running = true;
    }

    onComputedTrackKeyChanged: root._refreshTrack()
    onShouldTrackChanged: root._refreshTrack()

    Timer {
        id: syncTimer

        interval: 250
        repeat: true
        running: root.shouldTrack && root.hasLyrics
        triggeredOnStart: true
        onTriggered: root._syncPosition()
    }

    Process {
        id: fetchProc

        property string requestedKey: root._activeTrackKey

        stdout: StdioCollector {
            id: fetchOut
        }

        onRunningChanged: {
            if (running)
                requestedKey = root._activeTrackKey;
        }

        onExited: (code) => {
            if (code !== 0 || fetchProc.requestedKey !== root._activeTrackKey)
                return;
            try {
                const payload = JSON.parse((fetchOut.text || "").trim());
                if (payload && payload.synced && Array.isArray(payload.lines)) {
                    root.lines = payload.lines;
                    root._syncPosition();
                } else {
                    root.lines = [];
                    root.currentLine = "";
                    root.nextLine = "";
                }
            } catch (e) {
                root.lines = [];
                root.currentLine = "";
                root.nextLine = "";
            }
        }
    }
}
