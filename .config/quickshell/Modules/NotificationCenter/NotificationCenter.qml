import Qt5Compat.GraphicalEffects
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
                spacing: Constants.sizeXs
                Layout.alignment: Qt.AlignVCenter

                SvgIconButton {
                    isActive: root.notificationService && root.notificationService.dndEnabled
                    icon: isActive ? "bell-off" : "bell"
                    iconColor: isActive ? Theme.fg : Theme.accent
                    iconSize: Constants.sizeSm
                    textIcon: DisplayProfileService.gameModeActive ? "Game Mode" : (root.notificationService && root.notificationService.quietHoursActive ? "Quiet" : (root.notificationService && root.notificationService.mediaDndActive ? "Media" : (SettingsService.notificationsDndEnabled ? "DND on" : "Mute")))
                    textIconSize: Constants.sizeSm
                    useCustomWidth: true
                    disabled: DisplayProfileService.gameModeActive || (root.notificationService && (root.notificationService.quietHoursActive || root.notificationService.mediaDndActive))
                    onClicked: {
                        SettingsService.notificationsDndEnabled = !SettingsService.notificationsDndEnabled;
                    }
                }

                SvgIconButton {
                    icon: "trash"
                    iconSize: Constants.sizeSm
                    iconColor: Theme.muted
                    hoverColor: Chrome.attention
                    textIcon: "Clear All"
                    textIconSize: Constants.sizeSm
                    onClicked: {
                        if (notificationService && notificationService.historyList && notificationService.historyList.count > 0)
                            root.startClearAllAnimation();

                    }
                    useCustomWidth: true
                    disabled: !notificationService || !notificationService.historyList || notificationService.historyList.count === 0 || root.isClearingAll
                }

            }

        }

        ThemedSearchBar {
            Layout.fillWidth: true
            preferredHeight: 36
            customSize: Constants.sizeSm
            backgroundColor: Theme.bgSecondary
            backgroundRadius: Chrome.radiusMd
            autoFocus: false
            placeholderText: "Search notifications…"
            onSearchRequested: (value) => {
                root.searchQuery = value;
                root.rebuildFilteredEntries();
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeXs

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 34
                radius: Chrome.radiusMd
                color: Theme.bgSecondary
                border.width: Chrome.borderWidth
                border.color: Chrome.borderColor

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 3

                    Repeater {
                        model: [
                            { id: "all", label: "All" },
                            { id: "apps", label: "Apps" },
                            { id: "system", label: "System" }
                        ]
                        delegate: Rectangle {
                            id: segPill
                            required property var modelData
                            readonly property bool isActive: root.filterMode === modelData.id

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Chrome.radiusSm
                            color: isActive ? Theme.accent : (segHover.hovered ? Chrome.accentTint : "transparent")

                            ThemedText {
                                anchors.centerIn: parent
                                text: segPill.modelData.label
                                customSize: Constants.sizeXs + 1
                                font.weight: segPill.isActive ? Font.Bold : Font.DemiBold
                                color: segPill.isActive ? Theme.bg : (segHover.hovered ? Theme.accent : Theme.muted)

                                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            }

                            HoverHandler {
                                id: segHover
                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                onTapped: root.setFilter(segPill.modelData.id)
                            }

                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        }
                    }
                }
            }

            Rectangle {
                Layout.preferredHeight: 34
                Layout.preferredWidth: groupPillRow.implicitWidth + Constants.sizeMd * 2
                radius: Chrome.radiusMd
                color: root.groupByApp ? Chrome.accentTint : (groupPillHover.hovered ? Theme.bgTertiary : Theme.bgSecondary)
                border.width: Chrome.borderWidth
                border.color: root.groupByApp ? Chrome.accentTintStrong : Chrome.borderColor

                RowLayout {
                    id: groupPillRow
                    anchors.centerIn: parent
                    spacing: 5

                    SvgIcon {
                        icon: "folder"
                        iconSize: 14
                        flat: true
                        iconColor: root.groupByApp ? Theme.accent : Theme.muted
                    }

                    ThemedText {
                        text: "Folders"
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.DemiBold
                        color: root.groupByApp ? Theme.accent : Theme.muted
                    }
                }

                HoverHandler {
                    id: groupPillHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: root.groupByApp = !root.groupByApp
                }

                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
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
                clip: true

                GhostEmptyState {
                    id: emptyState

                    anchors.centerIn: parent
                    icon: "bell"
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

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 38
                                        radius: Chrome.radiusMd
                                        color: folderHover.hovered ? Theme.bgTertiary : Theme.bgSecondary
                                        border.width: Chrome.borderWidth
                                        border.color: folderHover.hovered ? Chrome.accentTintStrong : Chrome.borderColor

                                        MouseArea {
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleAppCollapsed(appGroupCol.modelData.app)

                                            HoverHandler {
                                                id: folderHover
                                                cursorShape: Qt.PointingHandCursor
                                            }
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: Constants.sizeMd
                                            anchors.rightMargin: Constants.sizeSm
                                            spacing: Constants.sizeXs

                                            SvgIcon {
                                                icon: "folder"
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
                                                color: Chrome.accentTint
                                                border.width: Chrome.borderWidth
                                                border.color: Chrome.accentTintStrong

                                                ThemedText {
                                                    id: groupCountText
                                                    anchors.centerIn: parent
                                                    text: String(appGroupCol.modelData.items ? appGroupCol.modelData.items.length : 0)
                                                    customSize: Constants.sizeXs
                                                    font.weight: Font.Bold
                                                    font.features: ({ "tnum": 1 })
                                                    color: Theme.accent
                                                }
                                            }

                                            SvgIconButton {
                                                icon: "trash"
                                                iconSize: Constants.sizeXs + 2
                                                padding: Constants.size2Xs
                                                flat: true
                                                iconColor: Theme.muted
                                                hoverColor: Chrome.attention
                                                onClicked: root.clearAppNotifications(appGroupCol.modelData.items)
                                            }

                                            SvgIcon {
                                                icon: "chevron-down"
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

                                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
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
