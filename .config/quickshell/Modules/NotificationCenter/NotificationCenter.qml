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
    property bool hasCritical: false

    readonly property int totalCount: (notificationService && notificationService.historyList && !root.isClearingAll)
        ? notificationService.historyList.count
        : 0
    readonly property int pocketLimit: Math.max(1, SettingsService.notificationHistoryLimit)
    readonly property bool isDndActive: Boolean(notificationService && notificationService.dndEnabled)
    readonly property bool isFilteredEmpty: (root.searchQuery.trim() !== "" || root.filterMode !== "all") && root.totalCount > 0
    readonly property string pocketIcon: {
        if (root.isDndActive)
            return "pixel-bell-off";
        if (root.filterMode === "apps")
            return "pixel-apps";
        if (root.filterMode === "system")
            return "pixel-shield";
        return root.totalCount > 0 ? "pixel-bell-dot" : "pixel-box";
    }
    readonly property string statusTag: {
        if (DisplayProfileService.gameModeActive)
            return "ARENA";
        if (root.notificationService && root.notificationService.quietHoursActive)
            return "QUIET";
        if (root.notificationService && root.notificationService.mediaDndActive)
            return "MEDIA";
        if (SettingsService.notificationsDndEnabled)
            return "MUTED";
        if (root.hasCritical)
            return "CRIT";
        return "LIVE";
    }

    function rebuildFilteredEntries() {
        if (!notificationService || !notificationService.historyList) {
            filteredEntries = [];
            groupedEntries = [];
            hasCritical = false;
            return;
        }
        const query = searchQuery.trim().toLowerCase();
        const output = [];
        const model = notificationService.historyList;
        let foundCritical = false;
        for (let i = 0; i < model.count; i++) {
            const entry = model.get(i);
            const data = entry ? entry.notifData : null;
            if (!data)
                continue;
            if (data.urgency === 2)
                foundCritical = true;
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
        hasCritical = foundCritical;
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
        SettingsService.playUiSound("ui-tick");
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
        SettingsService.playUiSound("ui-tick");
        for (let i = 0; i < items.length; i++) {
            const d = items[i].notifData;
            if (d && d.notificationId)
                notificationService.removeNotification(d.notificationId);
        }
        rebuildFilteredEntries();
    }

    function setFilter(mode) {
        if (filterMode !== mode)
            SettingsService.playUiSound("ui-tick");
        filterMode = mode;
        rebuildFilteredEntries();
    }

    function startClearAllAnimation() {
        if (isClearingAll || !notificationService || !notificationService.historyList || notificationService.historyList.count === 0)
            return ;

        SettingsService.playUiSound("ui-tick");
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

    implicitWidth: 424
    implicitHeight: 492

    ColumnLayout {
        anchors.fill: parent
        spacing: Constants.sizeSm

        // Top RPG Pocket Header Card
        Card {
            Layout.fillWidth: true
            Layout.fillHeight: false
            backgroundColor: Tokens.surface1
            borderColor: root.hasCritical ? Tokens.danger : Tokens.outlineStrong
            cardRadius: Tokens.radiusMd
            contentPadding: 10
            shadowOffset: Tokens.cardShadowOffset

            ColumnLayout {
                anchors.fill: parent
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Pocket Emblem Frame
                    Rectangle {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        Layout.alignment: Qt.AlignVCenter
                        radius: Tokens.radiusSm
                        color: Tokens.surface0
                        border.width: Tokens.outlineWidth
                        border.color: root.hasCritical
                            ? Tokens.danger
                            : (root.isDndActive ? Tokens.outlineSubtle : Tokens.outlineActive)

                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: root.pocketIcon
                            crisp: true
                            iconSize: 20
                            flat: true
                            iconColor: root.hasCritical
                                ? Tokens.danger
                                : (root.isDndActive ? Tokens.textMuted : Tokens.accent)
                        }
                    }

                    // Pocket Title Column
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            ThemedText {
                                text: "RPG POCKET"
                                customSize: 9
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: 1
                                color: Tokens.textMuted
                            }

                            Rectangle {
                                implicitWidth: statusChipText.implicitWidth + 10
                                implicitHeight: 15
                                radius: Tokens.radiusXs
                                color: root.hasCritical
                                    ? Tokens.dangerTint
                                    : (root.isDndActive ? Tokens.surface0 : Tokens.surfaceAccentWarm)
                                border.width: 1
                                border.color: root.hasCritical
                                    ? Tokens.danger
                                    : (root.isDndActive ? Tokens.outlineSubtle : Tokens.outlineActive)

                                ThemedText {
                                    id: statusChipText

                                    anchors.centerIn: parent
                                    text: root.statusTag
                                    customSize: 8
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    color: root.hasCritical
                                        ? Tokens.danger
                                        : (root.isDndActive ? Tokens.textMuted : Tokens.accent)
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: "Pocket Log"
                            customSize: Constants.sizeMd + 1
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: root.totalCount > 0
                                ? (root.totalCount + (root.totalCount === 1 ? " item" : " items") + " · " + root.groupedEntries.length + (root.groupedEntries.length === 1 ? " pouch" : " pouches"))
                                : "Pocket empty"
                            customSize: Constants.sizeXs + 1
                            color: Tokens.textMuted
                            elide: Text.ElideRight
                        }
                    }

                    // Right Action Pills
                    RowLayout {
                        spacing: 6
                        Layout.alignment: Qt.AlignVCenter

                        // Mute / DND pill
                        Item {
                            id: dndPill

                            readonly property bool isDnd: root.isDndActive
                            readonly property bool pillDisabled: DisplayProfileService.gameModeActive || Boolean(root.notificationService && (root.notificationService.quietHoursActive || root.notificationService.mediaDndActive))
                            readonly property string dndText: DisplayProfileService.gameModeActive
                                ? "Arena"
                                : (root.notificationService && root.notificationService.quietHoursActive
                                    ? "Quiet"
                                    : (root.notificationService && root.notificationService.mediaDndActive
                                        ? "Media"
                                        : (SettingsService.notificationsDndEnabled ? "DND on" : "Mute")))

                            implicitWidth: dndRow.implicitWidth + 14
                            implicitHeight: 30
                            opacity: pillDisabled ? 0.55 : 1.0

                            Rectangle {
                                x: 0
                                y: Tokens.buttonShadowOffset
                                width: parent.width
                                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                radius: Tokens.radiusSm
                                color: Tokens.hardShadowColor
                            }

                            Rectangle {
                                x: 0
                                y: dndMouse.pressed && !dndPill.pillDisabled ? Tokens.pressShiftY : 0
                                width: parent.width
                                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                radius: Tokens.radiusSm
                                color: dndPill.isDnd
                                    ? Tokens.accent
                                    : (dndMouse.containsMouse && !dndPill.pillDisabled ? Tokens.surfaceAccentWarm : Tokens.surface0)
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
                                    spacing: 4

                                    SvgIcon {
                                        icon: dndPill.isDnd ? "pixel-bell-off" : "pixel-bell"
                                        crisp: true
                                        iconSize: 12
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
                                onClicked: {
                                    SettingsService.playUiSound("ui-tick");
                                    SettingsService.notificationsDndEnabled = !SettingsService.notificationsDndEnabled;
                                }
                            }
                        }

                        // Clear All pill
                        Item {
                            id: clearAllBtn

                            readonly property bool isDisabled: !notificationService || !notificationService.historyList || notificationService.historyList.count === 0 || root.isClearingAll

                            implicitWidth: clearRow.implicitWidth + 14
                            implicitHeight: 30
                            opacity: isDisabled ? 0.5 : 1.0

                            Rectangle {
                                x: 0
                                y: Tokens.buttonShadowOffset
                                width: parent.width
                                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                radius: Tokens.radiusSm
                                color: Tokens.hardShadowColor
                            }

                            Rectangle {
                                x: 0
                                y: clearMouse.pressed && !clearAllBtn.isDisabled ? Tokens.pressShiftY : 0
                                width: parent.width
                                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                radius: Tokens.radiusSm
                                color: clearMouse.pressed && !clearAllBtn.isDisabled
                                    ? Tokens.surfaceDangerStrong
                                    : (clearMouse.containsMouse && !clearAllBtn.isDisabled ? Tokens.dangerTint : Tokens.surface0)
                                border.width: Tokens.outlineWidth
                                border.color: clearMouse.containsMouse && !clearAllBtn.isDisabled ? Tokens.danger : Tokens.outlineSubtle

                                Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                                RowLayout {
                                    id: clearRow
                                    anchors.centerIn: parent
                                    spacing: 4

                                    SvgIcon {
                                        icon: "pixel-trash"
                                        crisp: true
                                        iconSize: 12
                                        flat: true
                                        iconColor: clearMouse.containsMouse && !clearAllBtn.isDisabled ? Tokens.danger : Tokens.textMuted
                                    }

                                    ThemedText {
                                        text: "Clear"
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

                // Pocket Capacity Gauge
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    ThemedText {
                        text: "SLOTS"
                        customSize: 9
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        font.letterSpacing: 0.8
                        color: Tokens.textMuted
                    }

                    PixelSegmentedBar {
                        Layout.fillWidth: true
                        implicitHeight: 10
                        segments: 12
                        from: 0
                        to: root.pocketLimit
                        value: root.totalCount
                        accentColor: root.hasCritical ? Tokens.danger : Tokens.accent
                        enabled: !root.isDndActive
                    }

                    ThemedText {
                        text: String(root.totalCount).padStart(2, "0") + "/" + String(root.pocketLimit)
                        customSize: 9
                        font.bold: true
                        font.features: ({ "tnum": 1 })
                        color: Tokens.textPrimary
                    }
                }
            }
        }

        // RPG Pocket Filter Tabs + Bags Toggle
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 34
            Layout.maximumHeight: 34
            spacing: Constants.sizeXs

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 34
                Layout.maximumHeight: 34
                spacing: 6

                Repeater {
                    model: [
                        { id: "all", label: "All", icon: "pixel-box" },
                        { id: "apps", label: "Apps", icon: "pixel-apps" },
                        { id: "system", label: "Sys", icon: "pixel-shield" }
                    ]
                    delegate: Item {
                        id: segPill
                        required property var modelData
                        readonly property bool isActive: root.filterMode === modelData.id

                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: 34
                        Layout.maximumHeight: 34

                        Rectangle {
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: segTap.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusSm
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

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4

                                ThemedText {
                                    visible: segPill.isActive
                                    text: "▸"
                                    customSize: 9
                                    font.bold: true
                                    color: Tokens.surface0
                                }

                                SvgIcon {
                                    icon: segPill.modelData.icon
                                    crisp: true
                                    iconSize: 12
                                    flat: true
                                    iconColor: segPill.isActive
                                        ? Tokens.surface0
                                        : (segHover.hovered ? Tokens.accent : Tokens.textMuted)
                                }

                                ThemedText {
                                    text: segPill.modelData.label
                                    customSize: Constants.sizeXs + 1
                                    font.bold: true
                                    color: segPill.isActive
                                        ? Tokens.surface0
                                        : (segHover.hovered ? Tokens.accent : Tokens.textPrimary)

                                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                }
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
                Layout.preferredHeight: 34
                Layout.maximumHeight: 34
                Layout.preferredWidth: groupPillRow.implicitWidth + Constants.sizeMd * 2

                Rectangle {
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: groupPillTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusSm
                    color: root.groupByApp
                        ? Tokens.accent
                        : (groupPillHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1)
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
                        spacing: 4

                        SvgIcon {
                            icon: "pixel-folder"
                            crisp: true
                            iconSize: 12
                            flat: true
                            iconColor: root.groupByApp
                                ? Tokens.surface0
                                : (groupPillHover.hovered ? Tokens.accent : Tokens.textMuted)
                        }

                        ThemedText {
                            text: "Bags"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            color: root.groupByApp
                                ? Tokens.surface0
                                : (groupPillHover.hovered ? Tokens.accent : Tokens.textPrimary)
                        }
                    }
                }

                HoverHandler {
                    id: groupPillHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    id: groupPillTap
                    onTapped: {
                        SettingsService.playUiSound("ui-tick");
                        root.groupByApp = !root.groupByApp;
                    }
                }
            }
        }

        // Search Bar
        ThemedSearchBar {
            Layout.fillWidth: true
            preferredHeight: 34
            customSize: Constants.sizeSm
            searchIcon: "pixel-search"
            crispIcon: true
            backgroundColor: Tokens.surface1
            backgroundRadius: Tokens.radiusSm
            autoFocus: false
            placeholderText: "Search pocket items…"
            onSearchRequested: (value) => {
                root.searchQuery = value;
                root.rebuildFilteredEntries();
            }
        }

        // Recessed RPG Inventory Well
        Rectangle {
            id: inventoryWell

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 140
            radius: Tokens.radiusMd
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong
            clip: true

            // 4-corner pixel RPG brackets
            Item {
                anchors.fill: parent
                z: 5
                opacity: 0.55

                // Top-left
                Rectangle { x: 4; y: 4; width: 6; height: 2; color: Tokens.accent }
                Rectangle { x: 4; y: 4; width: 2; height: 6; color: Tokens.accent }
                // Top-right
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 6; height: 2; color: Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 2; height: 6; color: Tokens.accent }
                // Bottom-left
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: Tokens.accent }
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: Tokens.accent }
                // Bottom-right
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: Tokens.accent }
            }

            Item {
                anchors.fill: parent
                anchors.margins: 8
                clip: true

                GhostEmptyState {
                    id: emptyState

                    anchors.centerIn: parent
                    icon: root.isFilteredEmpty ? "pixel-search" : "pixel-ghost"
                    crisp: true
                    iconSize: 56
                    visible: opacity > 0.001
                    opacity: (root.filteredEntries.length === 0 && !root.isClearingAll) ? 1 : 0
                    text: root.isFilteredEmpty ? "No matching items in pocket" : "Pocket is empty…"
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
                            spacing: Constants.sizeXs + 2

                            Repeater {
                                model: root.groupedEntries

                                delegate: ColumnLayout {
                                    id: appGroupCol
                                    required property var modelData
                                    readonly property bool expanded: !root.isAppCollapsed(modelData.app)

                                    Layout.fillWidth: true
                                    spacing: expanded ? Constants.size2Xs + 2 : 0

                                    Behavior on spacing {
                                        NumberAnimation {
                                            duration: Constants.animNormal
                                            easing.type: Easing.OutCubic
                                        }
                                    }

                                    Item {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 39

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
                                            radius: Tokens.radiusSm
                                            color: Tokens.hardShadowColor
                                        }

                                        Rectangle {
                                            x: 0
                                            y: folderMouse.pressed ? Tokens.pressShiftY : 0
                                            width: parent.width
                                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                            radius: Tokens.radiusSm
                                            color: folderHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1
                                            border.width: Tokens.outlineWidth
                                            border.color: folderHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: Constants.sizeSm
                                                anchors.rightMargin: Constants.sizeXs + 2
                                                spacing: Constants.sizeXs

                                                SvgIcon {
                                                    icon: "pixel-folder"
                                                    crisp: true
                                                    iconSize: 14
                                                    flat: true
                                                    iconColor: Tokens.accent
                                                }

                                                ThemedText {
                                                    text: appGroupCol.modelData.app
                                                    font.weight: Font.Bold
                                                    customSize: Constants.sizeSm
                                                    color: Tokens.textPrimary
                                                    Layout.fillWidth: true
                                                    elide: Text.ElideRight
                                                }

                                                // RPG Quantity Chip
                                                Rectangle {
                                                    implicitHeight: 19
                                                    implicitWidth: groupCountText.implicitWidth + 10
                                                    radius: Tokens.radiusXs
                                                    color: Tokens.surfaceAccentWarm
                                                    border.width: 1
                                                    border.color: Tokens.outlineActive

                                                    ThemedText {
                                                        id: groupCountText
                                                        anchors.centerIn: parent
                                                        text: "×" + (appGroupCol.modelData.items ? appGroupCol.modelData.items.length : 0)
                                                        customSize: 9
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
                                                    iconSize: 13
                                                    flat: true
                                                    iconColor: Tokens.textMuted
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
                                            spacing: Constants.size2Xs + 2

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
                                                    showAppBadge: false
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
                        spacing: Constants.size2Xs + 2
                        ScrollBar.vertical: VeyraScrollBar {}

                        displaced: Transition {
                            NumberAnimation {
                                properties: "y"
                                duration: Constants.animNormal
                                easing.type: Easing.OutQuint
                            }
                        }

                        delegate: NotificationItemDelegate {
                            width: historyView.width
                            notifData: modelData.notifData
                            notificationService: root.notificationService
                            itemIndex: index
                            currentTime: root.currentTime
                            showAppBadge: true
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

        // Compact RPG Footer Status Strip
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 22
            spacing: 6

            ThemedText {
                text: "▸"
                customSize: 9
                font.bold: true
                color: Tokens.accent
            }

            ThemedText {
                Layout.fillWidth: true
                text: root.isDndActive
                    ? "Silent mode — alerts tucked into pocket"
                    : (root.totalCount > 0
                        ? "Click item to dismiss · click pouch to fold"
                        : "Ready for incoming alerts")
                customSize: 9
                color: Tokens.textMuted
                elide: Text.ElideRight
            }

            KeycapBadge {
                text: "Esc"
                compact: true
            }

            ThemedText {
                text: "close"
                customSize: 9
                color: Tokens.textMuted
            }
        }
    }
}
