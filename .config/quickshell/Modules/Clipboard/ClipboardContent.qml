import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Clipboard.Components

Item {
    id: root

    property var widget: null
    property string searchText: ""
    property alias initialFocusItem: searchField
    property int maxVisibleItems: 6
    readonly property bool isSearching: searchField.text.trim() !== ""
    readonly property int currentItemCount: ClipboardService.filteredModel ? ClipboardService.filteredModel.count : 0
    readonly property int totalHistoryCount: ClipboardService.model ? ClipboardService.model.count : 0
    readonly property int pinnedCount: ClipboardService.pinnedEntries ? ClipboardService.pinnedEntries.length : 0
    readonly property int pinLimit: Math.max(1, ClipboardService.maxPinnedEntries)
    property int preferredContentWidth: 640
    readonly property int topBarHeight: 46
    readonly property int bentoBodyHeight: 294
    readonly property int searchBarHeight: 38
    readonly property int footerHeight: 22
    readonly property int layoutSpacing: 10
    readonly property int wellPadding: 6
    readonly property int itemHeight: 42
    readonly property int listSpacing: 5
    readonly property string deckIcon: {
        if (ClipboardService.currentFilter === "pinned")
            return "pixel-save";
        if (ClipboardService.currentFilter === "text")
            return "pixel-note";
        if (ClipboardService.currentFilter === "images")
            return "pixel-picture";
        return "pixel-cassette";
    }
    readonly property string deckModeTag: {
        if (ClipboardService.currentFilter === "pinned")
            return "SAVES";
        if (ClipboardService.currentFilter === "text")
            return "TEXT";
        if (ClipboardService.currentFilter === "images")
            return "SNAPS";
        if (root.isSearching)
            return "FIND";
        return "REC";
    }
    readonly property string deckSubtitle: {
        if (ClipboardService.pinStatus !== "")
            return ClipboardService.pinStatus;
        if (ClipboardService.currentFilter === "pinned") {
            return root.pinnedCount > 0
                ? (root.pinnedCount + (root.pinnedCount === 1 ? " pinned save" : " pinned saves"))
                : "No pinned saves yet";
        }
        if (root.totalHistoryCount === 0 && root.pinnedCount === 0)
            return "Deck empty";
        return root.totalHistoryCount + (root.totalHistoryCount === 1 ? " clip" : " clips")
            + " · " + root.pinnedCount + " saved";
    }

    function filterCount(filterKey) {
        if (filterKey === "pinned")
            return ClipboardService.pinnedEntries.length;
        if (filterKey === "all")
            return ClipboardService.model.count;
        let count = 0;
        for (let i = 0; i < ClipboardService.model.count; i++) {
            let item = ClipboardService.model.get(i);
            if (filterKey === "images" && item.isImage)
                count++;
            else if (filterKey === "text" && !item.isImage)
                count++;
        }
        return count;
    }
    property bool isClearingAll: false

    function closeWidget() {
        if (root.widget && typeof root.widget.close === "function")
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
        else
            AppState.closeWidget("clipboard");
    }

    function startClearAllAnimation() {
        if (isClearingAll || ClipboardService.filteredModel.count === 0)
            return ;

        SettingsService.playUiSound("ui-tick");
        isClearingAll = true;
    }

    function resetClipboard() {
        isClearingAll = false;
        clipboardView.currentIndex = 0;
        searchField.text = "";
        ClipboardService.filterClipboard("", "all");
        ClipboardService.refresh();
        searchField.forceActiveFocus();
    }

    implicitWidth: preferredContentWidth
    implicitHeight: SettingsService.barConvexMode
        ? (topBarHeight + bentoBodyHeight + searchBarHeight + footerHeight + layoutSpacing * 3)
        : (topBarHeight + bentoBodyHeight + footerHeight + layoutSpacing * 2)
    width: parent && parent.width > 0 ? parent.width : implicitWidth
    height: parent && parent.height > 0 ? parent.height : implicitHeight
    Component.onCompleted: {
        resetClipboard();
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.layoutSpacing

        // Top Bento Row: Search Bar (Island) + Memory Deck Identity Badge
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.topBarHeight
            spacing: root.layoutSpacing

            Item {
                id: topSearchContainer

                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: !SettingsService.barConvexMode
            }

            Card {
                Layout.fillWidth: SettingsService.barConvexMode
                Layout.preferredWidth: SettingsService.barConvexMode ? -1 : 210
                Layout.fillHeight: true
                backgroundColor: Tokens.surface1
                borderColor: Tokens.outlineStrong
                cardRadius: Tokens.radiusMd
                contentPadding: 6
                shadowOffset: Tokens.cardShadowOffset

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        Layout.alignment: Qt.AlignVCenter
                        radius: Tokens.radiusSm
                        color: Tokens.surface0
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: root.deckIcon
                            crisp: true
                            iconSize: 16
                            flat: true
                            iconColor: Tokens.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 5

                            ThemedText {
                                text: "MEMORY DECK"
                                customSize: 8
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: 0.8
                                color: Tokens.textMuted
                            }

                            Rectangle {
                                implicitWidth: modeTagText.implicitWidth + 8
                                implicitHeight: 14
                                radius: Tokens.radiusXs
                                color: Tokens.surfaceAccentWarm
                                border.width: 1
                                border.color: Tokens.outlineActive

                                ThemedText {
                                    id: modeTagText

                                    anchors.centerIn: parent
                                    text: root.deckModeTag
                                    customSize: 8
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    color: Tokens.accent
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: "Clip Reel"
                            customSize: Constants.sizeSm
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Main Bento Body: Left Rail (Banks + Tape Meter) + Right Recessed Deck Well
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.bentoBodyHeight
            spacing: root.layoutSpacing

            // Left Bento Rail
            ColumnLayout {
                Layout.fillWidth: false
                Layout.preferredWidth: 168
                Layout.fillHeight: true
                spacing: 8

                // Card 1: DECK BANKS
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.preferredHeight: deckBanksCol.implicitHeight + 16 + Tokens.cardShadowOffset
                    backgroundColor: Tokens.surface1
                    borderColor: Tokens.outlineStrong
                    cardRadius: Tokens.radiusMd
                    contentPadding: 8
                    shadowOffset: Tokens.cardShadowOffset

                    ColumnLayout {
                        id: deckBanksCol

                        anchors.fill: parent
                        spacing: 6

                        ThemedText {
                            Layout.fillWidth: true
                            text: "DECK BANKS"
                            customSize: 9
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            font.letterSpacing: 1
                            color: Tokens.textMuted
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Repeater {
                                model: [
                                    { "key": "all", "label": "All", "icon": "pixel-cassette" },
                                    { "key": "pinned", "label": "Pinned", "icon": "pixel-star-filled" },
                                    { "key": "text", "label": "Text", "icon": "pixel-note" },
                                    { "key": "images", "label": "Images", "icon": "pixel-picture" }
                                ]

                                delegate: Rectangle {
                                    id: filterChip

                                    property var filterData: modelData
                                    readonly property bool isActive: ClipboardService.currentFilter === filterData.key

                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    radius: Tokens.radiusSm
                                    color: filterChip.isActive
                                        ? Tokens.accent
                                        : (chipHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface0)
                                    border.width: (filterChip.isActive || chipHover.hovered) ? Tokens.outlineWidth : 1
                                    border.color: filterChip.isActive
                                        ? Tokens.outlineContrast
                                        : (chipHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 6

                                        ThemedText {
                                            visible: filterChip.isActive
                                            text: "▸"
                                            customSize: 9
                                            font.bold: true
                                            color: Tokens.surface0
                                        }

                                        SvgIcon {
                                            icon: filterChip.filterData.icon
                                            crisp: true
                                            iconSize: 12
                                            flat: true
                                            iconColor: filterChip.isActive
                                                ? Tokens.surface0
                                                : (chipHover.hovered ? Tokens.accent : Tokens.textMuted)
                                        }

                                        ThemedText {
                                            Layout.fillWidth: true
                                            text: filterChip.filterData.label
                                            customSize: Constants.sizeXs + 1
                                            font.bold: true
                                            color: filterChip.isActive
                                                ? Tokens.surface0
                                                : (chipHover.hovered ? Tokens.accent : Tokens.textPrimary)
                                            elide: Text.ElideRight

                                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                        }

                                        ThemedText {
                                            text: String(root.filterCount(filterChip.filterData.key))
                                            customSize: 9
                                            font.bold: true
                                            font.features: ({ "tnum": 1 })
                                            color: filterChip.isActive ? Tokens.surface0 : Tokens.textMuted
                                            opacity: filterChip.isActive ? 0.85 : 1
                                        }
                                    }

                                    HoverHandler {
                                        id: chipHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    TapHandler {
                                        onTapped: {
                                            if (ClipboardService.currentFilter !== filterChip.filterData.key)
                                                SettingsService.playUiSound("ui-tick");
                                            ClipboardService.filterClipboard(searchField.text, filterChip.filterData.key);
                                            clipboardView.currentIndex = ClipboardService.filteredModel.count > 0 ? 0 : -1;
                                            root.isClearingAll = false;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Card 2: TAPE METER + Sync/Wipe
                Card {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    backgroundColor: Tokens.surface1
                    borderColor: Tokens.outlineStrong
                    cardRadius: Tokens.radiusMd
                    contentPadding: 8
                    shadowOffset: Tokens.cardShadowOffset

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 6

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            ThemedText {
                                text: ClipboardService.currentFilter === "pinned" ? "SAVES" : "TAPE"
                                customSize: 9
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: 0.8
                                color: Tokens.textMuted
                            }

                            Item { Layout.fillWidth: true }

                            ThemedText {
                                text: ClipboardService.currentFilter === "pinned"
                                    ? (String(root.pinnedCount).padStart(2, "0") + "/" + String(root.pinLimit))
                                    : (String(root.totalHistoryCount).padStart(2, "0") + " · " + String(root.pinnedCount) + " SAV")
                                customSize: 9
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Tokens.textPrimary
                            }
                        }

                        PixelSegmentedBar {
                            Layout.fillWidth: true
                            implicitHeight: 10
                            segments: 10
                            from: 0
                            to: ClipboardService.currentFilter === "pinned" ? root.pinLimit : Math.max(50, root.totalHistoryCount)
                            value: ClipboardService.currentFilter === "pinned" ? root.pinnedCount : root.totalHistoryCount
                            accentColor: Tokens.accent
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: root.deckSubtitle
                            customSize: 9
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: ClipboardService.pinStatus !== "" ? Tokens.accent : Tokens.textMuted
                        }

                        Item { Layout.fillHeight: true }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            // Sync / Reload pill
                            Item {
                                id: syncPill

                                Layout.fillWidth: true
                                implicitHeight: 28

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
                                    y: syncMouse.pressed ? Tokens.pressShiftY : 0
                                    width: parent.width
                                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                    radius: Tokens.radiusSm
                                    color: syncMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0
                                    border.width: Tokens.outlineWidth
                                    border.color: syncMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        SvgIcon {
                                            icon: "pixel-refresh"
                                            crisp: true
                                            iconSize: 11
                                            flat: true
                                            iconColor: syncMouse.containsMouse ? Tokens.accent : Tokens.textMuted
                                        }

                                        ThemedText {
                                            text: "Sync"
                                            customSize: 10
                                            font.bold: true
                                            color: syncMouse.containsMouse ? Tokens.accent : Tokens.textPrimary
                                        }
                                    }
                                }

                                MouseArea {
                                    id: syncMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        SettingsService.playUiSound("ui-tick");
                                        ClipboardService.refresh();
                                    }
                                }

                                ThemedTooltip {
                                    visible: syncMouse.containsMouse
                                    text: "Refresh clipboard reel"
                                }
                            }

                            // Wipe / Clear pill
                            Item {
                                id: clearAllPill

                                readonly property bool isDisabled: ClipboardService.filteredModel.count === 0 || root.isClearingAll

                                Layout.fillWidth: true
                                implicitHeight: 28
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
                                    y: clearAllMouse.pressed && !clearAllPill.isDisabled ? Tokens.pressShiftY : 0
                                    width: parent.width
                                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                    radius: Tokens.radiusSm
                                    color: clearAllMouse.pressed && !clearAllPill.isDisabled
                                        ? Tokens.surfaceDangerStrong
                                        : (clearAllMouse.containsMouse && !clearAllPill.isDisabled ? Tokens.dangerTint : Tokens.surface0)
                                    border.width: Tokens.outlineWidth
                                    border.color: clearAllMouse.containsMouse && !clearAllPill.isDisabled ? Tokens.danger : Tokens.outlineSubtle

                                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 4

                                        SvgIcon {
                                            icon: "pixel-trash"
                                            crisp: true
                                            iconSize: 11
                                            flat: true
                                            iconColor: clearAllMouse.containsMouse && !clearAllPill.isDisabled ? Tokens.danger : Tokens.textMuted
                                        }

                                        ThemedText {
                                            text: ClipboardService.currentFilter === "pinned" ? "Clear" : "Wipe"
                                            customSize: 10
                                            font.bold: true
                                            color: clearAllMouse.containsMouse && !clearAllPill.isDisabled ? Tokens.danger : Tokens.textPrimary
                                        }
                                    }
                                }

                                MouseArea {
                                    id: clearAllMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: !clearAllPill.isDisabled
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: root.startClearAllAnimation()
                                }

                                ThemedTooltip {
                                    visible: clearAllMouse.containsMouse
                                    text: ClipboardService.currentFilter === "pinned" ? "Clear all pinned saves" : "Wipe unpinned history"
                                }
                            }
                        }
                    }
                }
            }

            // Right Bento Deck Well
            Rectangle {
                id: deckWell

                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Tokens.radiusMd
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong
                clip: true

                // 4-corner pixel deck brackets
                Item {
                    anchors.fill: parent
                    z: 5
                    opacity: 0.55

                    Rectangle { x: 4; y: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { x: 4; y: 4; width: 2; height: 6; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 2; height: 6; color: Tokens.accent }
                    Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: Tokens.accent }
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: root.wellPadding
                    clip: true

                    GhostEmptyState {
                        anchors.centerIn: parent
                        icon: root.isSearching
                            ? "pixel-search"
                            : (ClipboardService.currentFilter === "pinned" ? "pixel-save" : "pixel-cassette")
                        crisp: true
                        iconSize: 44
                        visible: opacity > 0.001
                        opacity: (ClipboardService.filteredModel.count === 0 && !ClipboardService.isDeleting && !root.isClearingAll) ? 1 : 0
                        text: ClipboardService.currentFilter === "pinned"
                            ? (root.isSearching ? "No matching saves in bank" : "No saved slots yet — star a clip")
                            : (root.isSearching
                                ? "No matching slots in deck"
                                : (ClipboardService.currentFilter === "images" ? "No captured images on reel" : "Tape deck is empty…"))
                        isAnimating: visible

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Item {
                        id: listContainer

                        anchors.fill: parent
                        visible: ClipboardService.filteredModel.count > 0 || root.isClearingAll
                        opacity: root.isClearingAll ? 0 : 1
                        x: root.isClearingAll ? 40 : 0
                        scale: root.isClearingAll ? 0.94 : 1
                        transformOrigin: Item.Center

                        ListView {
                            id: clipboardView

                            anchors.fill: parent
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            model: ClipboardService.filteredModel
                            spacing: root.listSpacing
                            currentIndex: ClipboardService.filteredModel.count > 0 ? 0 : -1
                            highlightResizeDuration: 0
                            highlightMoveDuration: Constants.animFast
                            highlightFollowsCurrentItem: true
                            visible: ClipboardService.filteredModel.count > 0
                            Keys.onPressed: function(event) {
                                if (event.key === Qt.Key_Down) {
                                    if (SettingsService.barConvexMode && clipboardView.currentIndex === ClipboardService.filteredModel.count - 1) {
                                        searchField.forceActiveFocus();
                                        clipboardView.currentIndex = -1;
                                    } else {
                                        clipboardView.currentIndex = Math.min(clipboardView.currentIndex + 1, ClipboardService.filteredModel.count - 1);
                                    }
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Up) {
                                    if (!SettingsService.barConvexMode && clipboardView.currentIndex === 0) {
                                        searchField.forceActiveFocus();
                                        clipboardView.currentIndex = -1;
                                    } else {
                                        clipboardView.currentIndex = Math.max(clipboardView.currentIndex - 1, 0);
                                    }
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    let idx = clipboardView.currentIndex;
                                    if (idx >= 0) {
                                        let item = ClipboardService.filteredModel.get(idx);
                                        SettingsService.playUiSound("ui-tick");
                                        ClipboardService.copyEntry(item, root.closeWidget);
                                        event.accepted = true;
                                    }
                                } else if (event.key === Qt.Key_Delete) {
                                    let idx = clipboardView.currentIndex;
                                    if (idx >= 0 && ClipboardService.filteredModel.count > idx) {
                                        let item = ClipboardService.filteredModel.get(idx);
                                        SettingsService.playUiSound("ui-tick");
                                        if (item.isPinnedSnapshot) {
                                            ClipboardService.togglePin(item.itemId, item.text, "", false);
                                        } else {
                                            let currentDelegate = clipboardView.currentItem;
                                            if (currentDelegate && typeof currentDelegate.startDeleteAnimation === "function")
                                                currentDelegate.startDeleteAnimation();
                                            else
                                                ClipboardService.deleteItem(idx, item.fullLine);
                                        }
                                        event.accepted = true;
                                    }
                                }
                            }

                            highlight: Item {
                                width: clipboardView.width
                                height: clipboardView.currentItem ? clipboardView.currentItem.height : root.itemHeight
                                z: 1
                                opacity: (clipboardView.currentItem && clipboardView.currentItem.isDeletingAnim) ? 0 : 1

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
                                    y: 0
                                    width: parent.width
                                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                    radius: Tokens.radiusSm
                                    color: Tokens.surfaceAccentWarm
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineActive
                                }

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Constants.animFast
                                    }
                                }
                            }

                            add: Transition {
                                NumberAnimation {
                                    properties: "opacity"
                                    from: 0
                                    to: 1
                                    duration: root.isSearching ? 0 : Constants.animFast
                                    easing.type: Easing.OutQuint
                                }
                            }

                            populate: Transition {
                                NumberAnimation {
                                    properties: "opacity"
                                    from: 0
                                    to: 1
                                    duration: root.isSearching ? 0 : Constants.animFast
                                    easing.type: Easing.OutQuint
                                }
                            }

                            delegate: ClipboardItemDelegate {
                                slotIndex: index
                                isCurrent: clipboardView.currentIndex === index && index >= 0
                                onCopyRequested: function(reqId, pinnedText, isPinnedSnapshot) {
                                    SettingsService.playUiSound("ui-tick");
                                    if (isPinnedSnapshot)
                                        ClipboardService.copyPinnedText(pinnedText, root.closeWidget);
                                    else
                                        ClipboardService.copyItem(reqId, root.closeWidget);
                                }
                                onPinRequested: function(reqId, itemText, fullLine, isImage) {
                                    SettingsService.playUiSound(ClipboardService.isPinned(reqId) ? "ui-tick" : "fav-heart");
                                    ClipboardService.togglePin(reqId, itemText, fullLine, isImage);
                                }
                                onDeleteRequested: function(fullLine) {
                                    SettingsService.playUiSound("ui-tick");
                                    ClipboardService.deleteItem(index, fullLine);
                                }

                                Binding on itemText {
                                    when: model.text !== undefined && model.text !== null
                                    value: model.text
                                }

                                Binding on itemId {
                                    when: model.itemId !== undefined && model.itemId !== null
                                    value: model.itemId
                                }

                                Binding on itemFullLine {
                                    when: model.fullLine !== undefined && model.fullLine !== null
                                    value: model.fullLine
                                }

                                Binding on isImg {
                                    when: model.isImage !== undefined && model.isImage !== null
                                    value: model.isImage
                                }

                                Binding on isPinned {
                                    when: model.isPinned !== undefined && model.isPinned !== null
                                    value: model.isPinned
                                }

                                Binding on isPinnedSnapshot {
                                    when: model.isPinnedSnapshot !== undefined && model.isPinnedSnapshot !== null
                                    value: model.isPinnedSnapshot
                                }

                                Binding on pinnedText {
                                    when: model.pinnedText !== undefined && model.pinnedText !== null
                                    value: model.pinnedText
                                }
                            }

                            ScrollBar.vertical: VeyraScrollBar {}
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Constants.animFast + 30
                                easing.type: Easing.OutQuad
                            }
                        }

                        Behavior on x {
                            NumberAnimation {
                                duration: Constants.animFast + 30
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: Constants.animFast + 30
                                easing.type: Easing.OutCubic
                                onRunningChanged: {
                                    if (!running && root.isClearingAll) {
                                        if (ClipboardService.currentFilter === "pinned")
                                            ClipboardService.clearPinnedItems();
                                        else
                                            ClipboardService.clearHistory();
                                        root.isClearingAll = false;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom Search Bar Container (Convex mode)
        Item {
            id: bottomSearchContainer

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.searchBarHeight
            visible: SettingsService.barConvexMode
        }

        // Compact Footer Strip
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.footerHeight
            spacing: 6

            ThemedText {
                text: "▸"
                customSize: 9
                font.bold: true
                color: Tokens.accent
            }

            KeycapBadge {
                text: "↑↓"
                compact: true
            }

            ThemedText {
                text: "nav"
                customSize: 9
                color: Tokens.textMuted
            }

            KeycapBadge {
                text: "Enter"
                compact: true
                accent: true
            }

            ThemedText {
                text: "paste"
                customSize: 9
                color: Tokens.textMuted
            }

            KeycapBadge {
                text: "Del"
                compact: true
            }

            ThemedText {
                text: "drop"
                customSize: 9
                color: Tokens.textMuted
            }

            Item { Layout.fillWidth: true }

            ThemedText {
                text: String(root.currentItemCount) + (root.currentItemCount === 1 ? " slot" : " slots")
                customSize: 9
                font.bold: true
                font.features: ({ "tnum": 1 })
                color: Tokens.textMuted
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

    RowLayout {
        id: searchRow

        parent: SettingsService.barConvexMode ? bottomSearchContainer : topSearchContainer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: SettingsService.barConvexMode ? root.searchBarHeight : (root.topBarHeight - Tokens.cardShadowOffset)
        spacing: Constants.sizeXs

        ThemedSearchBar {
            id: searchField

            Layout.fillWidth: true
            preferredHeight: SettingsService.barConvexMode ? root.searchBarHeight : (root.topBarHeight - Tokens.cardShadowOffset)
            searchIcon: "pixel-search"
            crispIcon: true
            backgroundColor: Tokens.surface1
            backgroundRadius: Tokens.radiusSm
            placeholderText: "Search tape reel & saved slots…"
            onSearchRequested: (text) => {
                return ClipboardService.filterClipboard(text, ClipboardService.currentFilter);
            }
            customSize: Constants.sizeSm
            textField.Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
                    if (ClipboardService.filteredModel.count > 0)
                        clipboardView.currentIndex = (clipboardView.currentIndex + 1) % ClipboardService.filteredModel.count;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
                    if (ClipboardService.filteredModel.count > 0)
                        clipboardView.currentIndex = (clipboardView.currentIndex - 1 + ClipboardService.filteredModel.count) % ClipboardService.filteredModel.count;
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    let idx = clipboardView.currentIndex >= 0 ? clipboardView.currentIndex : 0;
                    if (ClipboardService.filteredModel.count > idx) {
                        let item = ClipboardService.filteredModel.get(idx);
                        SettingsService.playUiSound("ui-tick");
                        ClipboardService.copyEntry(item, root.closeWidget);
                        event.accepted = true;
                    }
                } else if (event.key === Qt.Key_Delete) {
                    let idx = clipboardView.currentIndex;
                    if (idx >= 0 && ClipboardService.filteredModel.count > idx) {
                        let item = ClipboardService.filteredModel.get(idx);
                        SettingsService.playUiSound("ui-tick");
                        if (item.isPinnedSnapshot) {
                            ClipboardService.togglePin(item.itemId, item.text, "", false);
                        } else {
                            let currentDelegate = clipboardView.currentItem;
                            if (currentDelegate && typeof currentDelegate.startDeleteAnimation === "function")
                                currentDelegate.startDeleteAnimation();
                            else
                                ClipboardService.deleteItem(idx, item.fullLine);
                        }
                        event.accepted = true;
                    }
                } else if (event.key === Qt.Key_Escape) {
                    root.closeWidget();
                    event.accepted = true;
                }
            }
        }
    }
}
