import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Widgets.SystemTray as STray

// Compact Neo-Cartoon overview for Super+Tab / Island clock pill:
// scrollable workspace rows with live window previews, drag-and-drop moves,
// quick window controls, active/media badges, right-click action bar, and tray footer.
Item {
    id: root

    property var widget: null
    property alias initialFocusItem: root
    property int selectedWsIndex: 0
    property int selectedAppIndex: -1
    property var draggedApp: null
    property real dragX: 0
    property real dragY: 0
    property string dragHoverWsKey: ""
    property var contextApp: null
    property bool _destroying: false

    readonly property int maxWsListHeight: 296
    readonly property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property string activeWsName: Hyprland.focusedWorkspace ? String(Hyprland.focusedWorkspace.name || "") : ""
    readonly property bool isGamingActive: activeWsName === "gaming"
    readonly property var workspaceModel: {
        const groups = {};
        const gamingApps = [];
        const rawApps = [];
        const tops = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        for (let i = 0; i < tops.length; i++) {
            const top = tops[i];
            if (!top || !top.workspace)
                continue;

            const wsName = String(top.workspace.name || "");
            if (wsName.startsWith("special:"))
                continue;

            const isGamingTop = (wsName === "gaming");
            if (!isGamingTop && top.workspace.id <= 0)
                continue;

            const wsId = isGamingTop ? -1 : top.workspace.id;
            const wsKey = isGamingTop ? "name:gaming" : ("id:" + top.workspace.id);
            const wsLabel = isGamingTop ? "Gaming" : ("WS " + top.workspace.id);
            const wsTarget = isGamingTop ? "name:gaming" : String(top.workspace.id);
            const ipc = top.lastIpcObject || {};
            const cls = (top.wayland && top.wayland.appId) ? top.wayland.appId : (ipc["class"] || "");
            const title = top.title || cls;
            let address = String(top.address || "");
            if (address !== "" && !address.startsWith("0x"))
                address = "0x" + address;

            const entry = {
                "address": address,
                "cls": cls,
                "title": title,
                "wayland": top.wayland || root.findWaylandToplevel(address),
                "wsId": wsId,
                "wsKey": wsKey,
                "wsLabel": wsLabel,
                "wsTarget": wsTarget,
                "isGaming": isGamingTop,
                "floating": Boolean(ipc.floating),
                "pinned": Boolean(ipc.pinned),
                "fullscreen": Number(ipc.fullscreen || 0) > 0,
                "isActive": (ipc.focusHistoryID === 0) || Boolean(top.activated),
                "isPlayingMedia": false
            };

            rawApps.push(entry);
            if (isGamingTop) {
                gamingApps.push(entry);
            } else {
                if (!groups[top.workspace.id])
                    groups[top.workspace.id] = [];
                groups[top.workspace.id].push(entry);
            }
        }

        // Reactive dependency on MprisService playback state & metadata
        const playingAddr = (MprisService.isPlaying && MprisService.activePlayer)
            ? root.matchMediaAddress(rawApps)
            : "";
        if (playingAddr !== "") {
            for (let i = 0; i < rawApps.length; i++) {
                if (rawApps[i].address === playingAddr) {
                    rawApps[i].isPlayingMedia = true;
                    break;
                }
            }
        }

        if (!isGamingActive && activeWsId > 0 && !groups[activeWsId])
            groups[activeWsId] = [];

        const rows = Object.keys(groups).map((k) => parseInt(k, 10)).sort((a, b) => a - b).map((id) => ({
            "id": id,
            "key": "id:" + id,
            "target": String(id),
            "isGaming": false,
            "label": String(id),
            "active": !isGamingActive && id === activeWsId,
            "apps": groups[id]
        }));

        rows.push({
            "id": -1,
            "key": "name:gaming",
            "target": "name:gaming",
            "isGaming": true,
            "label": "Gaming",
            "active": isGamingActive,
            "apps": gamingApps
        });
        return rows;
    }
    readonly property int nextEmptyWsId: {
        const list = root.workspaceModel || [];
        const used = {};
        for (let i = 0; i < list.length; i++) {
            if (!list[i].isGaming && list[i].id > 0)
                used[list[i].id] = true;
        }
        let candidate = 1;
        while (used[candidate])
            candidate++;
        return candidate;
    }
    readonly property int totalWindowCount: {
        const list = root.workspaceModel || [];
        let count = 0;
        for (let i = 0; i < list.length; i++)
            count += (list[i].apps ? list[i].apps.length : 0);
        return count;
    }

    function matchMediaAddress(rawApps) {
        if (!MprisService.isPlaying || !MprisService.activePlayer || !rawApps || rawApps.length === 0)
            return "";
        const player = MprisService.activePlayer;
        const track = String(player.trackTitle || "").trim().toLowerCase();
        const identity = String(player.identity || "").trim().toLowerCase();
        const dbusRaw = String(player.dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./i, "");
        const dbus = dbusRaw.split(".")[0].trim().toLowerCase();

        // Pass 1: exact track title match (pinpoints the active browser tab or player window)
        if (track.length >= 3) {
            for (let i = 0; i < rawApps.length; i++) {
                const title = String(rawApps[i].title || "").toLowerCase();
                if (rawApps[i].address && title.includes(track))
                    return rawApps[i].address;
            }
        }
        // Pass 2: fallback to player class / title matching dbus name or identity
        for (let i = 0; i < rawApps.length; i++) {
            const cls = String(rawApps[i].cls || "").toLowerCase();
            const title = String(rawApps[i].title || "").toLowerCase();
            if (!rawApps[i].address)
                continue;
            if ((dbus.length >= 3 && (cls.includes(dbus) || title.includes(dbus)))
                    || (identity.length >= 3 && (cls.includes(identity) || title.includes(identity)))) {
                return rawApps[i].address;
            }
        }
        return "";
    }

    function findWaylandToplevel(address) {
        if (!ToplevelManager.toplevels || !ToplevelManager.toplevels.values)
            return null;
        const list = ToplevelManager.toplevels.values;
        for (let i = 0; i < list.length; i++) {
            const t = list[i];
            if (!t || !t.HyprlandToplevel)
                continue;
            const raw = String(t.HyprlandToplevel.address || "");
            const norm = raw.startsWith("0x") ? raw : ("0x" + raw);
            if (norm === address)
                return t;
        }
        return null;
    }

    function iconFor(cls) {
        const name = (cls || "").toString();
        if (name === "")
            return Quickshell.iconPath("application-x-executable", true) || "";

        const entry = DesktopEntries.heuristicLookup(name);
        if (entry && entry.icon) {
            if (entry.icon.startsWith("/"))
                return "file://" + entry.icon;

            const p = Quickshell.iconPath(entry.icon, true);
            if (p)
                return p;
        }
        return Quickshell.iconPath(name.toLowerCase(), true) || Quickshell.iconPath("application-x-executable", true) || "";
    }

    function isValidAddress(address) {
        return /^0x[0-9a-f]+$/i.test(String(address || ""));
    }

    function scheduleRefresh() {
        Hyprland.refreshToplevels();
        refreshTimer.restart();
    }

    function closeSelf() {
        root.draggedApp = null;
        root.dragHoverWsKey = "";
        root.contextApp = null;
        AppState.closeWidget("islandOverview");
    }

    function focusWorkspaceTarget(target) {
        const t = String(target || "");
        if (t === "name:gaming") {
            Hyprland.dispatch('hl.dsp.focus({ workspace = "name:gaming" })');
        } else {
            const n = parseInt(t, 10);
            if (isNaN(n) || n <= 0)
                return;
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + n + " })");
        }
        closeSelf();
    }

    function focusWindow(address) {
        if (root.isValidAddress(address))
            Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + address + "\" })");

        closeSelf();
    }

    function moveWindowToWorkspaceTarget(address, target) {
        if (!root.isValidAddress(address))
            return;
        const t = String(target || "");
        if (t === "name:gaming") {
            Hyprland.dispatch('hl.dsp.window.move({ workspace = "name:gaming", silent = true, window = "address:' + address + '" })');
        } else {
            const n = parseInt(t, 10);
            if (isNaN(n) || n <= 0)
                return;
            Hyprland.dispatch('hl.dsp.window.move({ workspace = ' + n + ', silent = true, window = "address:' + address + '" })');
        }
        root.scheduleRefresh();
    }

    function closeWindow(address) {
        if (!root.isValidAddress(address))
            return;
        Hyprland.dispatch('hl.dsp.window.close({ window = "address:' + address + '" })');
        if (root.contextApp && root.contextApp.address === address)
            root.contextApp = null;
        root.scheduleRefresh();
    }

    function toggleFloatWindow(address) {
        if (!root.isValidAddress(address))
            return;
        Hyprland.dispatch('hl.dsp.window.float({ action = "toggle", window = "address:' + address + '" })');
        root.scheduleRefresh();
    }

    function togglePinWindow(address, isFloating, isPinned) {
        if (!root.isValidAddress(address))
            return;
        if (!isPinned && !isFloating)
            Hyprland.dispatch('hl.dsp.window.float({ action = "set", window = "address:' + address + '" })');
        Hyprland.dispatch('hl.dsp.window.pin({ window = "address:' + address + '" })');
        root.scheduleRefresh();
    }

    function selectedApp() {
        const list = root.workspaceModel || [];
        if (list.length === 0 || root.selectedAppIndex < 0)
            return null;
        const wsIdx = Math.max(0, Math.min(root.selectedWsIndex, list.length - 1));
        const apps = list[wsIdx].apps || [];
        if (root.selectedAppIndex >= apps.length)
            return null;
        return apps[root.selectedAppIndex];
    }

    function moveSelectedAppByDelta(delta) {
        const app = root.selectedApp();
        if (!app)
            return;
        const list = root.workspaceModel || [];
        if (list.length === 0)
            return;
        const wsIdx = Math.max(0, Math.min(root.selectedWsIndex, list.length - 1));
        let target = "";
        let targetKey = "";
        if (delta > 0) {
            if (wsIdx >= list.length - 1) {
                target = String(root.nextEmptyWsId);
                targetKey = "id:" + root.nextEmptyWsId;
            } else {
                target = list[wsIdx + 1].target;
                targetKey = list[wsIdx + 1].key;
            }
        } else if (delta < 0) {
            if (wsIdx > 0) {
                target = list[wsIdx - 1].target;
                targetKey = list[wsIdx - 1].key;
            }
        }
        if (target !== "" && targetKey !== app.wsKey)
            root.moveWindowToWorkspaceTarget(app.address, target);
    }

    function shiftedDigitKey(key) {
        switch (key) {
        case Qt.Key_Exclam: return 1;
        case Qt.Key_At: return 2;
        case Qt.Key_NumberSign: return 3;
        case Qt.Key_Dollar: return 4;
        case Qt.Key_Percent: return 5;
        case Qt.Key_AsciiCircum: return 6;
        case Qt.Key_Ampersand: return 7;
        case Qt.Key_Asterisk: return 8;
        case Qt.Key_ParenLeft: return 9;
        default: return 0;
        }
    }

    function updateDragTarget(rx, ry) {
        const flickTop = wsFlick.mapToItem(root, 0, 0);
        const insideFlick = rx >= flickTop.x && rx <= flickTop.x + wsFlick.width
            && ry >= flickTop.y && ry <= flickTop.y + wsFlick.height;
        if (insideFlick) {
            for (let i = 0; i < wsRepeater.count; i++) {
                const rowItem = wsRepeater.itemAt(i);
                if (!rowItem)
                    continue;
                const pt = rowItem.mapToItem(root, 0, 0);
                if (rx >= pt.x && rx <= pt.x + rowItem.width
                        && ry >= pt.y && ry <= pt.y + rowItem.height) {
                    const ws = root.workspaceModel[i];
                    root.dragHoverWsKey = ws ? ws.key : "";
                    return;
                }
            }
        }
        const nwPt = newWsRow.mapToItem(root, 0, 0);
        if (rx >= nwPt.x && rx <= nwPt.x + newWsRow.width
                && ry >= nwPt.y && ry <= nwPt.y + newWsRow.height) {
            root.dragHoverWsKey = "__new__";
            return;
        }
        root.dragHoverWsKey = "";
    }

    function syncSelectionToActive() {
        const list = root.workspaceModel || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].active) {
                root.selectedWsIndex = i;
                root.selectedAppIndex = list[i].apps.length > 0 ? 0 : -1;
                return;
            }
        }
        root.selectedWsIndex = 0;
        root.selectedAppIndex = (list.length > 0 && list[0].apps.length > 0) ? 0 : -1;
    }

    function stepWorkspace(delta) {
        const list = root.workspaceModel || [];
        if (list.length === 0)
            return;
        const nextWs = (root.selectedWsIndex + delta + list.length) % list.length;
        root.selectedWsIndex = nextWs;
        root.selectedAppIndex = list[nextWs].apps.length > 0 ? 0 : -1;
    }

    function stepItem(delta) {
        const list = root.workspaceModel || [];
        if (list.length === 0)
            return;
        const wsIdx = Math.max(0, Math.min(root.selectedWsIndex, list.length - 1));
        const apps = list[wsIdx].apps || [];
        if (apps.length > 0) {
            const nextApp = root.selectedAppIndex + delta;
            if (nextApp >= 0 && nextApp < apps.length) {
                root.selectedAppIndex = nextApp;
                return;
            }
        }
        const nextWs = (wsIdx + delta + list.length) % list.length;
        root.selectedWsIndex = nextWs;
        const nextApps = list[nextWs].apps || [];
        root.selectedAppIndex = nextApps.length > 0 ? (delta > 0 ? 0 : nextApps.length - 1) : -1;
    }

    function activateSelected() {
        const list = root.workspaceModel || [];
        if (list.length === 0)
            return;
        const wsIdx = Math.max(0, Math.min(root.selectedWsIndex, list.length - 1));
        const ws = list[wsIdx];
        if (root.selectedAppIndex >= 0 && root.selectedAppIndex < ws.apps.length)
            root.focusWindow(ws.apps[root.selectedAppIndex].address);
        else
            root.focusWorkspaceTarget(ws.target);
    }

    function ensureSelectedWorkspaceVisible() {
        const item = wsRepeater.itemAt(root.selectedWsIndex);
        if (!item || wsFlick.height <= 0)
            return;
        const maxY = Math.max(0, wsFlick.contentHeight - wsFlick.height);
        if (item.y < wsFlick.contentY)
            wsFlick.contentY = Math.max(0, item.y);
        else if (item.y + item.height > wsFlick.contentY + wsFlick.height)
            wsFlick.contentY = Math.min(maxY, item.y + item.height - wsFlick.height);
    }

    implicitWidth: 468
    implicitHeight: mainCol.implicitHeight
    focus: true

    Timer {
        id: refreshTimer

        interval: 140
        repeat: false
        onTriggered: {
            if (root && !root._destroying)
                Hyprland.refreshToplevels();
        }
    }

    Component.onDestruction: _destroying = true

    onSelectedWsIndexChanged: Qt.callLater(() => {
        if (root && !root._destroying && typeof root.ensureSelectedWorkspaceVisible === "function")
            root.ensureSelectedWorkspaceVisible();
    })

    onWorkspaceModelChanged: {
        const list = root.workspaceModel || [];
        if (list.length === 0) {
            root.selectedWsIndex = 0;
            root.selectedAppIndex = -1;
            root.contextApp = null;
            return;
        }
        if (root.selectedWsIndex >= list.length)
            root.selectedWsIndex = list.length - 1;
        const apps = list[root.selectedWsIndex].apps || [];
        if (apps.length === 0)
            root.selectedAppIndex = -1;
        else if (root.selectedAppIndex >= apps.length)
            root.selectedAppIndex = apps.length - 1;

        // Keep right-click context bar metadata fresh or dismiss if window closed
        if (root.contextApp && root.contextApp.address) {
            let found = null;
            for (let i = 0; i < list.length && !found; i++) {
                const wsApps = list[i].apps || [];
                for (let j = 0; j < wsApps.length; j++) {
                    if (wsApps[j].address === root.contextApp.address) {
                        found = wsApps[j];
                        break;
                    }
                }
            }
            if (found) {
                root.contextApp = {
                    "address": found.address,
                    "cls": found.cls,
                    "title": found.title,
                    "wsId": found.wsId,
                    "wsKey": found.wsKey,
                    "wsLabel": found.wsLabel,
                    "wsTarget": found.wsTarget,
                    "isGaming": found.isGaming,
                    "floating": found.floating,
                    "pinned": found.pinned,
                    "fullscreen": found.fullscreen
                };
            } else {
                root.contextApp = null;
            }
        }
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        syncSelectionToActive();
        root.forceActiveFocus();
        Qt.callLater(() => {
            if (root && !root._destroying && typeof root.ensureSelectedWorkspaceVisible === "function")
                root.ensureSelectedWorkspaceVisible();
        });
    }

    Keys.onPressed: function(event) {
        const hasShift = Boolean(event.modifiers & Qt.ShiftModifier);
        const digit = (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) ? (event.key - Qt.Key_0) : 0;
        const shiftedDigit = root.shiftedDigitKey(event.key);

        if (event.key === Qt.Key_Escape) {
            if (root.draggedApp) {
                root.draggedApp = null;
                root.dragHoverWsKey = "";
            } else if (root.contextApp) {
                root.contextApp = null;
            } else {
                root.closeSelf();
            }
            event.accepted = true;
        } else if (hasShift && event.key === Qt.Key_Down) {
            root.moveSelectedAppByDelta(1);
            event.accepted = true;
        } else if (hasShift && event.key === Qt.Key_Up) {
            root.moveSelectedAppByDelta(-1);
            event.accepted = true;
        } else if (shiftedDigit > 0 || (hasShift && digit > 0)) {
            const target = shiftedDigit > 0 ? shiftedDigit : digit;
            const app = root.selectedApp();
            if (app && app.wsKey !== ("id:" + target))
                root.moveWindowToWorkspaceTarget(app.address, target);
            event.accepted = true;
        } else if (!hasShift && digit > 0) {
            root.focusWorkspaceTarget(digit);
            event.accepted = true;
        } else if (event.key === Qt.Key_G) {
            const app = root.selectedApp();
            if (app && app.wsKey !== "name:gaming")
                root.moveWindowToWorkspaceTarget(app.address, "name:gaming");
            else if (!app)
                root.focusWorkspaceTarget("name:gaming");
            event.accepted = true;
        } else if (event.key === Qt.Key_N) {
            const app = root.selectedApp();
            if (app)
                root.moveWindowToWorkspaceTarget(app.address, root.nextEmptyWsId);
            event.accepted = true;
        } else if (event.key === Qt.Key_Delete || event.key === Qt.Key_X) {
            const app = root.selectedApp();
            if (app)
                root.closeWindow(app.address);
            event.accepted = true;
        } else if (event.key === Qt.Key_F) {
            const app = root.selectedApp();
            if (app)
                root.toggleFloatWindow(app.address);
            event.accepted = true;
        } else if (event.key === Qt.Key_P) {
            const app = root.selectedApp();
            if (app)
                root.togglePinWindow(app.address, app.floating, app.pinned);
            event.accepted = true;
        } else if (event.key === Qt.Key_Down) {
            root.stepWorkspace(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up) {
            root.stepWorkspace(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
            root.stepItem(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
            root.stepItem(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.activateSelected();
            event.accepted = true;
        }
    }

    ColumnLayout {
        id: mainCol

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 8

        // ── Compact Neo-Cartoon Header ──────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 24
            spacing: 6

            SvgIcon {
                icon: "pixel-window"
                crisp: true
                iconSize: 15
                iconColor: Tokens.accent
                flat: true
            }

            ThemedText {
                text: "Overview"
                customSize: 14
                font.bold: true
                color: Tokens.textPrimary
            }

            Rectangle {
                implicitWidth: statText.implicitWidth + 12
                implicitHeight: 20
                radius: Tokens.radiusSm
                color: Tokens.surfaceAccentWarm
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive

                ThemedText {
                    id: statText

                    anchors.centerIn: parent
                    text: root.workspaceModel.length + " WS · " + root.totalWindowCount + (root.totalWindowCount === 1 ? " WIN" : " WINS")
                    customSize: 9
                    font.bold: true
                    font.letterSpacing: 0.5
                    color: Tokens.accent
                }
            }

            Item {
                Layout.fillWidth: true
            }

            Row {
                spacing: 3

                KeycapBadge { compact: true; text: "Tab" }
                KeycapBadge { compact: true; text: "⇧↑↓" }
                KeycapBadge { compact: true; text: "F/P/Del" }
                KeycapBadge { compact: true; text: "Esc" }
            }
        }

        // ── Scrollable Workspaces List ──────────────────────────────
        Flickable {
            id: wsFlick

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Math.min(wsColumn.implicitHeight, root.maxWsListHeight)
            contentWidth: width
            contentHeight: wsColumn.implicitHeight
            flickableDirection: Flickable.VerticalFlick
            interactive: contentHeight > height && root.draggedApp === null
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            ColumnLayout {
                id: wsColumn

                width: wsFlick.width
                spacing: 6

                Repeater {
                    id: wsRepeater

                    model: root.workspaceModel

                    delegate: Item {
                        id: wsRow

                        required property var modelData
                        required property int index
                        readonly property bool isSelectedRow: root.selectedWsIndex === index
                        readonly property bool isDropTarget: root.draggedApp !== null
                            && root.dragHoverWsKey === wsRow.modelData.key
                            && root.draggedApp.sourceWsKey !== wsRow.modelData.key

                        function ensureSelectedAppVisible() {
                            if (!wsRow.isSelectedRow || root.selectedAppIndex < 0)
                                return;
                            const item = appRepeater.itemAt(root.selectedAppIndex);
                            if (!item || appFlick.width <= 0)
                                return;
                            const maxX = Math.max(0, appFlick.contentWidth - appFlick.width);
                            if (item.x < appFlick.contentX)
                                appFlick.contentX = Math.max(0, item.x);
                            else if (item.x + item.width > appFlick.contentX + appFlick.width)
                                appFlick.contentX = Math.min(maxX, item.x + item.width - appFlick.width);
                        }

                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: modelData.apps.length > 0 ? 68 : 38

                        // Stationary hitbox behind the face so child window cards win priority
                        MouseArea {
                            id: wsMouse

                            z: 0
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.focusWorkspaceTarget(wsRow.modelData.target)
                        }

                        // Hard-offset Neo-Cartoon shadow
                        Rectangle {
                            z: 0
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        // Push-down workspace row face (100% opaque surface)
                        Rectangle {
                            id: wsFace

                            z: 1
                            x: 0
                            y: wsMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: wsRow.isDropTarget
                                ? Tokens.surfaceAccentStrong
                                : (wsRow.isSelectedRow
                                    ? Tokens.surfaceAccentStrong
                                    : (wsRow.modelData.active
                                        ? Tokens.surfaceAccentWarm
                                        : (wsMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)))
                            border.width: Tokens.outlineWidth
                            border.color: wsRow.isDropTarget
                                ? Tokens.outlineActive
                                : (wsRow.isSelectedRow
                                    ? Tokens.outlineActive
                                    : (wsRow.modelData.active
                                        ? Tokens.outlineStrong
                                        : (wsMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle)))

                            Behavior on y {
                                NumberAnimation {
                                    duration: Tokens.pressDuration
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: Constants.animFast
                                }
                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Constants.animFast
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                anchors.topMargin: 4
                                anchors.bottomMargin: 4
                                spacing: 8

                                // Chunky workspace number badge
                                Item {
                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter

                                    Rectangle {
                                        x: 0
                                        y: 2
                                        width: 26
                                        height: 26
                                        radius: Tokens.radiusSm
                                        color: Tokens.hardShadowColor
                                    }

                                    Rectangle {
                                        x: 0
                                        y: 0
                                        width: 26
                                        height: 26
                                        radius: Tokens.radiusSm
                                        color: (wsRow.modelData.active || wsRow.isDropTarget)
                                            ? Tokens.accent
                                            : (wsRow.isSelectedRow ? Tokens.surfaceAccentWarm : Tokens.surface2)
                                        border.width: Tokens.outlineWidth
                                        border.color: (wsRow.modelData.active || wsRow.isDropTarget)
                                            ? Tokens.outlineContrast
                                            : (wsRow.isSelectedRow ? Tokens.outlineActive : Tokens.outlineSubtle)

                                        ThemedText {
                                            visible: !wsRow.modelData.isGaming
                                            anchors.centerIn: parent
                                            text: wsRow.modelData.id
                                            customSize: 11
                                            font.bold: true
                                            color: (wsRow.modelData.active || wsRow.isDropTarget) ? Tokens.surface0 : Tokens.textPrimary
                                        }

                                        SvgIcon {
                                            visible: wsRow.modelData.isGaming
                                            anchors.centerIn: parent
                                            icon: "pixel-gamepad"
                                            crisp: true
                                            iconSize: 13
                                            iconColor: (wsRow.modelData.active || wsRow.isDropTarget) ? Tokens.surface0 : Tokens.accent
                                            flat: true
                                        }
                                    }
                                }

                                // Horizontal app preview chips strip
                                Flickable {
                                    id: appFlick

                                    visible: wsRow.modelData.apps.length > 0
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 55
                                    Layout.alignment: Qt.AlignVCenter
                                    contentWidth: appRow.implicitWidth
                                    contentHeight: height
                                    flickableDirection: Flickable.HorizontalFlick
                                    interactive: contentWidth > width && root.draggedApp === null
                                    boundsBehavior: Flickable.StopAtBounds
                                    clip: true

                                    onWidthChanged: wsRow.ensureSelectedAppVisible()

                                    Connections {
                                        target: root
                                        function onSelectedAppIndexChanged() {
                                            wsRow.ensureSelectedAppVisible();
                                        }
                                        function onSelectedWsIndexChanged() {
                                            if (wsRow.isSelectedRow)
                                                wsRow.ensureSelectedAppVisible();
                                        }
                                    }

                                    Row {
                                        id: appRow

                                        spacing: 6
                                        height: parent.height

                                        Repeater {
                                            id: appRepeater

                                            model: wsRow.modelData.apps

                                            delegate: Item {
                                                id: appChip

                                                required property var modelData
                                                required property int index
                                                readonly property bool isSelectedApp: wsRow.isSelectedRow && root.selectedAppIndex === index
                                                readonly property bool isContextApp: root.contextApp !== null && root.contextApp.address === modelData.address
                                                readonly property bool isBeingDragged: root.draggedApp !== null && root.draggedApp.address === modelData.address
                                                readonly property string statusBadgeText: modelData.pinned
                                                    ? "PIN"
                                                    : (modelData.floating
                                                        ? "FLT"
                                                        : (modelData.fullscreen
                                                            ? "FULL"
                                                            : (modelData.isActive ? "HERE" : "")))

                                                width: 88
                                                height: 55
                                                opacity: appChip.isBeingDragged ? 0.35 : 1

                                                // Hard-offset shadow
                                                Rectangle {
                                                    z: 0
                                                    x: 0
                                                    y: Tokens.buttonShadowOffset
                                                    width: parent.width
                                                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                                    radius: Tokens.radiusSm
                                                    color: Tokens.hardShadowColor
                                                }

                                                // Push-down card face (crisp, no scale squish)
                                                Item {
                                                    id: appFace

                                                    z: 1
                                                    x: 0
                                                    y: (appMouse.pressed && !appMouse.didDrag) ? Tokens.pressShiftY : 0
                                                    width: parent.width
                                                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)

                                                    Behavior on y {
                                                        NumberAnimation {
                                                            duration: Tokens.pressDuration
                                                            easing.type: Easing.OutCubic
                                                        }
                                                    }

                                                    ClippingRectangle {
                                                        anchors.fill: parent
                                                        anchors.margins: Tokens.outlineWidth
                                                        radius: Math.max(0, Tokens.radiusSm - Tokens.outlineWidth)
                                                        color: (appChip.isSelectedApp || appChip.isContextApp || appMouse.containsMouse) ? Tokens.surfaceAccentWarm : Tokens.surface2

                                                        Rectangle {
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.top: parent.top
                                                            height: 31
                                                            color: Tokens.surface0

                                                            ScreencopyView {
                                                                anchors.fill: parent
                                                                anchors.margins: 1
                                                                captureSource: root.visible ? appChip.modelData.wayland : null
                                                                constraintSize: Qt.size(176, 98)
                                                                live: true
                                                            }

                                                            // Top-left state badge (PIN / FLT / FULL / HERE)
                                                            Rectangle {
                                                                z: 3
                                                                visible: appChip.statusBadgeText !== ""
                                                                x: 3
                                                                y: 3
                                                                implicitWidth: badgeLabel.implicitWidth + 6
                                                                implicitHeight: 11
                                                                radius: SettingsService.pixelModeEnabled ? 0 : 2
                                                                color: (appChip.modelData.pinned || (!appChip.modelData.floating && !appChip.modelData.fullscreen && appChip.modelData.isActive))
                                                                    ? Tokens.accent
                                                                    : (appChip.modelData.floating ? Tokens.surfaceAccentWarm : Tokens.surface0)
                                                                border.width: 1
                                                                border.color: (appChip.modelData.pinned || (!appChip.modelData.floating && !appChip.modelData.fullscreen && appChip.modelData.isActive))
                                                                    ? Tokens.outlineContrast
                                                                    : Tokens.outlineActive

                                                                ThemedText {
                                                                    id: badgeLabel

                                                                    anchors.centerIn: parent
                                                                    text: appChip.statusBadgeText
                                                                    customSize: 7
                                                                    font.bold: true
                                                                    font.letterSpacing: 0.4
                                                                    color: (appChip.modelData.pinned || (!appChip.modelData.floating && !appChip.modelData.fullscreen && appChip.modelData.isActive))
                                                                        ? Tokens.surface0
                                                                        : (appChip.modelData.floating ? Tokens.accent : Tokens.textPrimary)
                                                                }
                                                            }

                                                            // Bottom-right media playing badge
                                                            Rectangle {
                                                                z: 3
                                                                visible: appChip.modelData.isPlayingMedia
                                                                anchors.right: parent.right
                                                                anchors.bottom: parent.bottom
                                                                anchors.rightMargin: 3
                                                                anchors.bottomMargin: 3
                                                                width: 14
                                                                height: 14
                                                                radius: SettingsService.pixelModeEnabled ? 0 : 3
                                                                color: Tokens.surface0
                                                                border.width: 1
                                                                border.color: Tokens.outlineActive

                                                                SvgIcon {
                                                                    anchors.centerIn: parent
                                                                    icon: "pixel-music"
                                                                    crisp: true
                                                                    iconSize: 8
                                                                    iconColor: Tokens.accent
                                                                    flat: true
                                                                }
                                                            }
                                                        }

                                                        Rectangle {
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            y: 31
                                                            height: 1
                                                            color: (appChip.isSelectedApp || appChip.isContextApp || appMouse.containsMouse) ? Tokens.outlineActive : Tokens.outlineSubtle
                                                        }

                                                        RowLayout {
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.bottom: parent.bottom
                                                            anchors.leftMargin: 4
                                                            anchors.rightMargin: 4
                                                            height: 16
                                                            spacing: 3

                                                            // Active window pixel dot
                                                            Rectangle {
                                                                visible: appChip.modelData.isActive
                                                                Layout.preferredWidth: 5
                                                                Layout.preferredHeight: 5
                                                                Layout.alignment: Qt.AlignVCenter
                                                                radius: SettingsService.pixelModeEnabled ? 0 : 3
                                                                color: Tokens.accent
                                                            }

                                                            Image {
                                                                Layout.preferredWidth: 11
                                                                Layout.preferredHeight: 11
                                                                sourceSize: Qt.size(22, 22)
                                                                source: root.iconFor(appChip.modelData.cls)
                                                                smooth: true
                                                                asynchronous: true
                                                            }

                                                            ThemedText {
                                                                Layout.fillWidth: true
                                                                text: appChip.modelData.title || appChip.modelData.cls
                                                                customSize: 9
                                                                font.weight: (appChip.isSelectedApp || appChip.isContextApp || appMouse.containsMouse) ? Font.Bold : Font.Medium
                                                                color: (appChip.isSelectedApp || appChip.isContextApp || appMouse.containsMouse) ? Tokens.textPrimary : Tokens.textMuted
                                                                elide: Text.ElideRight
                                                                maximumLineCount: 1
                                                            }
                                                        }
                                                    }

                                                    // Sibling 2px Neo-Cartoon border overlay
                                                    Rectangle {
                                                        z: 2
                                                        anchors.fill: parent
                                                        radius: Tokens.radiusSm
                                                        color: "transparent"
                                                        border.width: Tokens.outlineWidth
                                                        border.color: (appChip.isSelectedApp || appChip.isContextApp || appMouse.containsMouse) ? Tokens.outlineActive : Tokens.outlineSubtle

                                                        Behavior on border.color {
                                                            ColorAnimation {
                                                                duration: Constants.animFast
                                                            }
                                                        }
                                                    }
                                                }

                                                // Stationary drag + left/middle/right-click hitbox
                                                MouseArea {
                                                    id: appMouse

                                                    property real pressX: 0
                                                    property real pressY: 0
                                                    property bool didDrag: false

                                                    z: 2
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                                    preventStealing: root.draggedApp !== null
                                                    cursorShape: appMouse.didDrag ? Qt.ClosedHandCursor : Qt.PointingHandCursor

                                                    onPressed: (mouse) => {
                                                        if (mouse.button === Qt.LeftButton) {
                                                            pressX = mouse.x;
                                                            pressY = mouse.y;
                                                            didDrag = false;
                                                        }
                                                    }

                                                    onPositionChanged: (mouse) => {
                                                        if (!(mouse.buttons & Qt.LeftButton))
                                                            return;
                                                        if (!didDrag && Math.hypot(mouse.x - pressX, mouse.y - pressY) > 10) {
                                                            didDrag = true;
                                                            root.contextApp = null;
                                                            root.draggedApp = {
                                                                "address": appChip.modelData.address,
                                                                "cls": appChip.modelData.cls,
                                                                "title": appChip.modelData.title,
                                                                "sourceWsKey": appChip.modelData.wsKey
                                                            };
                                                        }
                                                        if (didDrag) {
                                                            const pt = appMouse.mapToItem(root, mouse.x, mouse.y);
                                                            root.dragX = pt.x;
                                                            root.dragY = pt.y;
                                                            root.updateDragTarget(pt.x, pt.y);
                                                        }
                                                    }

                                                    onReleased: (mouse) => {
                                                        if (didDrag && root.draggedApp) {
                                                            const hoverKey = root.dragHoverWsKey;
                                                            const srcKey = root.draggedApp.sourceWsKey;
                                                            const addr = root.draggedApp.address;
                                                            root.draggedApp = null;
                                                            root.dragHoverWsKey = "";
                                                            didDrag = false;
                                                            if (hoverKey !== "" && hoverKey !== srcKey) {
                                                                const tgt = hoverKey === "__new__"
                                                                    ? String(root.nextEmptyWsId)
                                                                    : (hoverKey === "name:gaming" ? "name:gaming" : hoverKey.slice(3));
                                                                root.moveWindowToWorkspaceTarget(addr, tgt);
                                                            }
                                                            return;
                                                        }
                                                        if (mouse.button === Qt.LeftButton) {
                                                            root.focusWindow(appChip.modelData.address);
                                                        } else if (mouse.button === Qt.MiddleButton) {
                                                            root.closeWindow(appChip.modelData.address);
                                                        } else if (mouse.button === Qt.RightButton) {
                                                            if (root.contextApp && root.contextApp.address === appChip.modelData.address) {
                                                                root.contextApp = null;
                                                            } else {
                                                                root.contextApp = {
                                                                    "address": appChip.modelData.address,
                                                                    "cls": appChip.modelData.cls,
                                                                    "title": appChip.modelData.title,
                                                                    "wsId": appChip.modelData.wsId,
                                                                    "wsKey": appChip.modelData.wsKey,
                                                                    "wsLabel": appChip.modelData.wsLabel,
                                                                    "wsTarget": appChip.modelData.wsTarget,
                                                                    "isGaming": appChip.modelData.isGaming,
                                                                    "floating": appChip.modelData.floating,
                                                                    "pinned": appChip.modelData.pinned,
                                                                    "fullscreen": appChip.modelData.fullscreen
                                                                };
                                                            }
                                                        }
                                                    }

                                                    onCanceled: {
                                                        if (didDrag) {
                                                            root.draggedApp = null;
                                                            root.dragHoverWsKey = "";
                                                            didDrag = false;
                                                        }
                                                    }
                                                }

                                                // Top-right hover × close button (sibling above appMouse)
                                                Rectangle {
                                                    id: closeBtn

                                                    z: 4
                                                    visible: (appMouse.containsMouse || closeHover.containsMouse) && root.draggedApp === null
                                                    anchors.top: parent.top
                                                    anchors.right: parent.right
                                                    anchors.topMargin: 3
                                                    anchors.rightMargin: 3
                                                    width: 15
                                                    height: 15
                                                    radius: SettingsService.pixelModeEnabled ? 0 : 3
                                                    color: closeHover.containsMouse ? Tokens.danger : Tokens.surface0
                                                    border.width: 1
                                                    border.color: closeHover.containsMouse ? Tokens.dangerBorder : Tokens.outlineActive

                                                    SvgIcon {
                                                        anchors.centerIn: parent
                                                        icon: "pixel-close"
                                                        crisp: true
                                                        iconSize: 8
                                                        iconColor: closeHover.containsMouse ? Tokens.surface0 : Tokens.textPrimary
                                                        flat: true
                                                    }

                                                    MouseArea {
                                                        id: closeHover

                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.closeWindow(appChip.modelData.address)
                                                    }
                                                }

                                                ThemedTooltip {
                                                    visible: appMouse.containsMouse && !closeHover.containsMouse && root.draggedApp === null
                                                    text: appChip.modelData.title
                                                }
                                            }
                                        }
                                    }
                                }

                                // Empty workspace label
                                ThemedText {
                                    visible: wsRow.modelData.apps.length === 0
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    text: wsRow.modelData.isGaming
                                        ? (wsRow.isDropTarget ? "Drop into Gaming" : "Gaming workspace (empty)")
                                        : (wsRow.isDropTarget ? "Drop window here" : "Empty workspace")
                                    customSize: 11
                                    font.bold: wsRow.isDropTarget
                                    color: wsRow.isDropTarget ? Tokens.accent : Tokens.textMuted
                                }

                                // DROP badge while dragging over this row
                                Rectangle {
                                    visible: wsRow.isDropTarget
                                    Layout.preferredWidth: dropText.implicitWidth + 10
                                    Layout.preferredHeight: 20
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Tokens.radiusSm
                                    color: Tokens.accent
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineContrast

                                    ThemedText {
                                        id: dropText

                                        anchors.centerIn: parent
                                        text: "DROP"
                                        customSize: 8
                                        font.bold: true
                                        font.letterSpacing: 0.5
                                        color: Tokens.surface0
                                    }
                                }

                                // Compact window count badge
                                Rectangle {
                                    visible: wsRow.modelData.apps.length > 0 && !wsRow.isDropTarget
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Tokens.radiusSm
                                    color: wsRow.isSelectedRow
                                        ? Tokens.accent
                                        : (wsRow.modelData.active ? Tokens.surfaceAccentStrong : Tokens.surface2)
                                    border.width: Tokens.outlineWidth
                                    border.color: wsRow.isSelectedRow
                                        ? Tokens.outlineContrast
                                        : (wsRow.modelData.active ? Tokens.outlineActive : Tokens.outlineSubtle)

                                    ThemedText {
                                        anchors.centerIn: parent
                                        text: wsRow.modelData.apps.length
                                        customSize: 10
                                        font.bold: true
                                        color: wsRow.isSelectedRow
                                            ? Tokens.surface0
                                            : (wsRow.modelData.active ? Tokens.accent : Tokens.textMuted)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── + New Workspace Drop Target / Button ────────────────────
        Item {
            id: newWsRow

            readonly property bool isDropTarget: root.draggedApp !== null && root.dragHoverWsKey === "__new__"

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 30

            Rectangle {
                z: 0
                x: 0
                y: Tokens.buttonShadowOffset
                width: parent.width
                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                z: 1
                x: 0
                y: newWsMouse.pressed ? Tokens.pressShiftY : 0
                width: parent.width
                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                radius: Tokens.radiusMd
                color: newWsRow.isDropTarget
                    ? Tokens.surfaceAccentStrong
                    : (newWsMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                border.width: Tokens.outlineWidth
                border.color: (newWsRow.isDropTarget || root.draggedApp !== null)
                    ? Tokens.outlineActive
                    : (newWsMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle)

                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.pressDuration
                        easing.type: Easing.OutCubic
                    }
                }

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    SvgIcon {
                        icon: "pixel-plus"
                        crisp: true
                        iconSize: 11
                        iconColor: (newWsRow.isDropTarget || root.draggedApp !== null) ? Tokens.accent : Tokens.textMuted
                        flat: true
                    }

                    ThemedText {
                        text: root.draggedApp !== null
                            ? ("Drop here → Move to WS " + root.nextEmptyWsId)
                            : ("New Workspace · WS " + root.nextEmptyWsId)
                        customSize: 10
                        font.bold: true
                        color: (newWsRow.isDropTarget || root.draggedApp !== null) ? Tokens.accent : Tokens.textMuted
                    }
                }
            }

            MouseArea {
                id: newWsMouse

                z: 2
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.focusWorkspaceTarget(root.nextEmptyWsId)
            }
        }

        // ── Right-Click Window Action Mini-Bar ──────────────────────
        Item {
            id: contextBar

            visible: root.contextApp !== null
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: contextFace.implicitHeight + Tokens.buttonShadowOffset

            Rectangle {
                z: 0
                x: 0
                y: Tokens.buttonShadowOffset
                width: parent.width
                height: contextFace.implicitHeight
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: contextFace

                z: 1
                width: parent.width
                implicitHeight: contextCol.implicitHeight + 14
                radius: Tokens.radiusMd
                color: Tokens.surface2
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive

                ColumnLayout {
                    id: contextCol

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 7
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Image {
                            Layout.preferredWidth: 13
                            Layout.preferredHeight: 13
                            sourceSize: Qt.size(26, 26)
                            source: root.contextApp ? root.iconFor(root.contextApp.cls) : ""
                            smooth: true
                            asynchronous: true
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: root.contextApp ? (root.contextApp.title || root.contextApp.cls) : ""
                            customSize: 10
                            font.bold: true
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Rectangle {
                            implicitWidth: ctxWsText.implicitWidth + 8
                            implicitHeight: 16
                            radius: Tokens.radiusSm
                            color: Tokens.surfaceAccentWarm
                            border.width: 1
                            border.color: Tokens.outlineActive

                            ThemedText {
                                id: ctxWsText

                                anchors.centerIn: parent
                                text: root.contextApp ? root.contextApp.wsLabel : ""
                                customSize: 8
                                font.bold: true
                                color: Tokens.accent
                            }
                        }

                        Rectangle {
                            width: 18
                            height: 18
                            radius: Tokens.radiusSm
                            color: ctxDismissMouse.containsMouse ? Tokens.surfaceAccentStrong : Tokens.surface1
                            border.width: 1
                            border.color: ctxDismissMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: "pixel-close"
                                crisp: true
                                iconSize: 9
                                iconColor: Tokens.textPrimary
                                flat: true
                            }

                            MouseArea {
                                id: ctxDismissMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.contextApp = null
                            }
                        }
                    }

                    Flow {
                        Layout.fillWidth: true
                        spacing: 5

                        ThemedText {
                            text: "Move:"
                            customSize: 9
                            font.bold: true
                            color: Tokens.textMuted
                            height: 22
                            verticalAlignment: Text.AlignVCenter
                        }

                        Repeater {
                            model: root.workspaceModel

                            delegate: Rectangle {
                                id: moveWsPill

                                required property var modelData
                                readonly property bool isCurrentWs: root.contextApp !== null && root.contextApp.wsKey === modelData.key

                                visible: !moveWsPill.isCurrentWs
                                width: moveWsLbl.implicitWidth + 10
                                height: 22
                                radius: Tokens.radiusSm
                                color: moveWsMouse.containsMouse ? Tokens.surfaceAccentStrong : Tokens.surface1
                                border.width: 1
                                border.color: moveWsMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                                ThemedText {
                                    id: moveWsLbl

                                    anchors.centerIn: parent
                                    text: moveWsPill.modelData.isGaming ? "Gaming" : moveWsPill.modelData.id
                                    customSize: 9
                                    font.bold: true
                                    color: moveWsMouse.containsMouse ? Tokens.accent : (moveWsPill.modelData.isGaming ? Tokens.accent : Tokens.textPrimary)
                                }

                                MouseArea {
                                    id: moveWsMouse

                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.contextApp)
                                            root.moveWindowToWorkspaceTarget(root.contextApp.address, moveWsPill.modelData.target);
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: moveNewLbl.implicitWidth + 10
                            height: 22
                            radius: Tokens.radiusSm
                            color: moveNewMouse.containsMouse ? Tokens.surfaceAccentStrong : Tokens.surface1
                            border.width: 1
                            border.color: moveNewMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong

                            ThemedText {
                                id: moveNewLbl

                                anchors.centerIn: parent
                                text: "+ WS " + root.nextEmptyWsId
                                customSize: 9
                                font.bold: true
                                color: Tokens.accent
                            }

                            MouseArea {
                                id: moveNewMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.contextApp)
                                        root.moveWindowToWorkspaceTarget(root.contextApp.address, root.nextEmptyWsId);
                                }
                            }
                        }

                        Rectangle {
                            readonly property bool isFloating: root.contextApp !== null && root.contextApp.floating

                            width: floatLbl.implicitWidth + 12
                            height: 22
                            radius: Tokens.radiusSm
                            color: isFloating ? Tokens.accent : (floatMouse.containsMouse ? Tokens.surfaceAccentStrong : Tokens.surface1)
                            border.width: 1
                            border.color: isFloating ? Tokens.outlineContrast : (floatMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                            ThemedText {
                                id: floatLbl

                                anchors.centerIn: parent
                                text: (root.contextApp && root.contextApp.floating) ? "Tile" : "Float"
                                customSize: 9
                                font.bold: true
                                color: (root.contextApp && root.contextApp.floating) ? Tokens.surface0 : Tokens.textPrimary
                            }

                            MouseArea {
                                id: floatMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.contextApp)
                                        root.toggleFloatWindow(root.contextApp.address);
                                }
                            }
                        }

                        Rectangle {
                            readonly property bool isPinned: root.contextApp !== null && root.contextApp.pinned

                            width: pinLbl.implicitWidth + 12
                            height: 22
                            radius: Tokens.radiusSm
                            color: isPinned ? Tokens.accent : (pinMouse.containsMouse ? Tokens.surfaceAccentStrong : Tokens.surface1)
                            border.width: 1
                            border.color: isPinned ? Tokens.outlineContrast : (pinMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                            ThemedText {
                                id: pinLbl

                                anchors.centerIn: parent
                                text: (root.contextApp && root.contextApp.pinned) ? "Unpin" : "Pin"
                                customSize: 9
                                font.bold: true
                                color: (root.contextApp && root.contextApp.pinned) ? Tokens.surface0 : Tokens.textPrimary
                            }

                            MouseArea {
                                id: pinMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.contextApp)
                                        root.togglePinWindow(root.contextApp.address, root.contextApp.floating, root.contextApp.pinned);
                                }
                            }
                        }

                        Rectangle {
                            width: closeActionLbl.implicitWidth + 12
                            height: 22
                            radius: Tokens.radiusSm
                            color: closeActionMouse.containsMouse ? Tokens.danger : Tokens.dangerTint
                            border.width: 1
                            border.color: closeActionMouse.containsMouse ? Tokens.danger : Tokens.dangerBorder

                            ThemedText {
                                id: closeActionLbl

                                anchors.centerIn: parent
                                text: "Close"
                                customSize: 9
                                font.bold: true
                                color: closeActionMouse.containsMouse ? Tokens.surface0 : Tokens.danger
                            }

                            MouseArea {
                                id: closeActionMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (root.contextApp)
                                        root.closeWindow(root.contextApp.address);
                                }
                            }
                        }
                    }
                }
            }
        }

        // ── Divider ─────────────────────────────────────────────────
        Rectangle {
            visible: trayRepeater.count > 0
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 2
            radius: 1
            color: Tokens.outlineSubtle
        }

        // ── Compact System Tray Footer Strip ────────────────────────
        RowLayout {
            visible: trayRepeater.count > 0
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: 8

            ThemedText {
                text: "TRAY"
                customSize: 9
                font.bold: true
                font.letterSpacing: 0.8
                color: Tokens.textMuted
                Layout.alignment: Qt.AlignVCenter
                Layout.fillHeight: false
            }

            Flow {
                id: trayFlow

                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.alignment: Qt.AlignVCenter
                spacing: 6

                Repeater {
                    id: trayRepeater

                    model: SystemTray.items

                    delegate: Item {
                        id: traySlot

                        required property var modelData
                        required property int index
                        readonly property bool hiddenByUser: SettingsService.isTrayItemHidden(modelData)

                        visible: !hiddenByUser
                        width: hiddenByUser ? 0 : 30
                        height: hiddenByUser ? 0 : (30 + Tokens.buttonShadowOffset)

                        Rectangle {
                            z: 0
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: 30
                            height: 30
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            id: trayFace

                            z: 1
                            x: 0
                            y: trayItemDelegate.isPressed ? Tokens.pressShiftY : 0
                            width: 30
                            height: 30
                            radius: Tokens.radiusSm
                            color: trayItemDelegate.isActive
                                ? Tokens.accent
                                : (trayItemDelegate.isHovered ? Tokens.surfaceAccentWarm : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: trayItemDelegate.isActive
                                ? Tokens.outlineContrast
                                : (trayItemDelegate.isHovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                            Behavior on y {
                                NumberAnimation {
                                    duration: Tokens.pressDuration
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: Constants.animFast
                                }
                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Constants.animFast
                                }
                            }
                        }

                        STray.TrayItem {
                            id: trayItemDelegate

                            z: 2
                            x: 0
                            y: 0
                            width: 30
                            height: 30
                            trayItem: traySlot.modelData
                            itemIndex: traySlot.index
                            customHeight: 30
                            iconSize: 16
                            color: "transparent"
                            scale: 1
                            contentOffsetY: trayFace.y
                            onClicked: (mouse) => {
                                const isMenuClick = mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && traySlot.modelData.onlyMenu);
                                if (isMenuClick) {
                                    // Swaps the capsule view to the tray menu in place.
                                    AppState.activeTrayItem = traySlot.modelData;
                                    AppState.openWidget("systemTray_" + traySlot.index);
                                }
                            }
                        }

                        ThemedTooltip {
                            visible: trayItemDelegate.isHovered && trayItemDelegate.displayLabel !== ""
                            text: trayItemDelegate.displayLabel
                        }
                    }
                }
            }
        }
    }

    // ── Floating Drag Ghost ─────────────────────────────────────────
    Item {
        id: dragGhost

        visible: root.draggedApp !== null
        z: 50
        x: Math.max(0, Math.min(root.width - width, root.dragX - width / 2))
        y: Math.max(0, Math.min(root.height - height, root.dragY - height / 2))
        width: Math.min(180, ghostRow.implicitWidth + 16)
        height: 28 + Tokens.buttonShadowOffset
        opacity: 0.94

        Rectangle {
            x: 0
            y: Tokens.buttonShadowOffset
            width: parent.width
            height: 28
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            width: parent.width
            height: 28
            radius: Tokens.radiusSm
            color: Tokens.surfaceAccentStrong
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineActive

            RowLayout {
                id: ghostRow

                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 5

                Image {
                    Layout.preferredWidth: 13
                    Layout.preferredHeight: 13
                    sourceSize: Qt.size(26, 26)
                    source: root.draggedApp ? root.iconFor(root.draggedApp.cls) : ""
                    smooth: true
                    asynchronous: true
                }

                ThemedText {
                    Layout.maximumWidth: 90
                    text: root.draggedApp ? (root.draggedApp.title || root.draggedApp.cls) : ""
                    customSize: 9
                    font.bold: true
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                ThemedText {
                    readonly property string hoverKey: root.dragHoverWsKey
                    readonly property bool validTarget: hoverKey !== "" && root.draggedApp !== null && hoverKey !== root.draggedApp.sourceWsKey

                    text: validTarget
                        ? (hoverKey === "__new__"
                            ? ("→ WS " + root.nextEmptyWsId)
                            : (hoverKey === "name:gaming"
                                ? "→ Gaming"
                                : ("→ WS " + hoverKey.slice(3))))
                        : "WS?"
                    customSize: 8
                    font.bold: true
                    color: validTarget
                        ? Tokens.accent
                        : Tokens.textMuted
                }
            }
        }
    }
}
