import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Services
pragma Singleton

Item {
    id: root

    property bool editMode: false
    property int activeDragCount: 0
    property var calendarNotes: ({})
    property bool loaded: false
    property bool stickySavePending: false
    property bool calendarSavePending: false

    readonly property int maxStickyNotes: 6
    readonly property alias stickyNotesModel: notesModel
    readonly property int noteCount: notesModel.count
    readonly property string stickyNotesPath: XdgPaths.stateDir + "/desktop_sticky_notes.json"
    readonly property string calendarNotesPath: XdgPaths.stateDir + "/desktop_calendar_notes.json"

    ListModel {
        id: notesModel
    }

    function defaultStarterNote() {
        return [{
            "id": "note-starter-1",
            "title": "Quick Tasks",
            "content": "- [ ] Explore Desktop & Widgets in Veyra Settings\n- [ ] Click + to add more sticky notes\n- [ ] Drag any widget to arrange your desktop",
            "mode": "checklist",
            "tint": "accent",
            "x": 56,
            "y": 274,
            "width": 270,
            "height": 224
        }];
    }

    function snap(val) {
        return SettingsService.desktopWidgetsSnapGrid
            ? Math.round(Number(val) / 16) * 16
            : Math.round(Number(val));
    }

    function nextId() {
        return "note-" + Date.now() + "-" + Math.floor(Math.random() * 10000);
    }

    function toModelItem(raw, idx) {
        const tints = ["accent", "complementary", "surface", "warm"];
        const mode = raw && raw.mode === "checklist" ? "checklist" : "note";
        const tint = raw && tints.indexOf(raw.tint) !== -1 ? raw.tint : "accent";
        return {
            "noteId": raw && raw.id ? String(raw.id) : ("note-" + idx + "-" + Date.now()),
            "title": raw && raw.title !== undefined ? String(raw.title) : ("Note " + (idx + 1)),
            "content": raw && raw.content !== undefined ? String(raw.content) : "",
            "mode": mode,
            "tint": tint,
            "posX": raw && Number.isFinite(Number(raw.x)) ? Math.max(0, Math.round(Number(raw.x))) : (56 + idx * 32),
            "posY": raw && Number.isFinite(Number(raw.y)) ? Math.max(0, Math.round(Number(raw.y))) : (274 + idx * 28),
            "noteWidth": raw && Number.isFinite(Number(raw.width)) ? Math.max(210, Math.min(460, Math.round(Number(raw.width)))) : 270,
            "noteHeight": raw && Number.isFinite(Number(raw.height)) ? Math.max(160, Math.min(480, Math.round(Number(raw.height)))) : 224
        };
    }

    function serializeNotes() {
        const out = [];
        for (let i = 0; i < notesModel.count; i++) {
            const it = notesModel.get(i);
            out.push({
                "id": it.noteId,
                "title": it.title,
                "content": it.content,
                "mode": it.mode,
                "tint": it.tint,
                "x": it.posX,
                "y": it.posY,
                "width": it.noteWidth,
                "height": it.noteHeight
            });
        }
        return out;
    }

    function scheduleStickySave() {
        if (XdgPaths.safeTestMode)
            return;
        stickySavePending = true;
        stickySaveTimer.restart();
    }

    function saveStickyNow() {
        if (XdgPaths.safeTestMode)
            return;
        stickySaveTimer.stop();
        if (stickySaveProc.running) {
            stickySavePending = true;
            return;
        }
        stickySavePending = false;
        stickySaveProc.stdinEnabled = true;
        stickySaveProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/write_text.py",
            root.stickyNotesPath,
            "600"
        ];
        stickySaveProc.running = true;
        stickySaveProc.write(JSON.stringify(serializeNotes()) + "\n");
        stickySaveProc.stdinEnabled = false;
    }

    function scheduleCalendarSave() {
        if (XdgPaths.safeTestMode)
            return;
        calendarSavePending = true;
        calendarSaveTimer.restart();
    }

    function saveCalendarNow() {
        if (XdgPaths.safeTestMode)
            return;
        calendarSaveTimer.stop();
        if (calendarSaveProc.running) {
            calendarSavePending = true;
            return;
        }
        calendarSavePending = false;
        calendarSaveProc.stdinEnabled = true;
        calendarSaveProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/write_text.py",
            root.calendarNotesPath,
            "600"
        ];
        calendarSaveProc.running = true;
        calendarSaveProc.write(JSON.stringify(root.calendarNotes) + "\n");
        calendarSaveProc.stdinEnabled = false;
    }

    function addStickyNote() {
        if (notesModel.count >= maxStickyNotes)
            return false;
        const idx = notesModel.count;
        const tints = ["accent", "complementary", "surface", "warm"];
        notesModel.append({
            "noteId": nextId(),
            "title": "Note " + (idx + 1),
            "content": "",
            "mode": "note",
            "tint": tints[idx % tints.length],
            "posX": snap(56 + idx * 32),
            "posY": snap(274 + idx * 28),
            "noteWidth": 270,
            "noteHeight": 224
        });
        scheduleStickySave();
        return true;
    }

    function updateStickyNote(noteId, patch) {
        if (!noteId || !patch)
            return;
        for (let i = 0; i < notesModel.count; i++) {
            const item = notesModel.get(i);
            if (item.noteId !== noteId)
                continue;
            let changed = false;
            if (patch.title !== undefined && String(patch.title) !== item.title) {
                notesModel.setProperty(i, "title", String(patch.title));
                changed = true;
            }
            if (patch.content !== undefined && String(patch.content) !== item.content) {
                notesModel.setProperty(i, "content", String(patch.content));
                changed = true;
            }
            if (patch.mode !== undefined && String(patch.mode) !== item.mode) {
                notesModel.setProperty(i, "mode", String(patch.mode));
                changed = true;
            }
            if (patch.tint !== undefined && String(patch.tint) !== item.tint) {
                notesModel.setProperty(i, "tint", String(patch.tint));
                changed = true;
            }
            if (patch.posX !== undefined) {
                const nx = Math.max(0, Math.round(Number(patch.posX)));
                if (nx !== item.posX) {
                    notesModel.setProperty(i, "posX", nx);
                    changed = true;
                }
            }
            if (patch.posY !== undefined) {
                const ny = Math.max(0, Math.round(Number(patch.posY)));
                if (ny !== item.posY) {
                    notesModel.setProperty(i, "posY", ny);
                    changed = true;
                }
            }
            if (patch.noteWidth !== undefined) {
                const nw = Math.max(210, Math.min(460, Math.round(Number(patch.noteWidth))));
                if (nw !== item.noteWidth) {
                    notesModel.setProperty(i, "noteWidth", nw);
                    changed = true;
                }
            }
            if (patch.noteHeight !== undefined) {
                const nh = Math.max(160, Math.min(480, Math.round(Number(patch.noteHeight))));
                if (nh !== item.noteHeight) {
                    notesModel.setProperty(i, "noteHeight", nh);
                    changed = true;
                }
            }
            if (changed)
                scheduleStickySave();
            return;
        }
    }

    function deleteStickyNote(noteId) {
        for (let i = 0; i < notesModel.count; i++) {
            if (notesModel.get(i).noteId === noteId) {
                notesModel.remove(i);
                saveStickyNow();
                return;
            }
        }
    }

    function clearEmptyNotes() {
        let removed = false;
        for (let i = notesModel.count - 1; i >= 0; i--) {
            if (String(notesModel.get(i).content || "").trim() === "") {
                notesModel.remove(i);
                removed = true;
            }
        }
        if (removed)
            saveStickyNow();
    }

    function setCalendarNote(dateKey, text) {
        if (!dateKey)
            return;
        const trimmed = String(text || "").trim();
        const next = Object.assign({}, calendarNotes || {});
        if (trimmed === "") {
            if (next[dateKey] === undefined)
                return;
            delete next[dateKey];
        } else {
            if (next[dateKey] === trimmed)
                return;
            next[dateKey] = trimmed;
        }
        calendarNotes = next;
        scheduleCalendarSave();
    }

    function resetLayout(screenWidth, screenHeight) {
        const w = Number(screenWidth) > 0 ? Number(screenWidth) : 1920;
        SettingsService.desktopClockX = 56;
        SettingsService.desktopClockY = 76;
        SettingsService.desktopCalendarX = Math.max(56, Math.round(w - 340));
        SettingsService.desktopCalendarY = 76;

        for (let i = 0; i < notesModel.count; i++) {
            notesModel.setProperty(i, "posX", snap(56 + i * 32));
            notesModel.setProperty(i, "posY", snap(274 + i * 28));
        }
        if (notesModel.count > 0)
            saveStickyNow();
    }

    Component.onCompleted: {
        stickyLoadProc.running = true;
        calendarLoadProc.running = true;
    }

    Timer {
        id: stickySaveTimer

        interval: 300
        repeat: false
        onTriggered: root.saveStickyNow()
    }

    Timer {
        id: calendarSaveTimer

        interval: 300
        repeat: false
        onTriggered: root.saveCalendarNow()
    }

    Process {
        id: stickyLoadProc

        command: ["sh", "-c", "if [ -f \"$1\" ]; then cat -- \"$1\"; else printf '__MISSING__'; fi", "veyra-dw-load", root.stickyNotesPath]
        stdout: StdioCollector { id: stickyLoadOut }
        onExited: (exitCode) => {
            notesModel.clear();
            const raw = stickyLoadOut.text.trim();
            if (exitCode === 0 && raw === "__MISSING__") {
                const starter = root.defaultStarterNote();
                for (let i = 0; i < starter.length; i++)
                    notesModel.append(root.toModelItem(starter[i], i));
                root.scheduleStickySave();
            } else if (exitCode === 0 && raw !== "") {
                try {
                    const parsed = JSON.parse(raw);
                    if (Array.isArray(parsed)) {
                        for (let i = 0; i < parsed.length && i < root.maxStickyNotes; i++)
                            notesModel.append(root.toModelItem(parsed[i], i));
                    }
                } catch (e) {
                    console.warn("DesktopWidgetsService: failed to parse sticky notes:", e);
                }
            }
            root.loaded = true;
        }
    }

    Process {
        id: calendarLoadProc

        command: ["sh", "-c", "if [ -f \"$1\" ]; then cat -- \"$1\"; else printf '{}'; fi", "veyra-dw-cal-load", root.calendarNotesPath]
        stdout: StdioCollector { id: calendarLoadOut }
        onExited: (exitCode) => {
            const raw = calendarLoadOut.text.trim();
            if (exitCode === 0 && raw !== "") {
                try {
                    const parsed = JSON.parse(raw);
                    if (parsed && typeof parsed === "object" && !Array.isArray(parsed))
                        root.calendarNotes = parsed;
                } catch (e) {
                    console.warn("DesktopWidgetsService: failed to parse calendar notes:", e);
                    root.calendarNotes = {};
                }
            }
        }
    }

    Process {
        id: stickySaveProc

        onExited: {
            if (root.stickySavePending)
                stickySaveTimer.restart();
        }
    }

    Process {
        id: calendarSaveProc

        onExited: {
            if (root.calendarSavePending)
                calendarSaveTimer.restart();
        }
    }
}
