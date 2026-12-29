import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.Core
import qs.Core.Services
pragma Singleton

QtObject {
    id: root

    property string currentWallpaper: ""
    property string currentWallpaperPath: ""
    property string currentImagePath: ""
    property var cachedWallpapers: []
    property string cachedWallpapersDir: ""
    property bool currentIsAnimated: false
    readonly property bool isCurrentVideo: isVideoFile(currentWallpaperPath || currentWallpaper)
    readonly property bool isCurrentAnimated: isCurrentVideo || currentIsAnimated
    readonly property bool ecoVisualsMax: SystemInfoService.ecoVisualsActive
        && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool onGamingWorkspace: Hyprland.focusedWorkspace !== null
        && Hyprland.focusedWorkspace.name === "gaming"
    readonly property bool videoPlaybackSuspended: !SettingsService.animatedWallpaperPlayback
        || DisplayProfileService.gameModeActive
        || ecoVisualsMax
        || onGamingWorkspace
        || HyprlandService.isTrueFullscreen
    property string _pendingVideoPath: ""
    property bool _pendingVideoInstant: false
    property string _delayedPlayVideoPath: ""
    property bool _videoPlayCancelled: false
    property string transitionType: HyprlandService.wpTransitionType
    property int transitionStep: HyprlandService.wpTransitionStep
    property string transitionPos: HyprlandService.wpTransitionPos
    property int transitionFps: HyprlandService.wpTransitionFps
    property int transitionAngle: HyprlandService.wpTransitionAngle
    property string resizeMode: HyprlandService.wpResizeMode
    property string cropGravity: HyprlandService.wpCropGravity
    property bool enableTransitions: HyprlandService.wpEnableTransitions
    property bool autoShuffle: HyprlandService.wpAutoShuffle
    property int shuffleInterval: HyprlandService.wpShuffleInterval
    property Process wallpaperApplyProc
    property Process wallpaperSaveProc
    property Process wallpaperLoader
    property Process randomWallpaperProc
    property Process videoThumbProc
    property Process videoPlayProc
    property Process videoStopProc
    property Process animatedProbeProc
    property string _probeTargetPath: ""
    property bool _probeInstant: false
    property Timer videoStartDelayTimer
    property Timer shuffleTimer

    function isVideoFile(path) {
        return /\.(mp4|webm)$/i.test(String(path || "").trim());
    }

    function wallpaperDirectory() {
        const dir = SettingsService.wallpaperDirectory;
        return dir && dir.length > 0 ? dir : (XdgPaths.picturesDir + "/Wallpapers");
    }

    function resolveWallpaperPath(name) {
        if (!name)
            return "";
        return name.startsWith("/") ? name : (wallpaperDirectory() + "/" + name);
    }

    function _requestVideoThumb(videoPath, instant) {
        _pendingVideoPath = videoPath;
        _pendingVideoInstant = Boolean(instant);
        videoThumbProc.running = false;
        videoThumbProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/video_wallpaper.py",
            "thumb",
            videoPath
        ];
        videoThumbProc.running = true;
    }

    function _applyVideoWithThumb(videoPath, thumbPath, instant) {
        if (!videoPath || currentWallpaperPath !== videoPath)
            return;
        currentImagePath = thumbPath || "";
        if (thumbPath) {
            if (instant)
                applyWallpaperInstant(thumbPath);
            else
                applyWallpaper(thumbPath);
        } else {
            console.warn("WallpaperManager: failed to generate thumbnail for", videoPath);
        }

        if (videoPlaybackSuspended) {
            stopVideoPlayback();
        } else if (instant) {
            videoStartDelayTimer.stop();
            startVideoPlayback(videoPath);
        } else {
            _delayedPlayVideoPath = videoPath;
            videoStartDelayTimer.restart();
        }
    }

    function startVideoPlayback(videoPath) {
        if (!videoPath || XdgPaths.safeTestMode)
            return;
        videoStartDelayTimer.stop();
        _delayedPlayVideoPath = "";
        _videoPlayCancelled = true;
        videoPlayProc.running = false;
        _videoPlayCancelled = false;
        videoPlayProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/video_wallpaper.py",
            "play",
            videoPath
        ];
        videoPlayProc.running = true;
    }

    function stopVideoPlayback() {
        videoStartDelayTimer.stop();
        _delayedPlayVideoPath = "";
        if (XdgPaths.safeTestMode)
            return;
        _videoPlayCancelled = true;
        videoPlayProc.running = false;
        videoStopProc.running = false;
        videoStopProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/video_wallpaper.py",
            "stop"
        ];
        videoStopProc.running = true;
    }

    function applyWallpaperWithSync(wallpaperName, rawPath, previewPath, isAnimated) {
        currentWallpaper = wallpaperName;
        currentWallpaperPath = rawPath;
        const saveTarget = (rawPath && rawPath !== (wallpaperDirectory() + "/" + wallpaperName))
            ? rawPath
            : wallpaperName;
        saveCurrentWallpaper(saveTarget);

        const useMpv = isVideoFile(rawPath) || Boolean(isAnimated) || /\.gif$/i.test(String(rawPath || "").trim());
        currentIsAnimated = useMpv;

        if (useMpv) {
            const candidatePreview = String(previewPath || "").trim();
            if (candidatePreview !== ""
                    && !isVideoFile(candidatePreview)
                    && candidatePreview.indexOf("/video-thumbs/") !== -1) {
                _pendingVideoPath = "";
                videoThumbProc.running = false;
                _applyVideoWithThumb(rawPath, candidatePreview, false);
            } else {
                _requestVideoThumb(rawPath, false);
            }
        } else {
            _pendingVideoPath = "";
            videoThumbProc.running = false;
            stopVideoPlayback();
            currentImagePath = rawPath;
            applyWallpaper(rawPath);
        }
    }

    function _probeWebpAnimated(fullPath, instant) {
        _probeTargetPath = fullPath;
        _probeInstant = Boolean(instant);
        animatedProbeProc.running = false;
        animatedProbeProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/video_wallpaper.py",
            "probe",
            fullPath
        ];
        animatedProbeProc.running = true;
    }

    function reapplyCurrentWallpaper() {
        let p = resolveWallpaperPath(currentWallpaperPath || currentWallpaper);
        if (!p)
            return;
        if (isVideoFile(p) || /\.gif$/i.test(p)) {
            currentIsAnimated = true;
            _requestVideoThumb(p, true);
        } else if (/\.webp$/i.test(p)) {
            _probeWebpAnimated(p, true);
        } else {
            currentIsAnimated = false;
            stopVideoPlayback();
            currentImagePath = p;
            applyWallpaperInstant(p);
        }
    }

    onVideoPlaybackSuspendedChanged: {
        if (!isCurrentAnimated || !currentWallpaperPath)
            return;
        if (videoPlaybackSuspended)
            stopVideoPlayback();
        else
            startVideoPlayback(currentWallpaperPath);
    }

    function _sanitizeResizeMode(mode) {
        const allowed = ["crop", "fit", "stretch", "no"];
        const value = String(mode || "");
        return allowed.indexOf(value) !== -1 ? value : "crop";
    }

    function _sanitizeCropGravity(grav) {
        const allowed = ["center", "top", "bottom", "left", "right", "top-left", "top-right", "bottom-left", "bottom-right"];
        const value = String(grav || "");
        return allowed.indexOf(value) !== -1 ? value : "center";
    }

    function _sanitizeTransitionType(t) {
        const allowed = ["none", "simple", "fade", "left", "right", "top", "bottom", "wipe", "wave", "grow", "center", "any", "outer", "random"];
        const value = String(t || "");
        return allowed.indexOf(value) !== -1 ? value : "grow";
    }

    function _sanitizeInt(value, fallback, minVal, maxVal) {
        const n = Math.round(Number(value));
        if (!isFinite(n))
            return fallback;
        return Math.max(minVal, Math.min(maxVal, n));
    }

    function applyWallpaperInstant(rawPath) {
        if (XdgPaths.safeTestMode) {
            console.info("Veyra safe test: skipped wallpaper changes.");
            return;
        }
        wallpaperApplyProc.running = false;
        let rMode = _sanitizeResizeMode(HyprlandService.wpResizeMode);
        let gravity = _sanitizeCropGravity(HyprlandService.wpCropGravity);
        let cmd = ["awww", "img", rawPath, "--resize", rMode];
        if (rMode === "crop")
            cmd.push("--crop-gravity", gravity);

        cmd.push("--transition-type", "none");
        wallpaperApplyProc.command = cmd;
        wallpaperApplyProc.startDetached();
    }

    function applyWallpaper(rawPath) {
        if (XdgPaths.safeTestMode) {
            console.info("Veyra safe test: skipped wallpaper changes.");
            return;
        }
        wallpaperApplyProc.running = false;
        let rMode = _sanitizeResizeMode(HyprlandService.wpResizeMode);
        let gravity = _sanitizeCropGravity(HyprlandService.wpCropGravity);
        let args = [rawPath, "--resize", rMode];
        if (rMode === "crop")
            args.push("--crop-gravity", gravity);

        if (enableTransitions) {
            let tType = _sanitizeTransitionType(transitionType);
            let tStep = String(_sanitizeInt(transitionStep, 120, 1, 255));
            let tFps = String(_sanitizeInt(transitionFps, 60, 1, 300));
            args.push("--transition-type", tType, "--transition-step", tStep, "--transition-fps", tFps);
            if (tType === "wipe" || tType === "wave")
                args.push("--transition-angle", String(_sanitizeInt(transitionAngle, 30, 0, 360)));

            if (transitionPos === "cursor") {
                wallpaperApplyProc.command = [
                    "sh", "-c",
                    'pos="$(hyprctl cursorpos 2>/dev/null | tr -d " ")"; '
                    + '[ -n "$pos" ] || pos=center; '
                    + 'if [ "$pos" = "center" ]; then exec awww img "$@" --transition-pos "$pos"; '
                    + 'else exec awww img "$@" --transition-pos "$pos" --invert-y; fi',
                    "sh"
                ].concat(args);
            } else {
                args.push("--transition-pos", String(transitionPos || "center"));
                wallpaperApplyProc.command = ["awww", "img"].concat(args);
            }
        } else {
            args.push("--transition-type", "none");
            wallpaperApplyProc.command = ["awww", "img"].concat(args);
        }
        wallpaperApplyProc.startDetached();
    }

    function saveCurrentWallpaper(wallName) {
        wallpaperSaveProc.running = false;
        wallpaperSaveProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/write_text.py",
            XdgPaths.cacheDir + "/current_wallpaper",
            "600"
        ];
        wallpaperSaveProc.running = true;
        wallpaperSaveProc.write(wallName + "\n");
    }

    function shuffle() {
        randomWallpaperProc.running = false;
        randomWallpaperProc.running = true;
    }

    Component.onCompleted: {
        wallpaperLoader.running = true;
    }

    shuffleTimer: Timer {
        interval: root.shuffleInterval * 60000
        running: root.autoShuffle
        repeat: true
        onTriggered: root.shuffle()
    }

    wallpaperApplyProc: Process {
    }

    wallpaperSaveProc: Process {
        stdinEnabled: true
    }

    randomWallpaperProc: Process {
        command: ["python3", Quickshell.shellDir + "/Scripts/system/video_wallpaper.py", "random", root.wallpaperDirectory()]
        onExited: function(exitCode) {
            if (exitCode !== 0)
                return;
            try {
                const item = JSON.parse((randomWallOutput.text || "").trim());
                if (item && item.rawPath)
                    root.applyWallpaperWithSync(String(item.name || ""), String(item.rawPath), String(item.previewPath || ""), Boolean(item.isAnimated));
            } catch (e) {
            }
        }

        stdout: StdioCollector {
            id: randomWallOutput
        }

    }

    videoThumbProc: Process {
        onExited: function(exitCode) {
            const target = root._pendingVideoPath;
            const instant = root._pendingVideoInstant;
            root._pendingVideoPath = "";
            if (!target)
                return;
            let thumbPath = "";
            if (exitCode === 0) {
                try {
                    const parsed = JSON.parse((videoThumbOutput.text || "").trim());
                    if (parsed && parsed.ok && parsed.thumbPath)
                        thumbPath = String(parsed.thumbPath);
                } catch (e) {
                }
            }
            root._applyVideoWithThumb(target, thumbPath, instant);
        }

        stdout: StdioCollector {
            id: videoThumbOutput
        }
    }

    videoPlayProc: Process {
        onExited: function(exitCode) {
            if (exitCode === 0 || root._videoPlayCancelled || !root.isCurrentAnimated || root.videoPlaybackSuspended)
                return;
            let msg = "";
            try {
                const parsed = JSON.parse((videoPlayOutput.text || "").trim());
                if (parsed && parsed.error)
                    msg = String(parsed.error);
            } catch (e) {
            }
            if (!msg)
                msg = (videoPlayError.text || "").trim() || ("mpvpaper exited with code " + String(exitCode));
            IslandEventService.showEvent("wallpaper", "Video Wallpaper", msg, "warning", -1, 4500);
        }

        stdout: StdioCollector {
            id: videoPlayOutput
        }

        stderr: StdioCollector {
            id: videoPlayError
        }
    }

    videoStopProc: Process {
    }

    animatedProbeProc: Process {
        onExited: function(exitCode) {
            const target = root._probeTargetPath;
            const instant = root._probeInstant;
            root._probeTargetPath = "";
            if (!target || root.currentWallpaperPath !== target)
                return;
            let animated = false;
            if (exitCode === 0) {
                try {
                    const parsed = JSON.parse((animatedProbeOutput.text || "").trim());
                    animated = Boolean(parsed && parsed.isAnimated);
                } catch (e) {
                }
            }
            root.currentIsAnimated = animated;
            if (animated) {
                root._requestVideoThumb(target, instant);
            } else {
                root.stopVideoPlayback();
                root.currentImagePath = target;
                if (instant)
                    root.applyWallpaperInstant(target);
            }
        }

        stdout: StdioCollector {
            id: animatedProbeOutput
        }
    }

    videoStartDelayTimer: Timer {
        interval: 450
        repeat: false
        onTriggered: {
            const target = root._delayedPlayVideoPath;
            root._delayedPlayVideoPath = "";
            if (target && root.currentWallpaperPath === target && root.isCurrentAnimated && !root.videoPlaybackSuspended)
                root.startVideoPlayback(target);
        }
    }

    wallpaperLoader: Process {
        command: ["cat", XdgPaths.cacheDir + "/current_wallpaper"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                let name = wallpaperLoaderOutput.text.trim();
                if (name) {
                    const fullPath = root.resolveWallpaperPath(name);
                    root.currentWallpaper = name;
                    root.currentWallpaperPath = fullPath;
                    if (root.isVideoFile(fullPath) || /\.gif$/i.test(fullPath)) {
                        root.currentIsAnimated = true;
                        root._requestVideoThumb(fullPath, true);
                    } else if (/\.webp$/i.test(fullPath)) {
                        root._probeWebpAnimated(fullPath, false);
                    } else {
                        root.currentIsAnimated = false;
                        root.currentImagePath = fullPath;
                    }
                }
            }
        }

        stdout: StdioCollector {
            id: wallpaperLoaderOutput
        }

    }

}
