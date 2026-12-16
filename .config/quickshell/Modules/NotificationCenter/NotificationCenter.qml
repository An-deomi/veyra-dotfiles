import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Windows
import qs.Modules.NotificationCenter.Components

Item {
    id: root

    property var notificationService
    property var currentTime: SystemInfoService.currentTime
    property bool controlCenterOpen: false
    property bool isClearingAll: false
    property string searchQuery: ""
    property string filterMode: "all"
    property var filteredEntries: []
    property bool groupByApp: true
    property var collapsedApps: ({})
    property var groupedEntries: []

    function rebuildFilteredEntries() {
        if (!notificationService || !notificationService.historyList) {
            filteredEntries = [];
            groupedEntries = [];
            return;
        }
        const query = searchQuery.trim().toLowerCase();
        const output = [];
        const model = notificationService.historyList;
        for (let i = 0; i < model.count; i++) {
            const entry = model.get(i);
            const data = entry ? entry.notifData : null;
            if (!data)
                continue;
            const app = String(data.appName || "").trim();
            const isSystem = app === "" || app.toLowerCase() === "system" || app.toLowerCase() === "veyra";
            if (filterMode === "apps" && isSystem)
                continue;
            if (filterMode === "system" && !isSystem)
                continue;
            const haystack = [app, data.summary || "", data.body || ""].join(" ").toLowerCase();
            if (query !== "" && !haystack.includes(query))
                continue;
            output.push({ id: entry.id, notifData: data });
        }
        filteredEntries = output;

        const groupsMap = ({});
        const groupsOrder = [];
        for (let j = 0; j < output.length; j++) {
            const item = output[j];
            const rawApp = String(item.notifData.appName || "").trim();
            const appLabel = rawApp !== "" ? rawApp : "System";
            if (!groupsMap[appLabel]) {
                groupsMap[appLabel] = [];
                groupsOrder.push(appLabel);
            }
            groupsMap[appLabel].push(item);
        }
        const nextGroups = [];
        for (let k = 0; k < groupsOrder.length; k++) {
            const key = groupsOrder[k];
            nextGroups.push({ app: key, items: groupsMap[key] });
        }
        groupedEntries = nextGroups;
    }

    function isAppCollapsed(appName) {
        return !!collapsedApps[appName];
    }

    function toggleAppCollapsed(appName) {
        let next = Object.assign({}, collapsedApps);
        if (next[appName])
            delete next[appName];
        else
            next[appName] = true;
        collapsedApps = next;
    }

    function clearAppNotifications(items) {
        if (!notificationService || !items)
            return;
        for (let i = 0; i < items.length; i++) {
            const d = items[i].notifData;
            if (d && d.notificationId)
                notificationService.removeNotification(d.notificationId);
        }
        rebuildFilteredEntries();
    }

    function setFilter(mode) {
        filterMode = mode;
        rebuildFilteredEntries();
    }

    function startClearAllAnimation() {
        if (isClearingAll || !notificationService || !notificationService.historyList || notificationService.historyList.count === 0)
            return ;

        isClearingAll = true;
    }

    onVisibleChanged: {
        if (!visible)
            isClearingAll = false;
        else
            rebuildFilteredEntries();
    }

    Component.onCompleted: rebuildFilteredEntries()

    Connections {
        target: root.notificationService ? root.notificationService.historyList : null
        function onCountChanged() { root.rebuildFilteredEntries(); }
    }

    // Notification objects can update in place (summary/body changes) without
    // changing the ListModel count. Refresh only while this panel is visible so
    // search and category filters stay accurate without a permanent poll.
    Timer {
        interval: 900
        repeat: true
        running: root.visible
        onTriggered: root.rebuildFilteredEntries()
    }

    implicitWidth: 400
    implicitHeight: 450

    ColumnLayout {
        anchors.fill: parent
        spacing: Constants.sizeLg

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            spacing: Constants.sizeXs

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Constants.size3Xs

                ThemedText {
                    text: "Notifications"
                    customSize: Constants.sizeLg
                    font.bold: true
                    color: Theme.fg
                }

                ThemedText {
                    text: (notificationService && notificationService.historyList && notificationService.historyList.count > 0 && !root.isClearingAll) ? (notificationService.historyList.count + (notificationService.historyList.count === 1 ? " saved notification" : " saved notifications")) : "All caught up"
                    customSize: Constants.sizeXs + 2
                    color: Theme.muted
                }

            }

            Item {
                Layout.fillWidth: true
            }

            RowLayout {
                spacing: 6
                Layout.alignment: Qt.AlignVCenter

                // Mute / DND pill
                Item {
                    id: dndPill

                    readonly property bool isDnd: Boolean(root.notificationService && root.notificationService.dndEnabled)
                    readonly property bool pillDisabled: DisplayProfileService.gameModeActive || Boolean(root.notificationService && (root.notificationService.quietHoursActive || root.notificationService.mediaDndActive))
                    readonly property string dndText: DisplayProfileService.gameModeActive
                        ? "Game Mode"
                        : (root.notificationService && root.notificationService.quietHoursActive
                            ? "Quiet"
                            : (root.notificationService && root.notificationService.mediaDndActive
                                ? "Media"
                                : (SettingsService.notificationsDndEnabled ? "DND on" : "Mute")))

                    implicitWidth: dndRow.implicitWidth + 18
                    implicitHeight: 33
                    opacity: pillDisabled ? 0.55 : 1.0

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
                        y: dndMouse.pressed && !dndPill.pillDisabled ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: dndPill.isDnd
                            ? Tokens.accent
                            : (dndMouse.containsMouse && !dndPill.pillDisabled ? Tokens.surfaceAccentWarm : Tokens.surface1)
                        border.width: Tokens.outlineWidth
                        border.color: dndPill.isDnd
                            ? Tokens.outlineContrast
                            : (dndMouse.containsMouse && !dndPill.pillDisabled ? Tokens.outlineActive : Tokens.outlineSubtle)

                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                        RowLayout {
                            id: dndRow
                            anchors.centerIn: parent
                            spacing: 5

                            SvgIcon {
                                icon: dndPill.isDnd ? "pixel-bell-off" : "pixel-bell"
                                crisp: true
                                iconSize: 13
                                flat: true
                                iconColor: dndPill.isDnd ? Tokens.surface0 : Tokens.accent
                            }

                            ThemedText {
                                text: dndPill.dndText
                                customSize: Constants.sizeXs + 1
                                font.bold: true
                                color: dndPill.isDnd ? Tokens.surface0 : Tokens.textPrimary
                            }
                        }
                    }

                    MouseArea {
                        id: dndMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !dndPill.pillDisabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: SettingsService.notificationsDndEnabled = !SettingsService.notificationsDndEnabled
                    }
                }

                // Clear All pill
                Item {
                    id: clearAllBtn

                    readonly property bool isDisabled: !notificationService || !notificationService.historyList || notificationService.historyList.count === 0 || root.isClearingAll

                    implicitWidth: clearRow.implicitWidth + 18
                    implicitHeight: 33
                    opacity: isDisabled ? 0.5 : 1.0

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
                        y: clearMouse.pressed && !clearAllBtn.isDisabled ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: clearMouse.pressed && !clearAllBtn.isDisabled
                            ? Tokens.surfaceDangerStrong
                            : (clearMouse.containsMouse && !clearAllBtn.isDisabled ? Tokens.dangerTint : Tokens.surface1)
                        border.width: Tokens.outlineWidth
                        border.color: clearMouse.containsMouse && !clearAllBtn.isDisabled ? Tokens.danger : Tokens.outlineSubtle

                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                        RowLayout {
                            id: clearRow
                            anchors.centerIn: parent
                            spacing: 5

                            SvgIcon {
                                icon: "pixel-trash"
                                crisp: true
                                iconSize: 13
                                flat: true
                                iconColor: clearMouse.containsMouse && !clearAllBtn.isDisabled ? Tokens.danger : Tokens.textMuted
                            }

                            ThemedText {
                                text: "Clear All"
                                customSize: Constants.sizeXs + 1
                                font.bold: true
                                color: clearMouse.containsMouse && !clearAllBtn.isDisabled ? Tokens.danger : Tokens.textPrimary
                            }
                        }
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !clearAllBtn.isDisabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (notificationService && notificationService.historyList && notificationService.historyList.count > 0)
                                root.startClearAllAnimation();
                        }
                    }
                }
            }

        }

        ThemedSearchBar {
            Layout.fillWidth: true
            preferredHeight: 36
            customSize: Constants.sizeSm
            searchIcon: "pixel-search"
            crispIcon: true
            backgroundColor: Tokens.surface1
            backgroundRadius: Tokens.radiusMd
            autoFocus: false
            placeholderText: "Search notifications…"
            onSearchRequested: (value) => {
                root.searchQuery = value;
                root.rebuildFilteredEntries();
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 36
            Layout.maximumHeight: 36
            spacing: Constants.sizeXs

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 36
                Layout.maximumHeight: 36
                spacing: 6

                Repeater {
                    model: [
                        { id: "all", label: "All" },
                        { id: "apps", label: "Apps" },
                        { id: "system", label: "System" }
                    ]
                    delegate: Item {
                        id: segPill
                        required property var modelData
                        readonly property bool isActive: root.filterMode === modelData.id

                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: 36
                        Layout.maximumHeight: 36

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
                            y: segTap.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: segPill.isActive
                                ? Tokens.accent
                                : (segHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: segPill.isActive
                                ? Tokens.outlineContrast
                                : (segHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                            ThemedText {
                                anchors.centerIn: parent
                                text: segPill.modelData.label
                                customSize: Constants.sizeXs + 1
                                font.bold: true
                                color: segPill.isActive ? Tokens.surface0 : (segHover.hovered ? Tokens.accent : Tokens.textPrimary)

                                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            }
                        }

                        HoverHandler {
                            id: segHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            id: segTap
                            onTapped: root.setFilter(segPill.modelData.id)
                        }
                    }
                }
            }

            Item {
                id: foldersPill

                Layout.fillHeight: false
                Layout.preferredHeight: 36
                Layout.maximumHeight: 36
                Layout.preferredWidth: groupPillRow.implicitWidth + Constants.sizeMd * 2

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
                    y: groupPillTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusMd
                    color: root.groupByApp ? Tokens.accent : (groupPillHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: root.groupByApp
                        ? Tokens.outlineContrast
                        : (groupPillHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                    RowLayout {
                        id: groupPillRow
                        anchors.centerIn: parent
                        spacing: 5

                        SvgIcon {
                            icon: "pixel-folder"
                            crisp: true
                            iconSize: 14
                            flat: true
                            iconColor: root.groupByApp ? Tokens.surface0 : (groupPillHover.hovered ? Tokens.accent : Tokens.textMuted)
                        }

                        ThemedText {
                            text: "Folders"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            color: root.groupByApp ? Tokens.surface0 : (groupPillHover.hovered ? Tokens.accent : Tokens.textPrimary)
                        }
                    }
                }

                HoverHandler {
                    id: groupPillHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    id: groupPillTap
                    onTapped: root.groupByApp = !root.groupByApp
                }
            }

            ThemedText {
                text: String(root.filteredEntries.length)
                customSize: Constants.sizeXs + 1
                color: Theme.muted
                font.features: ({ "tnum": 1 })
                Layout.alignment: Qt.AlignVCenter
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Constants.sizeXs

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 120
                clip: true

                GhostEmptyState {
                    id: emptyState

                    anchors.centerIn: parent
                    icon: "pixel-bell"
                    crisp: true
                    visible: opacity > 0.001
                    opacity: (root.filteredEntries.length === 0 && !root.isClearingAll) ? 1 : 0
                    text: (root.searchQuery !== "" || root.filterMode !== "all") && notificationService && notificationService.historyList && notificationService.historyList.count > 0 ? "No matching notifications" : "All caught up"
                    isAnimating: visible

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Constants.animNormal
                            easing.type: Easing.OutCubic
                        }

                    }

                }

                Item {
                    id: listContainer

                    anchors.fill: parent
                    visible: root.filteredEntries.length > 0 || root.isClearingAll
                    opacity: root.isClearingAll ? 0 : 1
                    x: root.isClearingAll ? 40 : 0
                    scale: root.isClearingAll ? 0.94 : 1
                    transformOrigin: Item.Center

                    ScrollView {
                        id: groupedScroll

                        anchors.fill: parent
                        visible: root.groupByApp
                        clip: true
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                        ScrollBar.vertical: VeyraScrollBar {}
                        contentWidth: availableWidth

                        ColumnLayout {
                            id: groupsCol
                            width: parent.width
                            spacing: Constants.sizeSm

                            Repeater {
                                model: root.groupedEntries

                                delegate: ColumnLayout {
                                    id: appGroupCol
                                    required property var modelData
                                    readonly property bool expanded: !root.isAppCollapsed(modelData.app)

                                    Layout.fillWidth: true
                                    spacing: expanded ? Constants.sizeXs : 0

                                    Behavior on spacing {
                                        NumberAnimation {
                                            duration: Constants.animNormal
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 43

                                        MouseArea {
                                            id: folderMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleAppCollapsed(appGroupCol.modelData.app)

                                            HoverHandler {
                                                id: folderHover
                                                cursorShape: Qt.PointingHandCursor
                                            }
                                        }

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
                                            y: folderMouse.pressed ? Tokens.pressShiftY : 0
                                            width: parent.width
                                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                            radius: Tokens.radiusMd
                                            color: folderHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1
                                            border.width: Tokens.outlineWidth
                                            border.color: folderHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: Constants.sizeMd
                                                anchors.rightMargin: Constants.sizeSm
                                                spacing: Constants.sizeXs

                                                SvgIcon {
                                                    icon: "pixel-folder"
                                                    crisp: true
                                                    iconSize: 15
                                                    flat: true
                                                    iconColor: Theme.accent
                                                }

                                                ThemedText {
                                                    text: appGroupCol.modelData.app
                                                    font.weight: Font.DemiBold
                                                    customSize: Constants.sizeSm
                                                    color: Theme.fg
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                }

                                                Rectangle {
                                                    implicitHeight: 20
                                                    implicitWidth: groupCountText.implicitWidth + 12
                                                    radius: 10
                                                    color: Tokens.surfaceAccentWarm
                                                    border.width: Tokens.outlineWidth
                                                    border.color: Tokens.outlineActive

                                                    ThemedText {
                                                        id: groupCountText
                                                        anchors.centerIn: parent
                                                        text: String(appGroupCol.modelData.items ? appGroupCol.modelData.items.length : 0)
                                                        customSize: Constants.sizeXs
                                                        font.weight: Font.Bold
                                                        font.features: ({ "tnum": 1 })
                                                        color: Tokens.accent
                                                    }
                                                }

                                                SvgIconButton {
                                                    icon: "pixel-trash"
                                                    crisp: true
                                                    iconSize: Constants.sizeXs + 3
                                                    padding: Constants.size2Xs
                                                    flat: true
                                                    iconColor: Tokens.textMuted
                                                    hoverColor: Tokens.danger
                                                    onClicked: root.clearAppNotifications(appGroupCol.modelData.items)
                                                }

                                                SvgIcon {
                                                    icon: "pixel-chevron-down"
                                                    crisp: true
                                                    iconSize: 14
                                                    flat: true
                                                    iconColor: Theme.muted
                                                    rotation: appGroupCol.expanded ? 0 : -90

                                                    Behavior on rotation {
                                                        NumberAnimation {
                                                            duration: Constants.animNormal
                                                            easing.type: Easing.OutCubic
                                                        }
                                                    }
                                                }
                                            }

                                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: appGroupCol.expanded ? itemsCol.implicitHeight : 0
                                        clip: true
                                        opacity: appGroupCol.expanded ? 1 : 0

                                        Behavior on Layout.preferredHeight {
                                            NumberAnimation {
                                                duration: Constants.animNormal
                                                easing.type: Easing.OutCubic
                                            }
                                        }

                                        Behavior on opacity {
                                            NumberAnimation { duration: Constants.animFast }
                                        }

                                        Column {
                                            id: itemsCol
                                            width: parent.width
                                            spacing: Constants.sizeXs

                                            Repeater {
                                                model: appGroupCol.modelData.items
                                                delegate: NotificationItemDelegate {
                                                    required property var modelData
                                                    required property int index
                                                    width: itemsCol.width
                                                    notifData: modelData.notifData
                                                    notificationService: root.notificationService
                                                    itemIndex: -1
                                                    currentTime: root.currentTime
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    ListView {
                        id: historyView

                        anchors.fill: parent
                        visible: !root.groupByApp
                        interactive: true
                        model: root.filteredEntries
                        spacing: Constants.sizeXs
                        ScrollBar.vertical: VeyraScrollBar {}

                        displaced: Transition {
                            NumberAnimation {
                                properties: "y"
                                duration: Constants.animNormal
                                easing.type: Easing.OutQuint
                            }

                        }

                        delegate: NotificationItemDelegate {
                            notifData: modelData.notifData
                            notificationService: root.notificationService
                            itemIndex: index
                            currentTime: root.currentTime
                        }

                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutQuad
                        }

                    }

                    Behavior on x {
                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutCubic
                        }

                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutCubic
                            onRunningChanged: {
                                if (!running && root.isClearingAll) {
                                    if (root.notificationService)
                                        root.notificationService.clearHistory();

                                    root.isClearingAll = false;
                                }
                            }
                        }

                    }

                }

            }

        }

    }

}
