import QtQml
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Launcher.Components

Item {
    id: root

    property var widget: null
    property string searchText: ""
    property string selectedCategory: "All"
    readonly property var categories: ["All", "Favorites", "Recent", "Internet", "Games", "Development", "Multimedia", "Office", "Graphics", "System", "Utilities"]
    property var allApps: []
    property var filteredApps: []
    property string _lastAppsJson: ""
    property var categoryCounts: ({})
    property alias initialFocusItem: searchField
    readonly property bool isSearching: searchField.text.trim() !== ""
    property bool _navigatingGrid: false
    readonly property bool singleColumnMode: {
        if (!root.filteredApps || root.filteredApps.length !== 1)
            return false;
        const firstId = String(root.filteredApps[0].id || "");
        return firstId.startsWith("__") && !firstId.startsWith("__emoji__");
    }
    readonly property int gridColumns: singleColumnMode ? 1 : 2
    readonly property bool isCartridgeMode: {
        const raw = searchField.text.trim().toLowerCase();
        return raw === "g" || raw.startsWith("g ");
    }
    readonly property bool isVibeMode: {
        const raw = searchField.text.trim().toLowerCase();
        return raw === "v" || raw.startsWith("v ");
    }
    readonly property string activeSectionTitle: {
        const raw = searchField.text.trim();
        const low = raw.toLowerCase();
        if (raw.startsWith("="))
            return "CALCULATOR";
        if (raw.startsWith(">"))
            return "RUN COMMAND";
        if (raw.startsWith(":"))
            return "EMOJI PICKER";
        if (raw === "cb" || raw.startsWith("cb "))
            return "CLIPBOARD";
        if (low === "g" || low.startsWith("g "))
            return "CARTRIDGE SHELF";
        if (low === "v" || low.startsWith("v "))
            return "VIBE CARTRIDGES";
        if (raw.startsWith("!"))
            return "WEB SEARCH";
        if (raw !== "")
            return "SEARCH RESULTS";
        return root.selectedCategory.toUpperCase();
    }
    property int preferredContentWidth: 840
    readonly property int topRowHeight: SettingsService.launcherNpcEnabled ? 64 : 56
    readonly property int bentoBodyHeight: 340
    readonly property int bottomSearchHeight: SettingsService.barConvexMode ? 56 : 0
    readonly property int layoutSpacing: Constants.sizeSm

    function appMatchesCategoryName(app, categoryName) {
        if (categoryName === "All")
            return true;
        const pinned = SettingsService.pinnedLauncherApps || [];
        if (categoryName === "Favorites")
            return app.id && pinned.indexOf(app.id) !== -1;
        if (categoryName === "Recent") {
            const recent = SettingsService.recentLauncherApps || [];
            return app.id && recent.indexOf(app.id) !== -1;
        }

        const appCategories = app.categories || [];
        const groups = {
            "Internet": ["Network", "WebBrowser", "Email", "InstantMessaging", "Chat", "RemoteAccess"],
            "Games": ["Game"],
            "Development": ["Development", "IDE", "Building", "Debugger", "RevisionControl"],
            "Multimedia": ["AudioVideo", "Audio", "Video", "Player", "Recorder", "DiscBurning"],
            "Office": ["Office", "WordProcessor", "Spreadsheet", "Presentation", "Calendar"],
            "Graphics": ["Graphics", "2DGraphics", "3DGraphics", "Photography", "RasterGraphics", "VectorGraphics"],
            "System": ["System", "Settings", "Monitor", "FileManager", "TerminalEmulator", "FileSystem"],
            "Utilities": ["Utility", "Accessories", "TextEditor", "Archiving", "Compression", "Calculator", "Security"]
        };
        const accepted = groups[categoryName] || [];
        return accepted.some(function(category) {
            return appCategories.indexOf(category) !== -1;
        });
    }

    function appMatchesCategory(app) {
        return root.appMatchesCategoryName(app, root.selectedCategory);
    }

    function updateCategoryCounts() {
        let counts = {};
        for (let c = 0; c < root.categories.length; c++)
            counts[root.categories[c]] = 0;
        for (let i = 0; i < root.allApps.length; i++) {
            const app = root.allApps[i];
            for (let c = 0; c < root.categories.length; c++) {
                const cat = root.categories[c];
                if (root.appMatchesCategoryName(app, cat))
                    counts[cat] = (counts[cat] || 0) + 1;
            }
        }
        root.categoryCounts = counts;
    }

    property var emojiList: []

    function evalMath(expr, allowPlainNumber) {
        const src = expr.replace(/\s+/g, "").replace(/×/g, "*").replace(/÷/g, "/");
        if (!src || !/^[0-9+\-*\/().%^]+$/.test(src))
            return null;
        if (!allowPlainNumber && !/[+*\/%^]/.test(src) && !/.-/.test(src))
            return null;
        let pos = 0;
        function peek() { return src[pos]; }
        function parseExpr() {
            let v = parseTerm();
            while (peek() === "+" || peek() === "-") {
                const op = src[pos++];
                const r = parseTerm();
                v = op === "+" ? v + r : v - r;
            }
            return v;
        }
        function parseTerm() {
            let v = parseUnary();
            while (peek() === "*" || peek() === "/" || peek() === "%") {
                const op = src[pos++];
                const r = parseUnary();
                v = op === "*" ? v * r : (op === "/" ? v / r : v % r);
            }
            return v;
        }
        function parseUnary() {
            if (peek() === "-") { pos++; return -parseUnary(); }
            if (peek() === "+") { pos++; return parseUnary(); }
            return parsePow();
        }
        function parsePow() {
            const base = parseAtom();
            if (peek() === "^") { pos++; return Math.pow(base, parseUnary()); }
            return base;
        }
        function parseAtom() {
            if (peek() === "(") {
                pos++;
                const v = parseExpr();
                if (peek() !== ")") throw new Error("paren");
                pos++;
                return v;
            }
            const m = /^[0-9]*\.?[0-9]+|^[0-9]+\.?/.exec(src.slice(pos));
            if (!m) throw new Error("num");
            pos += m[0].length;
            return parseFloat(m[0]);
        }
        try {
            const v = parseExpr();
            if (pos !== src.length || !isFinite(v))
                return null;
            return parseFloat(v.toPrecision(12));
        } catch (e) {
            return null;
        }
    }

    function resultsMatch(a, b) {
        if (a === b)
            return true;
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length)
            return false;
        for (let i = 0; i < a.length; i++) {
            const x = a[i];
            const y = b[i];
            if (x === y)
                continue;
            if (!x || !y)
                return false;
            if (x.id !== y.id
                || x.name !== y.name
                || x.exec !== y.exec
                || x.icon !== y.icon
                || x.comment !== y.comment
                || x.genericName !== y.genericName
                || Boolean(x.terminal) !== Boolean(y.terminal)
                || Boolean(x.isCartridge) !== Boolean(y.isCartridge)
                || Boolean(x.isVibe) !== Boolean(y.isVibe)
                || (x.sourceBadge || "") !== (y.sourceBadge || "")
                || (x.actions ? x.actions.length : 0) !== (y.actions ? y.actions.length : 0))
                return false;
        }
        return true;
    }

    function openAppContextMenu(itemData, anchorItem, posX, posY) {
        if (!itemData || !anchorItem)
            return;
        appContextMenu.targetApp = itemData;
        appContextMenu.popup(anchorItem, posX, posY);
    }

    function filterApps(query) {
        const normalized = (query || "").trim().toLowerCase();
        root.searchText = normalized;
        const pinned = SettingsService.pinnedLauncherApps || [];
        const recent = SettingsService.recentLauncherApps || [];
        const tokens = normalized.split(/\s+/).filter(function(token) {
            return token.length > 0;
        });

        function words(text) {
            return text.split(/[^a-z0-9]+/).filter(function(word) { return word.length > 0; });
        }

        function recentOrder(id) {
            const idx = id ? recent.indexOf(id) : -1;
            return idx < 0 ? 9999 : idx;
        }

        function searchScore(app) {
            if (!normalized)
                return 100;

            const name = (app.name || "").toLowerCase().trim();
            const genericName = (app.genericName || "").toLowerCase().trim();
            const comment = (app.comment || "").toLowerCase();
            const categoryText = (app.categories || []).join(" ").toLowerCase();
            const keywordList = (app.keywords || []).map(function(k) { return k.toLowerCase(); });
            const keywordText = keywordList.join(" ");
            const nameWords = words(name);
            const genericWords = words(genericName);
            const acronym = nameWords.map(function(word) { return word[0]; }).join("");

            if (name === normalized)
                return 0;
            if (name.startsWith(normalized))
                return 1;
            if (nameWords.some(function(word) { return word.startsWith(normalized); }))
                return 2;
            if (normalized.length >= 2 && acronym.startsWith(normalized))
                return 2.5;
            if (tokens.every(function(token) { return name.includes(token); }))
                return 3;
            if (genericName === normalized)
                return 4;
            if (genericName.startsWith(normalized))
                return 5;
            if (genericWords.some(function(word) { return word.startsWith(normalized); }))
                return 6;
            if (tokens.every(function(token) { return genericName.includes(token); }))
                return 7;
            if (name.includes(normalized))
                return 8;
            if (genericName.includes(normalized))
                return 9;
            if (keywordList.some(function(k) {
                return k.startsWith(normalized) || words(k).some(function(w) { return w.startsWith(normalized); });
            }))
                return 9.5;
            if (tokens.every(function(token) { return keywordText.includes(token); }))
                return 9.6;
            if (tokens.every(function(token) { return comment.includes(token); }))
                return 10;
            if (tokens.every(function(token) { return categoryText.includes(token); }))
                return 11;
            return 12;
        }

        let scored = [];
        for (let i = 0; i < root.allApps.length; i++) {
            const app = root.allApps[i];
            const searchable = [app.name || "", app.comment || "", app.genericName || "", (app.categories || []).join(" "), (app.keywords || []).join(" ")].join(" ").toLowerCase();
            const matchesQuery = !normalized || tokens.every(function(token) {
                return searchable.includes(token);
            });
            if (root.appMatchesCategory(app) && matchesQuery)
                scored.push({ app: app, score: searchScore(app) });
        }

        scored.sort(function(a, b) {
            if (a.score !== b.score)
                return a.score - b.score;

            if (root.selectedCategory === "Recent") {
                const aOrder = recentOrder(a.app.id);
                const bOrder = recentOrder(b.app.id);
                if (aOrder !== bOrder)
                    return aOrder - bOrder;
            }

            const aPinned = a.app.id && pinned.indexOf(a.app.id) !== -1 ? 0 : 1;
            const bPinned = b.app.id && pinned.indexOf(b.app.id) !== -1 ? 0 : 1;
            if (aPinned !== bPinned)
                return aPinned - bPinned;

            if (normalized) {
                const aRecent = recentOrder(a.app.id);
                const bRecent = recentOrder(b.app.id);
                if (aRecent !== bRecent)
                    return aRecent - bRecent;
            }

            const aName = (a.app.name || "").toLowerCase();
            const bName = (b.app.name || "").toLowerCase();
            return aName < bName ? -1 : (aName > bName ? 1 : 0);
        });

        let results = scored.map(function(item) { return item.app; });
        const raw = (query || "").trim();

        function specialRow(id, name, comment, icon, exec, terminal) {
            return { id: id, name: name, exec: exec, icon: icon, terminal: terminal || false,
                     actions: [], categories: [], comment: comment, genericName: "", keywords: [] };
        }
        function shQuote(str) {
            return "'" + String(str).replace(/'/g, "'\\''") + "'";
        }

        if (raw.startsWith(">")) {
            const inTerm = raw.startsWith(">>");
            const cmd = raw.slice(inTerm ? 2 : 1).trim();
            results = [];
            if (cmd)
                results.push(specialRow("__run__", (inTerm ? "Run in terminal: " : "Run: ") + cmd,
                    "Enter to run", "utilities-terminal", cmd, inTerm));
        } else if (raw.startsWith("=")) {
            const mathInput = raw.slice(1).trim();
            results = [];
            if (mathInput) {
                const calc = evalMath(mathInput, true);
                if (calc !== null)
                    results.push(specialRow("__calc__", "= " + calc, "Enter to copy",
                        "accessories-calculator", "wl-copy -- " + calc));
            }
        } else if (raw.startsWith(":")) {
            const q = raw.slice(1).trim().toLowerCase().replace(/\s+/g, "_");
            results = [];
            if (root.emojiList.length === 0 && !loadEmojiProc.running)
                loadEmojiProc.running = true;
            if (q.length === 0) {
                for (let j = 0; j < root.emojiList.length && j < 60; j++) {
                    const it = root.emojiList[j];
                    results.push(specialRow("__emoji__" + it.e, it.e + "   " + it.n.replace(/_/g, " "),
                        "Enter to copy", "", "wl-copy -- " + it.e));
                }
            } else {
                let hits = [];
                for (let i = 0; i < root.emojiList.length; i++) {
                    const item = root.emojiList[i];
                    const hay = item.n + " " + (item.a || []).join(" ");
                    if (hay.indexOf(q) === -1)
                        continue;
                    const names = [item.n].concat(item.a || []);
                    let rank = 3;
                    for (let k = 0; k < names.length; k++) {
                        const nm = names[k];
                        const r = nm === q ? 0 : (nm.startsWith(q) ? 1 : (nm.indexOf("_" + q) !== -1 ? 2 : 3));
                        if (r < rank)
                            rank = r;
                    }
                    hits.push({ item: item, rank: rank });
                }
                hits.sort(function(a, b) { return a.rank !== b.rank ? a.rank - b.rank : a.item.n.length - b.item.n.length; });
                for (let j = 0; j < hits.length && j < 60; j++) {
                    const it = hits[j].item;
                    results.push(specialRow("__emoji__" + it.e, it.e + "   " + it.n.replace(/_/g, " "),
                        "Enter to copy", "", "wl-copy -- " + it.e));
                }
            }
        } else if (raw === "cb" || raw.startsWith("cb ")) {
            const cbQuery = raw.slice(2).trim();
            results = [
                specialRow("__clipboard__",
                    cbQuery ? ("Search Clipboard for \"" + cbQuery + "\"") : "Open Clipboard History",
                    "Enter to open Veyra Clipboard", "edit-paste",
                    cbQuery || "open")
            ];
        } else if (raw.toLowerCase() === "g" || raw.toLowerCase().startsWith("g ")) {
            const gQuery = raw.slice(1).trim().toLowerCase();
            if ((!AppState.gameLibrary || AppState.gameLibrary.length === 0) && !loadGamesProc.running)
                loadGamesProc.running = true;
            const games = AppState.gameLibrary || [];
            results = [];
            for (let gi = 0; gi < games.length; gi++) {
                const g = games[gi];
                if (!g || !g.name)
                    continue;
                if (gQuery && String(g.name).toLowerCase().indexOf(gQuery) === -1 && String(g.source || "").toLowerCase().indexOf(gQuery) === -1)
                    continue;
                results.push({
                    id: "__game__" + String(g.id || g.name),
                    name: String(g.name),
                    exec: "",
                    icon: String(g.cover || ""),
                    terminal: false,
                    actions: [],
                    categories: ["Game"],
                    comment: String(g.source || "GAME"),
                    genericName: String(g.source || "GAME"),
                    keywords: [],
                    launchCmd: g.launchCmd || [],
                    sourceBadge: String(g.source || "GAME"),
                    isCartridge: true
                });
            }
        } else if (raw.toLowerCase() === "v" || raw.toLowerCase().startsWith("v ")) {
            const vQuery = raw.slice(1).trim().toLowerCase();
            if ((!AppState.vibeList || AppState.vibeList.length === 0) && !loadVibesProc.running)
                loadVibesProc.running = true;
            const vibes = AppState.vibeList || [];
            results = [];
            for (let vi = 0; vi < vibes.length; vi++) {
                const v = vibes[vi];
                if (!v || !v.name)
                    continue;
                if (vQuery && String(v.name).toLowerCase().indexOf(vQuery) === -1)
                    continue;
                results.push({
                    id: "__vibe__" + String(v.id || v.name),
                    name: String(v.name),
                    exec: "",
                    icon: "",
                    terminal: false,
                    actions: [],
                    categories: [],
                    comment: (v.shader || "none") + " · " + (v.cavaStyle || "wave"),
                    genericName: (v.shader || "none") + " · " + (v.cavaStyle || "wave"),
                    keywords: [],
                    vibeData: v,
                    isVibe: true
                });
            }
        } else if (raw.startsWith("!")) {
            const spaceIdx = raw.indexOf(" ");
            const prefix = (spaceIdx === -1 ? raw.slice(1) : raw.slice(1, spaceIdx)).toLowerCase();
            const term = spaceIdx === -1 ? "" : raw.slice(spaceIdx + 1).trim();
            const engines = {
                "g":   { name: "Google",     url: "https://www.google.com/search?q=" },
                "yt":  { name: "YouTube",    url: "https://www.youtube.com/results?search_query=" },
                "ddg": { name: "DuckDuckGo", url: "https://duckduckgo.com/?q=" },
                "gh":  { name: "GitHub",     url: "https://github.com/search?q=" },
                "aw":  { name: "Arch Wiki",  url: "https://wiki.archlinux.org/index.php?search=" }
            };
            results = [];
            if (engines[prefix]) {
                const eng = engines[prefix];
                results.push(specialRow("__web_" + prefix + "__",
                    term ? ("Search " + eng.name + " for \"" + term + "\"") : ("Type a query to search " + eng.name + "..."),
                    "!" + prefix + " · Enter to open in browser", "system-search",
                    term ? ("xdg-open " + shQuote(eng.url + encodeURIComponent(term))) : ""));
            }
        } else if (raw) {
            const calc = evalMath(raw, false);
            if (calc !== null)
                results.unshift(specialRow("__calc__", "= " + calc, "Enter to copy",
                    "accessories-calculator", "wl-copy -- " + calc));
            if (results.length === 0)
                results.push(specialRow("__web__", "Search the web for \"" + raw + "\"",
                    "Enter to open in browser", "system-search",
                    "xdg-open " + shQuote("https://duckduckgo.com/?q=" + encodeURIComponent(raw))));
        }

        const changed = !root.resultsMatch(root.filteredApps, results);
        if (changed) {
            if (appContextMenu.opened)
                appContextMenu.close();
            root.filteredApps = results;
        }
        if (appsView) {
            if (root.filteredApps.length > 0) {
                if (changed || appsView.currentIndex < 0 || appsView.currentIndex >= root.filteredApps.length)
                    appsView.currentIndex = 0;
            } else {
                appsView.currentIndex = -1;
            }
        }
    }

    function handleKeyPress(event, fromSearch) {
        const count = appsView.count;
        if (event.key === Qt.Key_Tab) {
            if (count > 0) {
                const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : 0;
                appsView.currentIndex = (idx + 1) % count;
                appsView.positionViewAtIndex(appsView.currentIndex, GridView.Contain);
                root._navigatingGrid = true;
                event.accepted = true;
            }
        } else if (event.key === Qt.Key_Backtab) {
            if (count > 0) {
                const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : 0;
                appsView.currentIndex = (idx - 1 + count) % count;
                appsView.positionViewAtIndex(appsView.currentIndex, GridView.Contain);
                root._navigatingGrid = true;
                event.accepted = true;
            }
        } else if (event.key === Qt.Key_Down) {
            if (count > 0) {
                const cols = root.gridColumns;
                const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : -cols;
                if (idx < 0)
                    appsView.currentIndex = 0;
                else if (idx + cols < count)
                    appsView.currentIndex = idx + cols;
                else if (idx + 1 < count)
                    appsView.currentIndex = idx + 1;
                else
                    appsView.currentIndex = 0;
                appsView.positionViewAtIndex(appsView.currentIndex, GridView.Contain);
                root._navigatingGrid = true;
                event.accepted = true;
            }
        } else if (event.key === Qt.Key_Up) {
            if (count > 0) {
                const cols = root.gridColumns;
                const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : 0;
                if (idx - cols >= 0)
                    appsView.currentIndex = idx - cols;
                else if (idx > 0)
                    appsView.currentIndex = idx - 1;
                else
                    appsView.currentIndex = count - 1;
                appsView.positionViewAtIndex(appsView.currentIndex, GridView.Contain);
                root._navigatingGrid = true;
                event.accepted = true;
            }
        } else if (event.key === Qt.Key_Right) {
            const tf = searchField.textField;
            const atEnd = !fromSearch || !root.isSearching || root._navigatingGrid
                || (tf && tf.selectedText === "" && tf.cursorPosition >= tf.text.length);
            if (atEnd && count > 0) {
                const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : 0;
                appsView.currentIndex = (idx + 1) % count;
                appsView.positionViewAtIndex(appsView.currentIndex, GridView.Contain);
                root._navigatingGrid = true;
                event.accepted = true;
            }
        } else if (event.key === Qt.Key_Left) {
            if ((!fromSearch || !root.isSearching) && count > 0) {
                const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : 0;
                appsView.currentIndex = (idx - 1 + count) % count;
                appsView.positionViewAtIndex(appsView.currentIndex, GridView.Contain);
                event.accepted = true;
            } else if (fromSearch && root.isSearching && root._navigatingGrid && count > 0) {
                const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : 0;
                if (idx > 0) {
                    appsView.currentIndex = idx - 1;
                    appsView.positionViewAtIndex(appsView.currentIndex, GridView.Contain);
                    event.accepted = true;
                } else {
                    root._navigatingGrid = false;
                }
            }
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            const idx = appsView.currentIndex >= 0 ? appsView.currentIndex : 0;
            if (root.filteredApps.length > idx) {
                const app = root.filteredApps[idx];
                launchApp(app.exec, app.terminal, app.id, app);
                event.accepted = true;
            }
        } else if (event.key === Qt.Key_Escape) {
            if (root.widget && typeof root.widget.close === "function")
                root.widget.close();
            else if (root.widget && root.widget.isOpen !== undefined)
                root.widget.isOpen = false;
            else
                AppState.closeWidget("launcher");
            event.accepted = true;
        }
    }

    function applyVibe(vibe) {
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
        AppState.closeAllWidgets();
        if (root.widget && root.widget.close !== undefined)
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
    }

    function launchApp(exec, terminal, appId, itemData) {
        if (appId === "__clipboard__") {
            const cbFilter = (exec && exec !== "open") ? String(exec) : "";
            AppState.openWidget("clipboard");
            if (cbFilter !== "")
                Qt.callLater(function() { ClipboardService.filterClipboard(cbFilter, "all"); });
            return;
        }
        if (appId && appId.startsWith("__game__") && itemData && itemData.launchCmd && itemData.launchCmd.length > 0) {
            SettingsService.playUiSound("arena-chime");
            Hyprland.dispatch('hl.dsp.focus({workspace="gaming"})');
            appLauncher.running = false;
            appLauncher.command = itemData.launchCmd;
            appLauncher.startDetached();
            AppState.closeAllWidgets();
            if (root.widget && root.widget.close !== undefined)
                root.widget.close();
            else if (root.widget && root.widget.isOpen !== undefined)
                root.widget.isOpen = false;
            return;
        }
        if (appId && appId.startsWith("__vibe__") && itemData && itemData.vibeData) {
            root.applyVibe(itemData.vibeData);
            return;
        }
        if (!exec)
            return;
        if (appId && !appId.startsWith("__"))
            SettingsService.recordLauncherLaunch(appId);
        let command = [];
        const defaultsHelper = Quickshell.shellDir + "/Scripts/system/default_apps.py";
        if (appId === "__run__") {
            // Preserve raw command text so shell quoting and substitutions survive.
            command = ["python3", defaultsHelper, terminal ? "run-shell-in-terminal" : "run-shell", exec];
        } else {
            let re = /"((?:[^"\\]|\\.)*)"|'([^']*)'|(\S+)/g;
            let m;
            while ((m = re.exec(exec)) !== null) {
                let arg = m[1] !== undefined ? m[1].replace(/\\(.)/g, "$1")
                        : (m[2] !== undefined ? m[2] : m[3]);
                if (!arg.startsWith('%'))
                    command.push(arg);
            }
            if (terminal)
                command = ["python3", defaultsHelper, "run-in-terminal"].concat(command);
        }

        appLauncher.running = false;
        appLauncher.command = command;
        appLauncher.startDetached();
        AppState.closeAllWidgets();
        if (root.widget && root.widget.close !== undefined)
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
    }

    function resetLauncher() {
        if (appContextMenu.opened)
            appContextMenu.close();
        appContextMenu.targetApp = null;
        root._navigatingGrid = false;
        searchField.text = "";
        if (npcHeaderLoader.item && typeof npcHeaderLoader.item.resetIdle === "function")
            npcHeaderLoader.item.resetIdle();
        if (AppState.launcherApps && AppState.launcherApps.length > 0) {
            root.allApps = AppState.launcherApps;
            root.updateCategoryCounts();
            filterApps("");
        }
        if (appsView) {
            appsView.currentIndex = root.filteredApps.length > 0 ? 0 : -1;
            if (appsView.count > 0)
                appsView.positionViewAtBeginning();
        }
        if (!loadAppsProc.running)
            loadAppsProc.running = true;
        if ((!AppState.gameLibrary || AppState.gameLibrary.length === 0) && !loadGamesProc.running)
            loadGamesProc.running = true;
        if ((!AppState.vibeList || AppState.vibeList.length === 0) && !loadVibesProc.running)
            loadVibesProc.running = true;
        searchField.forceActiveFocus();
    }

    implicitWidth: preferredContentWidth
    implicitHeight: SettingsService.barConvexMode
        ? ((SettingsService.launcherNpcEnabled ? topRowHeight + layoutSpacing : 0) + bentoBodyHeight + layoutSpacing + bottomSearchHeight)
        : (topRowHeight + layoutSpacing + bentoBodyHeight)
    width: parent && parent.width > 0 ? parent.width : implicitWidth
    height: parent && parent.height > 0 ? parent.height : implicitHeight
    onVisibleChanged: {
        if (!visible && appContextMenu.opened)
            appContextMenu.close();
    }
    Component.onCompleted: {
        resetLauncher();
    }

    Connections {
        target: SettingsService
        function onPinnedLauncherAppsChanged() {
            if (root.allApps.length > 0) {
                root.updateCategoryCounts();
                root.filterApps(searchField.text);
            }
        }
        function onRecentLauncherAppsChanged() {
            if (root.allApps.length > 0) {
                root.updateCategoryCounts();
                root.filterApps(searchField.text);
            }
        }
    }

    Process {
        id: loadEmojiProc

        command: ["python3", Quickshell.shellDir + "/Modules/Launcher/scripts/get_emoji.py"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try {
                    root.emojiList = JSON.parse(emojiOutput.text);
                    filterApps(searchField.text);
                } catch (e) {
                    console.error("Error parsing emoji JSON: " + e);
                }
            }
        }

        stdout: StdioCollector {
            id: emojiOutput
        }
    }

    Process {
        id: loadAppsProc

        command: ["python3", Quickshell.shellDir + "/Modules/Launcher/scripts/get_apps.py"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try {
                    const raw = (appFetcherOutput.text || "").trim();
                    if (raw === "")
                        return;
                    if (raw === root._lastAppsJson && root.allApps.length > 0)
                        return;
                    let parsed = JSON.parse(raw);
                    root._lastAppsJson = raw;
                    const unchanged = root.allApps.length > 0 && JSON.stringify(root.allApps) === JSON.stringify(parsed);
                    AppState.launcherApps = parsed;
                    if (!unchanged) {
                        root.allApps = parsed;
                        root.updateCategoryCounts();
                        filterApps(searchField.text);
                    }
                } catch (e) {
                    console.error("Error parsing apps JSON: " + e);
                }
            }
        }

        stdout: StdioCollector {
            id: appFetcherOutput
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.layoutSpacing

        // Top Bento Row: Search Card + Clerk NPC Card
        RowLayout {
            visible: !SettingsService.barConvexMode || SettingsService.launcherNpcEnabled
            Layout.fillWidth: true
            Layout.preferredHeight: root.topRowHeight
            spacing: root.layoutSpacing

            Card {
                visible: !SettingsService.barConvexMode
                Layout.fillWidth: true
                Layout.fillHeight: true
                backgroundColor: Tokens.surface1
                cardRadius: Tokens.radiusMd
                contentPadding: SettingsService.launcherNpcEnabled ? 10 : 6
                shadowOffset: Tokens.cardShadowOffset

                Item {
                    id: topSearchContainer
                    anchors.fill: parent
                }
            }

            Item {
                id: npcHeaderHost

                visible: SettingsService.launcherNpcEnabled
                Layout.preferredWidth: SettingsService.barConvexMode ? -1 : 288
                Layout.fillWidth: SettingsService.barConvexMode
                Layout.fillHeight: true

                LazyLoader {
                    id: npcHeaderLoader

                    active: SettingsService.launcherNpcEnabled

                    component: Component {
                        LauncherNpcHeader {
                            parent: npcHeaderHost
                            anchors.fill: parent
                            rawQuery: searchField.text
                            resultCount: root.filteredApps.length
                            activeCategory: root.selectedCategory
                            launcherOpen: root.visible && (!root.widget || root.widget.isOpen === undefined || root.widget.isOpen)
                        }
                    }
                }
            }
        }

        // Main Bento Body: Left Categories Sidebar Card + Right 2-Column App Grid Card
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: root.bentoBodyHeight
            spacing: root.layoutSpacing

            Card {
                Layout.preferredWidth: 168
                Layout.fillHeight: true
                backgroundColor: Tokens.surface1
                cardRadius: Tokens.radiusMd
                contentPadding: 10
                shadowOffset: Tokens.cardShadowOffset

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 6

                    ThemedText {
                        Layout.fillWidth: true
                        text: "CATEGORIES"
                        customSize: 9
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        font.letterSpacing: 1
                        color: Tokens.textMuted
                    }

                    Flickable {
                        id: categoryFlickable

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentHeight: categoryColumn.implicitHeight
                        interactive: contentHeight > height
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: categoryColumn

                            width: categoryFlickable.width
                            spacing: 2

                            Repeater {
                                model: root.categories

                                delegate: Item {
                                    id: catRow

                                    readonly property bool isActive: root.selectedCategory === modelData
                                    readonly property int catCount: root.categoryCounts[modelData] || 0
                                    readonly property bool isCore: modelData === "All" || modelData === "Favorites" || modelData === "Recent"

                                    width: categoryColumn.width
                                    height: 24

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Tokens.radiusSm
                                        color: catRow.isActive
                                            ? Tokens.accent
                                            : (catMouse.containsMouse ? Tokens.surfaceAccentWarm : "transparent")
                                        border.width: catMouse.containsMouse && !catRow.isActive ? 1 : 0
                                        border.color: Tokens.outlineActive

                                        Behavior on color {
                                            ColorAnimation { duration: Constants.animFast }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            spacing: 6

                                            ThemedText {
                                                Layout.fillWidth: true
                                                text: modelData
                                                customSize: Constants.sizeXs + 2
                                                font.weight: catRow.isActive ? Font.Bold : Font.Medium
                                                color: catRow.isActive
                                                    ? Tokens.surface0
                                                    : (catMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
                                                opacity: (!catRow.isActive && !catRow.isCore && catRow.catCount === 0) ? 0.55 : 1.0
                                                elide: Text.ElideRight
                                            }

                                            ThemedText {
                                                text: String(catRow.catCount)
                                                customSize: 9
                                                font.family: Tokens.displayFontFamily
                                                font.bold: catRow.isActive
                                                color: catRow.isActive ? Tokens.surface0 : Tokens.textMuted
                                                opacity: (!catRow.isActive && !catRow.isCore && catRow.catCount === 0) ? 0.55 : 0.9
                                            }
                                        }
                                    }

                                    MouseArea {
                                        id: catMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedCategory = modelData;
                                            root.filterApps(searchField.text);
                                            searchField.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                Layout.fillHeight: true
                backgroundColor: Tokens.surface1
                cardRadius: Tokens.radiusMd
                contentPadding: 10
                shadowOffset: Tokens.cardShadowOffset

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        spacing: 6

                        ThemedText {
                            text: root.activeSectionTitle
                            customSize: 10
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            font.letterSpacing: 0.9
                            color: Tokens.textMuted
                        }

                        Rectangle {
                            implicitWidth: countBadgeText.implicitWidth + 12
                            implicitHeight: 18
                            radius: Tokens.radiusXs
                            color: Tokens.surface0
                            border.width: 1
                            border.color: Tokens.outlineSubtle

                            ThemedText {
                                id: countBadgeText

                                anchors.centerIn: parent
                                text: String(root.filteredApps.length)
                                customSize: 9
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                color: Tokens.textPrimary
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Repeater {
                            model: [
                                { label: "=math", prefix: "=" },
                                { label: ">cmd", prefix: ">" },
                                { label: ":emoji", prefix: ":" },
                                { label: "cb", prefix: "cb " },
                                { label: "g", prefix: "g " },
                                { label: "v", prefix: "v " }
                            ]

                            delegate: Item {
                                id: quickPill

                                readonly property bool isActive: {
                                    const trimmed = searchField.text.trim();
                                    const low = trimmed.toLowerCase();
                                    if (modelData.prefix === "cb ")
                                        return trimmed === "cb" || trimmed.startsWith("cb ");
                                    if (modelData.prefix === "g ")
                                        return low === "g" || low.startsWith("g ");
                                    if (modelData.prefix === "v ")
                                        return low === "v" || low.startsWith("v ");
                                    return trimmed.startsWith(modelData.prefix);
                                }

                                implicitWidth: quickPillLabel.implicitWidth + 12
                                implicitHeight: 20

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Tokens.radiusXs
                                    color: quickPill.isActive
                                        ? Tokens.surfaceAccentWarm
                                        : (quickPillMouse.containsMouse ? Tokens.surface2 : Tokens.surface0)
                                    border.width: 1
                                    border.color: (quickPill.isActive || quickPillMouse.containsMouse)
                                        ? Tokens.outlineActive
                                        : Tokens.outlineSubtle

                                    ThemedText {
                                        id: quickPillLabel

                                        anchors.centerIn: parent
                                        text: modelData.label
                                        customSize: 9
                                        font.family: Tokens.displayFontFamily
                                        font.bold: quickPill.isActive
                                        color: quickPill.isActive
                                            ? Theme.accent
                                            : (quickPillMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                                    }
                                }

                                MouseArea {
                                    id: quickPillMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        searchField.text = modelData.prefix;
                                        searchField.textField.forceActiveFocus();
                                        searchField.textField.cursorPosition = searchField.text.length;
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        GhostEmptyState {
                            anchors.centerIn: parent
                            visible: opacity > 0.001
                            opacity: (root.filteredApps.length === 0 && (root.isSearching || root.selectedCategory !== "All")) ? 1 : 0
                            text: root.isSearching ? "No applications found" : (root.selectedCategory === "Favorites" ? "No pinned apps yet" : (root.selectedCategory === "Recent" ? "No recently launched apps yet" : "No apps in this category"))
                            isAnimating: visible

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Constants.animFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        GridView {
                            id: appsView

                            anchors.fill: parent
                            clip: true
                            bottomMargin: 4
                            cacheBuffer: 0
                            boundsBehavior: Flickable.StopAtBounds
                            model: root.filteredApps
                            cellWidth: root.singleColumnMode ? width : Math.max(120, Math.floor(width / 2))
                            cellHeight: root.isCartridgeMode ? 76 : (root.singleColumnMode ? 64 : 55)
                            currentIndex: -1
                            visible: root.filteredApps.length > 0
                            Keys.onPressed: function(event) {
                                root.handleKeyPress(event, false);
                            }

                            delegate: LauncherItemDelegate {
                                modelData: model.modelData
                                isCurrent: appsView.currentIndex === index
                                isPinned: Boolean(modelData && modelData.id && (SettingsService.pinnedLauncherApps || []).indexOf(modelData.id) !== -1)
                                onSelected: {
                                    appsView.currentIndex = index;
                                }
                                onLaunchRequested: function(execCmd, terminalFlag, appId) {
                                    root.launchApp(execCmd, terminalFlag, appId, modelData);
                                }
                                onPinToggleRequested: function(appId) {
                                    SettingsService.toggleLauncherPin(appId);
                                    root.updateCategoryCounts();
                                    root.filterApps(searchField.text);
                                }
                                onContextMenuRequested: function(anchorItem, posX, posY) {
                                    root.openAppContextMenu(modelData, anchorItem, posX, posY);
                                }
                            }

                            ScrollBar.vertical: ScrollBar {
                                policy: ScrollBar.AlwaysOff
                                active: true
                            }
                        }
                    }
                }
            }
        }

        // Bottom Search Bento Card (Convex bar mode)
        Card {
            visible: SettingsService.barConvexMode
            Layout.fillWidth: true
            Layout.preferredHeight: root.bottomSearchHeight
            backgroundColor: Tokens.surface1
            cardRadius: Tokens.radiusMd
            contentPadding: 6
            shadowOffset: Tokens.cardShadowOffset

            Item {
                id: bottomSearchContainer
                anchors.fill: parent
            }
        }
    }

    ThemedSearchBar {
        id: searchField

        parent: SettingsService.barConvexMode ? bottomSearchContainer : topSearchContainer
        anchors.fill: parent
        preferredHeight: Constants.size4Xl
        searchIcon: "pixel-search"
        crispIcon: true
        backgroundColor: Tokens.surface0
        backgroundRadius: Tokens.radiusMd
        placeholderText: "Search apps, g games, v vibes, =math, :emoji, !g, cb, >cmd..."
        onSearchRequested: (text) => {
            root._navigatingGrid = false;
            return root.filterApps(text);
        }
        customSize: Constants.sizeMd
        textField.Keys.onPressed: function(event) {
            root.handleKeyPress(event, true);
        }
    }

    Process {
        id: loadGamesProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/game_library.py", "list"]
        stdout: StdioCollector {
            id: gamesOutput
        }
        onExited: (exitCode) => {
            if (exitCode !== 0)
                return;
            try {
                const parsed = JSON.parse((gamesOutput.text || "").trim());
                if (Array.isArray(parsed)) {
                    AppState.gameLibrary = parsed;
                    if (root.isCartridgeMode)
                        root.filterApps(searchField.text);
                }
            } catch (e) {
            }
        }
    }

    Process {
        id: loadVibesProc

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/vibe_manager.py", "list"]
        stdout: StdioCollector {
            id: vibesOutput
        }
        onExited: (exitCode) => {
            if (exitCode !== 0)
                return;
            try {
                const parsed = JSON.parse((vibesOutput.text || "").trim());
                if (Array.isArray(parsed)) {
                    AppState.vibeList = parsed;
                    if (root.isVibeMode)
                        root.filterApps(searchField.text);
                }
            } catch (e) {
            }
        }
    }

    Menu {
        id: appContextMenu

        property var targetApp: null
        readonly property bool isSpecialRow: Boolean(targetApp && targetApp.id && String(targetApp.id).startsWith("__"))
        readonly property bool isPinned: Boolean(targetApp && targetApp.id && (SettingsService.pinnedLauncherApps || []).indexOf(targetApp.id) !== -1)
        readonly property bool hasActions: Boolean(targetApp && targetApp.actions && targetApp.actions.length > 0)

        width: 236
        leftPadding: Constants.sizeXs
        topPadding: Constants.sizeXs
        rightPadding: Constants.sizeXs + Tokens.cardShadowOffset
        bottomPadding: Constants.sizeXs + Tokens.cardShadowOffset
        modal: false
        focus: true

        delegate: MenuItem {
            id: contextMenuItem

            implicitWidth: 220
            implicitHeight: 34
            hoverEnabled: true

            contentItem: Text {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeMd
                anchors.rightMargin: Constants.sizeMd
                text: contextMenuItem.text
                color: !contextMenuItem.enabled ? Tokens.textMuted
                     : (contextMenuItem.hovered || contextMenuItem.highlighted
                        ? Tokens.accent : Tokens.textPrimary)
                font.family: Constants.fontFamily
                font.pixelSize: 13
                font.bold: contextMenuItem.hovered || contextMenuItem.highlighted
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: contextMenuItem.down ? Tokens.surfaceAccentStrong
                     : (contextMenuItem.hovered || contextMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: contextMenuItem.hovered || contextMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }
        }

        background: Item {
            Rectangle {
                x: Tokens.cardShadowOffset
                y: Tokens.cardShadowOffset
                width: Math.max(0, parent.width - Tokens.cardShadowOffset)
                height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: Tokens.cardShadowOffset
                anchors.bottomMargin: Tokens.cardShadowOffset
                color: Tokens.surface0
                radius: Tokens.radiusMd
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive
            }
        }

        MenuItem {
            id: launchMenuItem

            hoverEnabled: true
            implicitHeight: 34
            text: "Launch"

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm
                anchors.rightMargin: Constants.sizeSm
                spacing: Constants.sizeXs

                SvgIcon {
                    icon: "pixel-rocket"
                    crisp: true
                    iconSize: 14
                    flat: true
                    iconColor: (launchMenuItem.hovered || launchMenuItem.highlighted) ? Tokens.accent : Tokens.textMuted
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: launchMenuItem.text
                    customSize: Constants.sizeSm
                    font.bold: launchMenuItem.hovered || launchMenuItem.highlighted
                    color: !launchMenuItem.enabled ? Tokens.textMuted
                         : (launchMenuItem.hovered || launchMenuItem.highlighted ? Tokens.accent : Tokens.textPrimary)
                    elide: Text.ElideRight
                }
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: launchMenuItem.down ? Tokens.surfaceAccentStrong
                     : (launchMenuItem.hovered || launchMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: launchMenuItem.hovered || launchMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }

            onTriggered: {
                if (appContextMenu.targetApp)
                    root.launchApp(appContextMenu.targetApp.exec, appContextMenu.targetApp.terminal, appContextMenu.targetApp.id, appContextMenu.targetApp);
            }
        }

        MenuItem {
            id: terminalMenuItem

            hoverEnabled: true
            implicitHeight: 34
            text: "Launch in Terminal"

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm
                anchors.rightMargin: Constants.sizeSm
                spacing: Constants.sizeXs

                SvgIcon {
                    icon: "pixel-terminal"
                    crisp: true
                    iconSize: 14
                    flat: true
                    iconColor: (terminalMenuItem.hovered || terminalMenuItem.highlighted) ? Tokens.accent : Tokens.textMuted
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: terminalMenuItem.text
                    customSize: Constants.sizeSm
                    font.bold: terminalMenuItem.hovered || terminalMenuItem.highlighted
                    color: !terminalMenuItem.enabled ? Tokens.textMuted
                         : (terminalMenuItem.hovered || terminalMenuItem.highlighted ? Tokens.accent : Tokens.textPrimary)
                    elide: Text.ElideRight
                }
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: terminalMenuItem.down ? Tokens.surfaceAccentStrong
                     : (terminalMenuItem.hovered || terminalMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: terminalMenuItem.hovered || terminalMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }

            onTriggered: {
                if (appContextMenu.targetApp)
                    root.launchApp(appContextMenu.targetApp.exec, true, appContextMenu.targetApp.id, appContextMenu.targetApp);
            }
        }

        MenuSeparator {
            visible: !appContextMenu.isSpecialRow
            height: visible ? implicitHeight : 0

            contentItem: Rectangle {
                implicitHeight: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }
        }

        MenuItem {
            id: pinMenuItem

            visible: !appContextMenu.isSpecialRow
            height: visible ? implicitHeight : 0
            hoverEnabled: true
            implicitHeight: 34
            text: appContextMenu.isPinned ? "Unpin from Favorites" : "Pin to Favorites"

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm
                anchors.rightMargin: Constants.sizeSm
                spacing: Constants.sizeXs

                SvgIcon {
                    icon: appContextMenu.isPinned ? "pixel-star-filled" : "pixel-star"
                    crisp: true
                    iconSize: 14
                    flat: true
                    iconColor: appContextMenu.isPinned || pinMenuItem.hovered || pinMenuItem.highlighted ? Tokens.accent : Tokens.textMuted
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: pinMenuItem.text
                    customSize: Constants.sizeSm
                    font.bold: pinMenuItem.hovered || pinMenuItem.highlighted
                    color: !pinMenuItem.enabled ? Tokens.textMuted
                         : (pinMenuItem.hovered || pinMenuItem.highlighted ? Tokens.accent : Tokens.textPrimary)
                    elide: Text.ElideRight
                }
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: pinMenuItem.down ? Tokens.surfaceAccentStrong
                     : (pinMenuItem.hovered || pinMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: pinMenuItem.hovered || pinMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }

            onTriggered: {
                if (appContextMenu.targetApp) {
                    SettingsService.toggleLauncherPin(appContextMenu.targetApp.id);
                    root.updateCategoryCounts();
                    root.filterApps(searchField.text);
                }
            }
        }

        MenuSeparator {
            visible: appContextMenu.hasActions
            height: visible ? implicitHeight : 0

            contentItem: Rectangle {
                implicitHeight: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }
        }

        Repeater {
            model: (appContextMenu.targetApp && appContextMenu.targetApp.actions) ? appContextMenu.targetApp.actions : []

            delegate: MenuItem {
                text: modelData.name
                onTriggered: {
                    if (appContextMenu.targetApp)
                        root.launchApp(modelData.exec, false, appContextMenu.targetApp.id, appContextMenu.targetApp);
                }
            }
        }
    }

    Process {
        id: appLauncher

        workingDirectory: Quickshell.env("HOME") || ""
    }
}
