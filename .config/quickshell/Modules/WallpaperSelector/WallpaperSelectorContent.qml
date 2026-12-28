import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.WallpaperSelector.Components

Item {
    id: root

    property var widget: null
    property string searchText: ""
    property alias initialFocusItem: searchField
    property int visibleCards: 3
    readonly property int cardItemWidth: 260
    readonly property int cardItemHeight: 164
    readonly property int carouselHeight: 206
    readonly property int searchBarHeight: 38
    readonly property int footerHeight: 42
    readonly property int cardSpacing: 22
    readonly property int layoutSpacing: 12

    property var favoriteNames: []
    property var favoriteEntries: []
    property var allWallpapers: []
    property bool favoritesOnly: false
    property bool animatedOnly: false
    readonly property int animatedCount: {
        let count = 0;
        const list = root.allWallpapers || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].isAnimated)
                count += 1;
        }
        return count;
    }
    property bool vibesMode: false
    property var vibesList: AppState.vibeList || []
    property bool saveVibeDialogOpen: false
    property bool _destroyed: false
    property bool viewportSettled: false
    property string _warmAttemptedSignature: ""
    property string _warmRunningDir: ""
    property string _warmStdoutText: ""
    property bool _warmStdoutDone: false
    property bool _warmExited: false
    property int _warmExitCode: -1
    property string _scanStdoutText: ""
    property bool _scanStdoutDone: false
    property bool _scanExited: false
    property int _scanExitCode: -1
    readonly property string favoritesPath: XdgPaths.stateDir + "/wallpaper_favorites.json"

    function isFavorite(name) {
        return root.favoriteNames.indexOf(name) !== -1;
    }

    function rebuildFavoriteEntries() {
        const entries = [];
        for (let i = 0; i < filteredModel.count; i++) {
            const item = filteredModel.get(i);
            if (item && root.isFavorite(item.name))
                entries.push({ index: i, name: item.name });
        }
        root.favoriteEntries = entries;
    }

    function saveFavorites(list) {
        if (XdgPaths.safeTestMode || favSaveProc.running)
            return;
        favSaveProc.stdinEnabled = true;
        favSaveProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/write_text.py",
            root.favoritesPath,
            "600"
        ];
        favSaveProc.running = true;
        favSaveProc.write(JSON.stringify(list) + "\n");
        favSaveProc.stdinEnabled = false;
    }

    function toggleFavorite(name) {
        if (!name)
            return;
        const next = root.favoriteNames.slice();
        const idx = next.indexOf(name);
        if (idx !== -1) {
            next.splice(idx, 1);
        } else {
            next.push(name);
            SettingsService.playUiSound("fav-heart");
        }
        root.favoriteNames = next;
        root.saveFavorites(next);
        if (root.favoritesOnly)
            root.filterWallpapers(searchField.text);
        else
            root.rebuildFavoriteEntries();
    }

    function toggleMatugenPolarity() {
        const targetDark = !Theme.isDark;
        if (Theme.wallpaperColors && Theme.wallpaperColors.dark && Theme.wallpaperColors.light) {
            Theme.generateFromWallpaper = true;
            Theme.applyWallpaperTheme(targetDark);
        } else if (WallpaperManager.currentImagePath !== "") {
            Theme.generateFromWallpaper = true;
            Theme.generateTheme(WallpaperManager.currentImagePath);
        } else if (Theme.themes && Theme.themes.length > 0) {
            Theme.applyScheme(targetDark ? Theme.themes[0].dark : Theme.themes[0].light);
        }
    }

    function shuffleRandom() {
        if (filteredModel.count === 0)
            return;
        let randIdx = Math.floor(Math.random() * filteredModel.count);
        if (filteredModel.count > 1 && randIdx === wallView.currentIndex)
            randIdx = (randIdx + 1 + Math.floor(Math.random() * (filteredModel.count - 1))) % filteredModel.count;
        root.selectIndex(randIdx);
        const wall = filteredModel.get(randIdx);
        if (wall && wall.rawPath)
            WallpaperManager.applyWallpaperWithSync(wall.name, wall.rawPath, wall.previewPath || "", Boolean(wall.isAnimated));
    }

    function centeredContentX(index) {
        if (filteredModel.count === 0 || index < 0)
            return wallView.originX;
        const clamped = Math.max(0, Math.min(index, filteredModel.count - 1));
        const step = root.cardItemWidth + root.cardSpacing;
        return wallView.originX + (clamped * step);
    }

    function snapToCurrent() {
        scrollAnim.stop();
        if (wallView.currentIndex >= 0 && filteredModel.count > 0)
            wallView.contentX = root.centeredContentX(wallView.currentIndex);
        else
            wallView.contentX = wallView.originX;
    }

    function ensureVisible(index) {
        if (index < 0 || index >= filteredModel.count)
            return;

        const targetX = root.centeredContentX(index);
        if (Math.abs(targetX - wallView.contentX) > 1) {
            scrollAnim.stop();
            scrollAnim.from = wallView.contentX;
            scrollAnim.to = targetX;
            scrollAnim.start();
        }
    }

    function selectIndex(idx) {
        if (filteredModel.count === 0)
            return;

        const newIdx = Math.max(0, Math.min(idx, filteredModel.count - 1));
        wallView.currentIndex = newIdx;
        root.ensureVisible(newIdx);
    }

    function handleKey(event) {
        if (event.key === Qt.Key_Escape) {
            if (root.widget && root.widget.close !== undefined)
                root.widget.close();
            else if (root.widget && root.widget.isOpen !== undefined)
                root.widget.isOpen = false;
            else
                AppState.closeWidget("wallpaper");
            event.accepted = true;
            return;
        }
        if (root.vibesMode)
            return;
        const hasShift = Boolean(event.modifiers & Qt.ShiftModifier);
        if (hasShift && (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Home || event.key === Qt.Key_End))
            return;

        if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
            if (filteredModel.count > 0)
                root.selectIndex((wallView.currentIndex + 1) % filteredModel.count);
            event.accepted = true;
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
            if (filteredModel.count > 0)
                root.selectIndex((wallView.currentIndex - 1 + filteredModel.count) % filteredModel.count);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down || event.key === Qt.Key_PageDown) {
            root.selectIndex(wallView.currentIndex + 3);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_PageUp) {
            root.selectIndex(wallView.currentIndex - 3);
            event.accepted = true;
        } else if (event.key === Qt.Key_Home) {
            root.selectIndex(0);
            event.accepted = true;
        } else if (event.key === Qt.Key_End) {
            root.selectIndex(filteredModel.count - 1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const idx = wallView.currentIndex >= 0 ? wallView.currentIndex : 0;
            if (filteredModel.count > idx) {
                const wall = filteredModel.get(idx);
                setWallpaper(wall.rawPath, wall.previewPath || "", Boolean(wall.isAnimated));
                event.accepted = true;
            }
        }
    }

    function filterWallpapers(query) {
        scrollAnim.stop();
        root.viewportSettled = false;
        filteredModel.clear();
        const q = (query || "").toLowerCase().trim();
        const source = root.allWallpapers || [];
        const matches = [];
        for (let i = 0; i < source.length; i++) {
            const wall = source[i];
            if (!wall)
                continue;
            if (root.favoritesOnly && !root.isFavorite(wall.name))
                continue;
            if (root.animatedOnly && !wall.isAnimated)
                continue;
            if (q === "" || wall.name.toLowerCase().includes(q))
                matches.push(wall);
        }

        if (q !== "") {
            matches.sort(function(a, b) {
                const al = a.name.toLowerCase();
                const bl = b.name.toLowerCase();
                const ap = al.startsWith(q) ? 0 : 1;
                const bp = bl.startsWith(q) ? 0 : 1;
                if (ap !== bp)
                    return ap - bp;
                return al.localeCompare(bl);
            });
        }

        for (let m = 0; m < matches.length; m++) {
            const item = matches[m];
            filteredModel.append({
                "name": String(item.name || ""),
                "rawPath": String(item.rawPath || ""),
                "previewPath": String(item.previewPath || ""),
                "filePath": String(item.filePath || ""),
                "cardThumbPath": String(item.cardThumbPath || ""),
                "thumbFilePath": String(item.thumbFilePath || ""),
                "isVideo": Boolean(item.isVideo),
                "videoExt": String(item.videoExt || ""),
                "isAnimated": Boolean(item.isAnimated),
                "mediaBadge": String(item.mediaBadge || "")
            });
        }

        let targetIdx = filteredModel.count > 0 ? 0 : -1;
        if (q === "" && WallpaperManager.currentWallpaper) {
            for (let j = 0; j < filteredModel.count; j++) {
                if (filteredModel.get(j).name === WallpaperManager.currentWallpaper) {
                    targetIdx = j;
                    break;
                }
            }
        }
        wallView.currentIndex = targetIdx;
        root.snapToCurrent();
        root.rebuildFavoriteEntries();
        Qt.callLater(() => {
            if (root._destroyed)
                return;
            if (scrollAnim && !scrollAnim.running)
                root.snapToCurrent();
            root.viewportSettled = true;
        });
    }

    function _startWallpaperScan() {
        scanGraceTimer.stop();
        root._scanStdoutText = "";
        root._scanStdoutDone = false;
        root._scanExited = false;
        root._scanExitCode = -1;
        loadWallpapersProc.running = false;
        loadWallpapersProc.running = true;
    }

    function _tryFinishWallpaperScan() {
        if (!root.visible || !root._scanExited || !root._scanStdoutDone)
            return false;
        scanGraceTimer.stop();
        const exitCode = root._scanExitCode;
        const rawText = root._scanStdoutText;
        root._scanExited = false;
        root._scanStdoutDone = false;
        if (exitCode !== 0)
            return true;

        const entries = [];
        try {
            const parsed = JSON.parse((rawText || "").trim());
            if (Array.isArray(parsed)) {
                for (let i = 0; i < parsed.length; i++) {
                    const item = parsed[i];
                    if (!item || !item.rawPath)
                        continue;
                    entries.push({
                        "name": String(item.name || ""),
                        "rawPath": String(item.rawPath || ""),
                        "previewPath": String(item.previewPath || ""),
                        "filePath": String(item.filePath || ""),
                        "cardThumbPath": String(item.cardThumbPath || ""),
                        "thumbFilePath": String(item.thumbFilePath || ""),
                        "isVideo": Boolean(item.isVideo),
                        "videoExt": String(item.videoExt || ""),
                        "isAnimated": Boolean(item.isAnimated),
                        "mediaBadge": String(item.mediaBadge || "")
                    });
                }
            }
        } catch (e) {
            return true;
        }

        WallpaperManager.cachedWallpapersDir = SettingsService.wallpaperDirectory;
        WallpaperManager.cachedWallpapers = entries;

        const missingPaths = [];
        for (let m = 0; m < entries.length; m++) {
            if (entries[m].cardThumbPath === "")
                missingPaths.push(entries[m].rawPath);
        }

        const prev = root.allWallpapers || [];
        let changed = (entries.length !== prev.length);
        if (!changed) {
            for (let k = 0; k < entries.length; k++) {
                if (entries[k].rawPath !== prev[k].rawPath
                        || entries[k].filePath !== prev[k].filePath
                        || entries[k].thumbFilePath !== prev[k].thumbFilePath
                        || entries[k].isAnimated !== prev[k].isAnimated) {
                    changed = true;
                    break;
                }
            }
        }
        if (changed || prev.length === 0) {
            root.allWallpapers = entries;
            root.filterWallpapers(searchField.text);
        }

        if (missingPaths.length === 0) {
            root._warmAttemptedSignature = "";
        } else {
            const missingSignature = SettingsService.wallpaperDirectory + "\n" + missingPaths.join("\n");
            if (!warmThumbsProc.running && root._warmAttemptedSignature !== missingSignature)
                root._startWarmThumbs(SettingsService.wallpaperDirectory, missingSignature);
        }
        return true;
    }

    function _startWarmThumbs(dir, signature) {
        warmGraceTimer.stop();
        root._warmAttemptedSignature = signature;
        root._warmRunningDir = dir;
        root._warmStdoutText = "";
        root._warmStdoutDone = false;
        root._warmExited = false;
        root._warmExitCode = -1;
        warmThumbsProc.running = false;
        warmThumbsProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/video_wallpaper.py",
            "warm-thumbs",
            dir
        ];
        warmThumbsProc.running = true;
    }

    function _tryFinishWarmThumbs() {
        if (!root.visible || !root._warmExited || !root._warmStdoutDone)
            return false;
        warmGraceTimer.stop();
        const exitCode = root._warmExitCode;
        const rawText = root._warmStdoutText;
        const finishedDir = root._warmRunningDir;
        root._warmExited = false;
        root._warmStdoutDone = false;
        root._warmRunningDir = "";
        if (exitCode !== 0 || finishedDir !== SettingsService.wallpaperDirectory)
            return true;
        try {
            const summary = JSON.parse((rawText || "").trim());
            if (summary && Number(summary.generated || 0) > 0)
                root._startWallpaperScan();
        } catch (e) {
        }
        return true;
    }

    function cancelPendingScans() {
        scanGraceTimer.stop();
        warmGraceTimer.stop();
        searchDebounceTimer.stop();
        loadWallpapersProc.running = false;
        warmThumbsProc.running = false;
        root._scanExited = false;
        root._scanStdoutDone = false;
        root._warmExited = false;
        root._warmStdoutDone = false;
        root._warmRunningDir = "";
    }

    function setWallpaper(targetPath, previewPath, isAnimated) {
        if (!targetPath)
            return;

        const parts = targetPath.split('/');
        const wallName = parts[parts.length - 1];
        WallpaperManager.applyWallpaperWithSync(wallName, targetPath, previewPath || "", Boolean(isAnimated));
        if (root.widget && root.widget.close !== undefined)
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
        else
            AppState.closeWidget("wallpaper");
    }

    function _focusCurrentWallpaperInModel() {
        let targetIdx = filteredModel.count > 0 ? 0 : -1;
        if (WallpaperManager.currentWallpaper) {
            for (let j = 0; j < filteredModel.count; j++) {
                if (filteredModel.get(j).name === WallpaperManager.currentWallpaper) {
                    targetIdx = j;
                    break;
                }
            }
        }
        wallView.currentIndex = targetIdx;
        root.snapToCurrent();
        root.viewportSettled = true;
    }

    function resetWallpaperSelector() {
        scrollAnim.stop();
        searchDebounceTimer.stop();
        root.vibesMode = false;
        const hadQuery = searchField.text !== "";
        const dir = SettingsService.wallpaperDirectory;
        const hasCachedDir = WallpaperManager.cachedWallpapersDir === dir
            && WallpaperManager.cachedWallpapers
            && WallpaperManager.cachedWallpapers.length > 0;
        if (hadQuery) {
            if (hasCachedDir)
                root.allWallpapers = WallpaperManager.cachedWallpapers;
            searchField.text = "";
        } else if (!root.favoritesOnly
                && !root.animatedOnly
                && hasCachedDir
                && root.allWallpapers === WallpaperManager.cachedWallpapers
                && filteredModel.count === root.allWallpapers.length) {
            root._focusCurrentWallpaperInModel();
        } else if (hasCachedDir) {
            root.allWallpapers = WallpaperManager.cachedWallpapers;
            root.filterWallpapers("");
        } else if (root.allWallpapers.length > 0) {
            root.filterWallpapers("");
        } else {
            wallView.contentX = wallView.originX;
        }

        root._startWallpaperScan();
        searchField.forceActiveFocus();
    }

    implicitWidth: 940
    implicitHeight: searchBarHeight + layoutSpacing + carouselHeight + layoutSpacing + footerHeight
    width: implicitWidth
    height: implicitHeight
    focus: true
    Keys.priority: Keys.BeforeItem
    Keys.onPressed: (event) => {
        return root.handleKey(event);
    }
    onVisibleChanged: {
        if (!visible)
            cancelPendingScans();
    }
    Component.onCompleted: {
        if (!root.widget)
            resetWallpaperSelector();
    }
    Component.onDestruction: {
        root._destroyed = true;
        cancelPendingScans();
    }

    FileView {
        id: favFile

        path: root.favoritesPath
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (Array.isArray(parsed)) {
                    root.favoriteNames = parsed;
                    if (root.favoritesOnly && root.allWallpapers.length > 0)
                        root.filterWallpapers(searchField.text);
                    else
                        root.rebuildFavoriteEntries();
                }
            } catch (e) {
            }
        }
    }

    function refreshVibes() {
        vibeListProc.running = false;
        vibeListProc.running = true;
    }

    function applyVibeCartridge(vibe) {
        if (!vibe)
            return;
        if (vibe.bg && vibe.fg && vibe.accent) {
            Theme.applyScheme({
                "name": String(vibe.name || "Vibe"),
                "bg": vibe.bg,
                "fg": vibe.fg,
                "accent": vibe.accent,
                "accentComplementary": vibe.accentComplementary || vibe.accent
            });
        }
        if (vibe.shader)
            SettingsService.hyprScreenShader = String(vibe.shader);
        if (vibe.cavaStyle)
            SettingsService.desktopCavaStyle = String(vibe.cavaStyle);
        if (vibe.wallpaper && String(vibe.wallpaper).trim() !== "") {
            const wpPath = String(vibe.wallpaper).trim();
            const parts = wpPath.split("/");
            WallpaperManager.applyWallpaperWithSync(parts[parts.length - 1] || vibe.name, wpPath);
        }
        SettingsService.playUiSound("fav-heart");
        IslandEventService.showEvent("vibe", "Vibe Cartridge", String(vibe.name || "Applied"), "sparkles", -1, 1800);
    }

    function saveCurrentVibe(name) {
        const clean = String(name || "").trim();
        if (clean === "" || XdgPaths.safeTestMode || vibeSaveProc.running)
            return;
        const payload = {
            "name": clean,
            "wallpaper": WallpaperManager.currentWallpaperPath || "",
            "bg": String(Theme.opaqueBg || "#111318"),
            "fg": String(Theme.fg || "#f0f2f4"),
            "accent": String(Theme.accent || "#7aa2f7"),
            "accentComplementary": String(Theme.accentComplementary || Theme.accent || "#9ece6a"),
            "shader": SettingsService.hyprScreenShader || "none",
            "cavaStyle": SettingsService.desktopCavaStyle || "wave",
            "pixelMode": SettingsService.pixelModeEnabled
        };
        vibeSaveProc.stdinEnabled = true;
        vibeSaveProc.command = ["python3", Quickshell.shellDir + "/Scripts/theme/vibe_manager.py", "save"];
        vibeSaveProc.running = true;
        vibeSaveProc.write(JSON.stringify(payload) + "\n");
        vibeSaveProc.stdinEnabled = false;
        root.saveVibeDialogOpen = false;
        vibeNameInput.text = "";
    }

    function deleteVibeCartridge(vibeId) {
        if (!vibeId || XdgPaths.safeTestMode)
            return;
        vibeDeleteProc.running = false;
        vibeDeleteProc.command = ["python3", Quickshell.shellDir + "/Scripts/theme/vibe_manager.py", "delete", String(vibeId)];
        vibeDeleteProc.running = true;
    }

    Process {
        id: favSaveProc
    }

    Process {
        id: vibeListProc

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/vibe_manager.py", "list"]
        stdout: StdioCollector {
            id: vibeListOut
        }
        onExited: (code) => {
            if (code !== 0)
                return;
            try {
                const parsed = JSON.parse((vibeListOut.text || "").trim());
                if (Array.isArray(parsed)) {
                    root.vibesList = parsed;
                    AppState.vibeList = parsed;
                }
            } catch (e) {
            }
        }
    }

    Process {
        id: vibeSaveProc

        onExited: (code) => {
            if (code === 0) {
                SettingsService.playUiSound("fav-heart");
                root.refreshVibes();
            }
        }
    }

    Process {
        id: vibeDeleteProc

        onExited: (code) => {
            if (code === 0)
                root.refreshVibes();
        }
    }

    Connections {
        target: SettingsService

        function onWallpaperDirectoryChanged() {
            warmGraceTimer.stop();
            root._warmAttemptedSignature = "";
            root._warmRunningDir = "";
            root._warmStdoutText = "";
            root._warmStdoutDone = false;
            root._warmExited = false;
            root._warmExitCode = -1;
            warmThumbsProc.running = false;
            root._startWallpaperScan();
        }
    }

    Timer {
        id: searchDebounceTimer

        interval: 45
        repeat: false
        onTriggered: root.filterWallpapers(searchField.text)
    }

    Timer {
        id: scanGraceTimer

        interval: 150
        repeat: false
        onTriggered: {
            if (root._scanExited && !root._scanStdoutDone) {
                root._scanStdoutText = loadWallpapersOut.text || "";
                root._scanStdoutDone = true;
                root._tryFinishWallpaperScan();
            }
        }
    }

    NumberAnimation {
        id: scrollAnim

        target: wallView
        property: "contentX"
        duration: Constants.animNormal
        easing.type: Easing.OutCubic
    }

    ListModel {
        id: filteredModel
    }

    Timer {
        id: warmGraceTimer

        interval: 150
        repeat: false
        onTriggered: {
            if (root._warmExited && !root._warmStdoutDone) {
                root._warmStdoutText = warmThumbsOut.text || "";
                root._warmStdoutDone = true;
                root._tryFinishWarmThumbs();
            }
        }
    }

    Process {
        id: warmThumbsProc

        onExited: function(exitCode) {
            root._warmExited = true;
            root._warmExitCode = exitCode;
            if (!root._tryFinishWarmThumbs())
                warmGraceTimer.restart();
        }

        stdout: StdioCollector {
            id: warmThumbsOut

            onStreamFinished: {
                root._warmStdoutText = text;
                root._warmStdoutDone = true;
                root._tryFinishWarmThumbs();
            }
        }
    }

    Process {
        id: loadWallpapersProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/video_wallpaper.py", "scan", SettingsService.wallpaperDirectory]
        onExited: function(exitCode) {
            root._scanExited = true;
            root._scanExitCode = exitCode;
            if (!root._tryFinishWallpaperScan())
                scanGraceTimer.restart();
        }

        stdout: StdioCollector {
            id: loadWallpapersOut

            onStreamFinished: {
                root._scanStdoutText = text;
                root._scanStdoutDone = true;
                root._tryFinishWallpaperScan();
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.layoutSpacing

        Item {
            id: topHeaderContainer

            Layout.fillWidth: true
            Layout.preferredHeight: root.searchBarHeight
            visible: !SettingsService.barConvexMode
        }

        // Horizontal Carousel Viewport
        Item {
            id: wallContainer

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.carouselHeight

            GhostEmptyState {
                anchors.centerIn: parent
                visible: !root.vibesMode && filteredModel.count === 0 && !loadWallpapersProc.running
                text: root.favoritesOnly
                    ? "No favorite wallpapers yet — tap ★ on a card"
                    : (root.animatedOnly
                        ? "No animated wallpapers found"
                        : (searchField.text === "" ? "No wallpapers in " + SettingsService.wallpaperDirectory : "No wallpapers found"))
                isAnimating: visible
            }

            ListView {
                id: wallView

                anchors.fill: parent
                orientation: ListView.Horizontal
                spacing: root.cardSpacing
                clip: true
                model: filteredModel
                cacheBuffer: root.cardItemWidth
                currentIndex: -1
                highlightFollowsCurrentItem: false
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick
                visible: !root.vibesMode && filteredModel.count > 0

                onWidthChanged: {
                    if (currentIndex >= 0 && !scrollAnim.running)
                        contentX = root.centeredContentX(currentIndex);
                }
                onOriginXChanged: {
                    if (currentIndex >= 0 && !scrollAnim.running && !moving && !dragging)
                        contentX = root.centeredContentX(currentIndex);
                }
                onContentWidthChanged: {
                    if (currentIndex >= 0 && !scrollAnim.running && !moving && !dragging)
                        contentX = root.centeredContentX(currentIndex);
                }

                header: Item {
                    width: Math.max(0, (wallView.width - root.cardItemWidth) / 2)
                    height: 1
                }

                footer: Item {
                    width: Math.max(0, (wallView.width - root.cardItemWidth) / 2)
                    height: 1
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        if (filteredModel.count === 0)
                            return;
                        const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                        if (delta < 0)
                            root.selectIndex(wallView.currentIndex + 1);
                        else if (delta > 0)
                            root.selectIndex(wallView.currentIndex - 1);
                        event.accepted = true;
                    }
                }

                delegate: WallpaperCardDelegate {
                    selectorRoot: root
                    targetView: wallView
                }

                ScrollBar.horizontal: ScrollBar {
                    policy: ScrollBar.AlwaysOff
                }
            }

            // Crisp Neo-Cartoon < / > Carousel Navigation Buttons
            Repeater {
                model: [
                    { isNext: false, icon: "pixel-chevron-left" },
                    { isNext: true, icon: "pixel-chevron-right" }
                ]

                delegate: Item {
                    id: navBtn

                    required property var modelData

                    visible: !root.vibesMode && filteredModel.count > 1
                    z: 20
                    width: 36
                    height: 39
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: modelData.isNext ? undefined : parent.left
                    anchors.right: modelData.isNext ? parent.right : undefined
                    anchors.leftMargin: modelData.isNext ? 0 : 4
                    anchors.rightMargin: modelData.isNext ? 4 : 0

                    Rectangle {
                        x: 0
                        y: Tokens.buttonShadowOffset
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: navMouse.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: navMouse.pressed
                            ? Tokens.surfaceAccentStrong
                            : (navMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0)
                        border.width: Tokens.outlineWidth
                        border.color: navMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong

                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: navBtn.modelData.icon
                            crisp: true
                            iconSize: 18
                            flat: true
                            iconColor: navMouse.containsMouse ? Tokens.accent : Tokens.textPrimary
                        }
                    }

                    MouseArea {
                        id: navMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (filteredModel.count === 0)
                                return;
                            const step = navBtn.modelData.isNext ? 1 : -1;
                            root.selectIndex((wallView.currentIndex + step + filteredModel.count) % filteredModel.count);
                        }
                    }
                }
            }

            // Vibe Cartridge Shelf (palette + wallpaper + shader + CAVA presets)
            ColumnLayout {
                id: vibesShelf

                anchors.fill: parent
                visible: root.vibesMode
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ThemedText {
                        text: "VIBE CARTRIDGES"
                        customSize: 10
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        font.letterSpacing: 1
                        color: Tokens.textMuted
                    }

                    Item { Layout.fillWidth: true }

                    VeyraTextField {
                        id: vibeNameInput

                        visible: root.saveVibeDialogOpen
                        Layout.preferredWidth: 180
                        implicitHeight: 28
                        placeholderText: "Cartridge name..."
                        onAccepted: root.saveCurrentVibe(text)
                    }

                    VeyraButton {
                        text: root.saveVibeDialogOpen ? "Save" : "+ Save Current Vibe"
                        variant: "primary"
                        implicitHeight: 28
                        onClicked: {
                            if (root.saveVibeDialogOpen) {
                                root.saveCurrentVibe(vibeNameInput.text);
                            } else {
                                root.saveVibeDialogOpen = true;
                                Qt.callLater(() => vibeNameInput.forceActiveFocus());
                            }
                        }
                    }

                    VeyraButton {
                        visible: root.saveVibeDialogOpen
                        text: "Cancel"
                        variant: "secondary"
                        implicitHeight: 28
                        onClicked: {
                            root.saveVibeDialogOpen = false;
                            vibeNameInput.text = "";
                        }
                    }
                }

                GridView {
                    id: vibesGrid

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.vibesList
                    cellWidth: Math.max(180, Math.floor(width / 3))
                    cellHeight: 82

                    delegate: Item {
                        required property var modelData

                        width: vibesGrid.cellWidth
                        height: vibesGrid.cellHeight

                        Item {
                            anchors.fill: parent
                            anchors.margins: 4

                            Rectangle {
                                x: 0
                                y: 3
                                width: parent.width
                                height: parent.height - 3
                                radius: Tokens.radiusMd
                                color: Tokens.hardShadowColor
                            }

                            Rectangle {
                                width: parent.width
                                height: parent.height - 3
                                radius: Tokens.radiusMd
                                color: vibeHover.hovered ? Tokens.surface2 : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: vibeHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle
                                clip: true

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    // 3-band color swatch header strip
                                    Row {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 16

                                        Rectangle {
                                            width: Math.floor(parent.width / 3)
                                            height: parent.height
                                            color: modelData.bg || Tokens.surface0
                                        }
                                        Rectangle {
                                            width: Math.floor(parent.width / 3)
                                            height: parent.height
                                            color: modelData.accent || Tokens.accent
                                        }
                                        Rectangle {
                                            width: parent.width - 2 * Math.floor(parent.width / 3)
                                            height: parent.height
                                            color: modelData.accentComplementary || Tokens.accentComplementary
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.leftMargin: 8
                                        Layout.rightMargin: 8
                                        spacing: 6

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 2

                                            ThemedText {
                                                Layout.fillWidth: true
                                                text: String(modelData.name || "Vibe")
                                                customSize: 12
                                                font.bold: true
                                                color: Tokens.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            ThemedText {
                                                Layout.fillWidth: true
                                                text: String(modelData.shader || "none").toUpperCase() + " · " + String(modelData.cavaStyle || "wave").toUpperCase()
                                                customSize: 9
                                                font.family: Tokens.displayFontFamily
                                                color: Tokens.accent
                                                elide: Text.ElideRight
                                            }
                                        }

                                        SvgIconButton {
                                            visible: !modelData.builtin
                                            icon: "pixel-trash"
                                            crisp: true
                                            flat: true
                                            iconSize: 13
                                            iconColor: Tokens.textMuted
                                            hoverColor: Tokens.danger
                                            onClicked: root.deleteVibeCartridge(modelData.id)
                                        }
                                    }
                                }

                                HoverHandler {
                                    id: vibeHover
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.rightMargin: modelData.builtin ? 0 : 28
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.applyVibeCartridge(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Footer Bar: Counter + Shiero Platformer Track + Enter Hint
        RowLayout {
            id: footerBar

            visible: !root.vibesMode

            z: 10
            Layout.fillWidth: true
            Layout.preferredHeight: root.footerHeight
            spacing: 10

            // X / N counter badge
            Rectangle {
                implicitWidth: counterLbl.implicitWidth + 18
                implicitHeight: 26
                radius: Tokens.radiusPill
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle
                Layout.alignment: Qt.AlignVCenter

                ThemedText {
                    id: counterLbl

                    anchors.centerIn: parent
                    text: filteredModel.count > 0
                        ? ((Math.max(0, wallView.currentIndex) + 1) + " / " + filteredModel.count)
                        : "0 / 0"
                    customSize: Constants.sizeXs + 2
                    font.bold: true
                    font.features: ({ "tnum": 1 })
                    color: Tokens.textPrimary
                }
            }

            ShieroPlatformTrack {
                id: shieroTrack

                Layout.fillWidth: true
                Layout.preferredHeight: root.footerHeight
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                Layout.alignment: Qt.AlignVCenter
                totalCount: filteredModel.count
                currentIndex: Math.max(0, wallView.currentIndex)
                favoriteEntries: root.favoriteEntries
                modelRef: filteredModel
                visible: filteredModel.count > 1
                onSeekRequested: (idx) => root.selectIndex(idx)
            }

            Item {
                Layout.fillWidth: true
                visible: filteredModel.count <= 1
            }

            // Enter keycap + "to apply" hint
            RowLayout {
                spacing: 6
                Layout.alignment: Qt.AlignVCenter

                Item {
                    implicitWidth: enterKeyLbl.implicitWidth + 16
                    implicitHeight: 26

                    Rectangle {
                        x: 0
                        y: 2
                        width: parent.width
                        height: parent.height - 2
                        radius: Tokens.radiusSm
                        color: Tokens.cardShadowColor
                    }

                    Rectangle {
                        width: parent.width
                        height: parent.height - 2
                        radius: Tokens.radiusSm
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineStrong

                        ThemedText {
                            id: enterKeyLbl

                            anchors.centerIn: parent
                            text: "Enter"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            color: Tokens.accent
                        }
                    }
                }

                ThemedText {
                    text: "to apply"
                    customSize: Constants.sizeXs + 2
                    font.weight: Font.DemiBold
                    color: Tokens.textMuted
                }
            }
        }

        Item {
            id: bottomHeaderContainer

            Layout.fillWidth: true
            Layout.preferredHeight: root.searchBarHeight
            visible: SettingsService.barConvexMode
        }
    }

    // Header Row: Search bar + Random + Dark/Light Matugen + Favorites filter
    RowLayout {
        id: headerBar

        parent: SettingsService.barConvexMode ? bottomHeaderContainer : topHeaderContainer
        anchors.fill: parent
        spacing: 8

        ThemedSearchBar {
            id: searchField

            Layout.fillWidth: true
            preferredHeight: root.searchBarHeight
            searchIcon: "pixel-search"
            crispIcon: true
            backgroundColor: Tokens.surface1
            backgroundRadius: Tokens.radiusMd
            placeholderText: "Search wallpapers..."
            customSize: Constants.sizeMd
            onSearchRequested: (text) => {
                if (text !== "")
                    root.vibesMode = false;
                if (text === "") {
                    searchDebounceTimer.stop();
                    root.filterWallpapers("");
                } else {
                    searchDebounceTimer.restart();
                }
            }
        }

        // Quick action pills
        Repeater {
            model: ["random", "animated", "polarity", "favorites", "vibes"]

            delegate: Item {
                id: actionPill

                required property string modelData
                readonly property string pillKey: modelData
                readonly property bool isFilterPill: pillKey === "animated" || pillKey === "favorites" || pillKey === "vibes"
                readonly property bool isActive: pillKey === "polarity"
                    || (pillKey === "animated" && root.animatedOnly)
                    || (pillKey === "favorites" && root.favoritesOnly)
                    || (pillKey === "vibes" && root.vibesMode)
                readonly property string pillLabel: {
                    if (pillKey === "random")
                        return "Random";
                    if (pillKey === "animated")
                        return root.animatedCount > 0 ? ("Anim (" + root.animatedCount + ")") : "Animated";
                    if (pillKey === "polarity")
                        return Theme.isDark ? "Dark" : "Light";
                    if (pillKey === "vibes")
                        return "Vibes";
                    return root.favoriteNames.length > 0 ? ("Favs (" + root.favoriteNames.length + ")") : "Favs";
                }
                readonly property string pillIcon: {
                    if (pillKey === "random")
                        return "pixel-shuffle";
                    if (pillKey === "animated")
                        return "pixel-video";
                    if (pillKey === "polarity")
                        return Theme.isDark ? "pixel-moon" : "pixel-sun";
                    if (pillKey === "vibes")
                        return "pixel-sparkles";
                    return root.favoritesOnly ? "pixel-star-filled" : "pixel-star";
                }
                readonly property string pillTooltip: {
                    if (pillKey === "random")
                        return "Pick & apply a random wallpaper";
                    if (pillKey === "animated")
                        return root.animatedOnly ? "Show all wallpapers" : "Filter animated wallpapers (MP4, WebM, GIF, animated WebP)";
                    if (pillKey === "polarity")
                        return "Toggle Dark / Light Matugen theme";
                    if (pillKey === "vibes")
                        return root.vibesMode ? "Back to wallpapers" : "Open Vibe Cartridge shelf";
                    return root.favoritesOnly ? "Show all wallpapers" : "Filter favorite wallpapers";
                }

                implicitWidth: pillRow.implicitWidth + 24
                implicitHeight: root.searchBarHeight
                Layout.preferredWidth: implicitWidth
                Layout.preferredHeight: root.searchBarHeight

                Rectangle {
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: actionMouse.pressed ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusMd
                    color: {
                        if (actionPill.isFilterPill && actionPill.isActive)
                            return Tokens.accent;
                        if (actionPill.pillKey === "polarity")
                            return actionMouse.containsMouse ? Tokens.surfaceAccentStrong : Tokens.surfaceAccentWarm;
                        if (actionMouse.pressed)
                            return Tokens.surfaceAccentStrong;
                        if (actionMouse.containsMouse)
                            return Tokens.surfaceAccentWarm;
                        return Tokens.surface1;
                    }
                    border.width: Tokens.outlineWidth
                    border.color: (actionPill.isFilterPill && actionPill.isActive)
                        ? Tokens.outlineContrast
                        : ((actionPill.isActive || actionMouse.containsMouse)
                            ? Tokens.outlineActive
                            : Tokens.outlineSubtle)

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                    RowLayout {
                        id: pillRow

                        anchors.centerIn: parent
                        spacing: 6

                        SvgIcon {
                            icon: actionPill.pillIcon
                            crisp: true
                            iconSize: 16
                            flat: true
                            iconColor: (actionPill.isFilterPill && actionPill.isActive)
                                ? Tokens.surface0
                                : (actionPill.isActive || actionMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
                        }

                        ThemedText {
                            text: actionPill.pillLabel
                            customSize: Constants.sizeXs + 3
                            font.bold: true
                            color: (actionPill.isFilterPill && actionPill.isActive)
                                ? Tokens.surface0
                                : Tokens.textPrimary
                        }
                    }
                }

                MouseArea {
                    id: actionMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (actionPill.pillKey === "random") {
                            root.vibesMode = false;
                            root.shuffleRandom();
                        } else if (actionPill.pillKey === "animated") {
                            root.vibesMode = false;
                            root.animatedOnly = !root.animatedOnly;
                            searchDebounceTimer.stop();
                            root.filterWallpapers(searchField.text);
                        } else if (actionPill.pillKey === "polarity") {
                            root.toggleMatugenPolarity();
                        } else if (actionPill.pillKey === "vibes") {
                            root.vibesMode = !root.vibesMode;
                            if (root.vibesMode)
                                root.refreshVibes();
                        } else if (actionPill.pillKey === "favorites") {
                            root.vibesMode = false;
                            root.favoritesOnly = !root.favoritesOnly;
                            searchDebounceTimer.stop();
                            root.filterWallpapers(searchField.text);
                        }
                    }
                }

                ThemedTooltip {
                    visible: actionMouse.containsMouse
                    text: actionPill.pillTooltip
                }
            }
        }
    }
}
