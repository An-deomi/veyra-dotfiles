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
// scrollable workspace rows with live window previews and an inline tray footer.
Item {
    id: root

    property var widget: null
    property alias initialFocusItem: root
    property int selectedWsIndex: 0
    property int selectedAppIndex: -1
    readonly property int maxWsListHeight: 296
    readonly property int activeWsId: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
    readonly property var workspaceModel: {
        const groups = {};
        const tops = (Hyprland.toplevels && Hyprland.toplevels.values) ? Hyprland.toplevels.values : [];
        for (let i = 0; i < tops.length; i++) {
            const top = tops[i];
            if (!top || !top.workspace || top.workspace.id <= 0)
                continue;

            const wsId = top.workspace.id;
            const ipc = top.lastIpcObject || {};
            const cls = (top.wayland && top.wayland.appId) ? top.wayland.appId : (ipc["class"] || "");
            let address = String(top.address || "");
            if (address !== "" && !address.startsWith("0x"))
                address = "0x" + address;

            if (!groups[wsId])
                groups[wsId] = [];

            groups[wsId].push({
                "address": address,
                "cls": cls,
                "title": top.title || cls,
                "wayland": top.wayland || root.findWaylandToplevel(address)
            });
        }
        if (!groups[activeWsId])
            groups[activeWsId] = [];

        return Object.keys(groups).map((k) => parseInt(k, 10)).sort((a, b) => a - b).map((id) => ({
            "id": id,
            "active": id === activeWsId,
            "apps": groups[id]
        }));
    }
    readonly property int totalWindowCount: {
        const list = root.workspaceModel || [];
        let count = 0;
        for (let i = 0; i < list.length; i++)
            count += (list[i].apps ? list[i].apps.length : 0);
        return count;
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

    function closeSelf() {
        AppState.closeWidget("islandOverview");
    }

    function focusWorkspace(id) {
        Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
        closeSelf();
    }

    function focusWindow(address) {
        if (/^0x[0-9a-f]+$/i.test(address))
            Hyprland.dispatch("hl.dsp.focus({ window = \"address:" + address + "\" })");

        closeSelf();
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
            root.focusWorkspace(ws.id);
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

    implicitWidth: 452
    implicitHeight: mainCol.implicitHeight
    focus: true
    property bool _destroying: false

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
            return;
        }
        if (root.selectedWsIndex >= list.length)
            root.selectedWsIndex = list.length - 1;
        const apps = list[root.selectedWsIndex].apps || [];
        if (apps.length === 0)
            root.selectedAppIndex = -1;
        else if (root.selectedAppIndex >= apps.length)
            root.selectedAppIndex = apps.length - 1;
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
        if (event.key === Qt.Key_Down) {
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
        } else if (event.key === Qt.Key_Escape) {
            root.closeSelf();
            event.accepted = true;
        }
    }

    ColumnLayout {
        id: mainCol

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 10

        // ── Compact Neo-Cartoon Header ──────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 24
            spacing: 8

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
                spacing: 4

                KeycapBadge { compact: true; text: "Tab" }
                KeycapBadge { compact: true; text: "↵" }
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
            interactive: contentHeight > height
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
                            onClicked: root.focusWorkspace(wsRow.modelData.id)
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
                            color: wsRow.isSelectedRow
                                ? Tokens.surfaceAccentStrong
                                : (wsRow.modelData.active
                                    ? Tokens.surfaceAccentWarm
                                    : (wsMouse.containsMouse ? Tokens.surface2 : Tokens.surface1))
                            border.width: Tokens.outlineWidth
                            border.color: wsRow.isSelectedRow
                                ? Tokens.outlineActive
                                : (wsRow.modelData.active
                                    ? Tokens.outlineStrong
                                    : (wsMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle))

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
                                        color: wsRow.modelData.active
                                            ? Tokens.accent
                                            : (wsRow.isSelectedRow ? Tokens.surfaceAccentWarm : Tokens.surface2)
                                        border.width: Tokens.outlineWidth
                                        border.color: wsRow.modelData.active
                                            ? Tokens.outlineContrast
                                            : (wsRow.isSelectedRow ? Tokens.outlineActive : Tokens.outlineSubtle)

                                        ThemedText {
                                            anchors.centerIn: parent
                                            text: wsRow.modelData.id
                                            customSize: 11
                                            font.bold: true
                                            color: wsRow.modelData.active ? Tokens.surface0 : Tokens.textPrimary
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
                                    interactive: contentWidth > width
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

                                                width: 88
                                                height: 55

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
                                                    y: appMouse.pressed ? Tokens.pressShiftY : 0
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
                                                        color: (appChip.isSelectedApp || appMouse.containsMouse) ? Tokens.surfaceAccentWarm : Tokens.surface2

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
                                                        }

                                                        Rectangle {
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            y: 31
                                                            height: 1
                                                            color: (appChip.isSelectedApp || appMouse.containsMouse) ? Tokens.outlineActive : Tokens.outlineSubtle
                                                        }

                                                        RowLayout {
                                                            anchors.left: parent.left
                                                            anchors.right: parent.right
                                                            anchors.bottom: parent.bottom
                                                            anchors.leftMargin: 4
                                                            anchors.rightMargin: 4
                                                            height: 16
                                                            spacing: 3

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
                                                                font.weight: (appChip.isSelectedApp || appMouse.containsMouse) ? Font.Bold : Font.Medium
                                                                color: (appChip.isSelectedApp || appMouse.containsMouse) ? Tokens.textPrimary : Tokens.textMuted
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
                                                        border.color: (appChip.isSelectedApp || appMouse.containsMouse) ? Tokens.outlineActive : Tokens.outlineSubtle

                                                        Behavior on border.color {
                                                            ColorAnimation {
                                                                duration: Constants.animFast
                                                            }
                                                        }
                                                    }
                                                }

                                                // Stationary hitbox
                                                MouseArea {
                                                    id: appMouse

                                                    z: 2
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: root.focusWindow(appChip.modelData.address)
                                                }

                                                ThemedTooltip {
                                                    visible: appMouse.containsMouse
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
                                    text: "Empty workspace"
                                    customSize: 11
                                    color: Tokens.textMuted
                                }

                                // Compact window count badge
                                Rectangle {
                                    visible: wsRow.modelData.apps.length > 0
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

                        width: 30
                        height: 30 + Tokens.buttonShadowOffset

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
}
