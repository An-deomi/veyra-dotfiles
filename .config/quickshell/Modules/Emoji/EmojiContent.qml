import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property var widget: null
    property alias initialFocusItem: searchField
    readonly property string recentsPath: XdgPaths.cacheDir + "/emoji_recent.json"
    readonly property var categories: [
        { "label": "All", "group": "" },
        { "label": "😀", "group": "Smileys & Emotion" },
        { "label": "👋", "group": "People & Body" },
        { "label": "🐻", "group": "Animals & Nature" },
        { "label": "🍔", "group": "Food & Drink" },
        { "label": "✈️", "group": "Travel & Places" },
        { "label": "⚽", "group": "Activities" },
        { "label": "💡", "group": "Objects" },
        { "label": "🔣", "group": "Symbols" },
        { "label": "🏁", "group": "Flags" }
    ]

    property var all: []
    property var byChar: ({})
    property var recents: []
    property string query: ""
    property var results: []
    property int cat: 0
    property double _lastResetMs: 0

    readonly property int cols: 8
    readonly property int cellW: 46
    readonly property int cellH: 42
    readonly property int topBarHeight: 44
    readonly property int bentoBodyHeight: 268
    readonly property int searchBarHeight: 38
    readonly property int footerHeight: 22
    readonly property int layoutSpacing: 10
    readonly property int wellPadding: 6
    readonly property var currentEmoji: (root.results.length > 0 && grid.currentIndex >= 0 && grid.currentIndex < root.results.length)
        ? root.results[grid.currentIndex]
        : null

    implicitWidth: 564
    implicitHeight: SettingsService.barConvexMode
        ? (topBarHeight + bentoBodyHeight + searchBarHeight + footerHeight + layoutSpacing * 3)
        : (topBarHeight + bentoBodyHeight + footerHeight + layoutSpacing * 2)
    width: parent && parent.width > 0 ? parent.width : implicitWidth
    height: parent && parent.height > 0 ? parent.height : implicitHeight

    function closeWidget() {
        if (root.widget && typeof root.widget.close === "function")
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
        else
            AppState.closeWidget("emoji");
    }

    function populateData(data) {
        if (!Array.isArray(data))
            return;
        const m = {};
        for (let i = 0; i < data.length; i++)
            m[data[i].e] = data[i];
        root.byChar = m;
        root.all = data;
        AppState.emojiList = data;
        root.rebuild();
    }

    function rebuild() {
        const q = query.trim().toLowerCase().replace(/\s+/g, "_");
        let out = [];
        if (q === "") {
            if (cat === 0) {
                const seen = {};
                for (let i = 0; i < recents.length; i++) {
                    const it = byChar[recents[i]];
                    if (it) {
                        out.push(it);
                        seen[it.e] = true;
                    }
                }
                for (let j = 0; j < all.length; j++) {
                    if (!seen[all[j].e])
                        out.push(all[j]);
                }
            } else {
                const g = categories[cat].group;
                for (let j = 0; j < all.length; j++) {
                    if (all[j].g === g)
                        out.push(all[j]);
                }
            }
        } else {
            let hits = [];
            for (let i = 0; i < all.length; i++) {
                const item = all[i];
                const names = [item.n].concat(item.a || []);
                let rank = 4;
                for (let k = 0; k < names.length; k++) {
                    const nm = names[k];
                    const r = nm === q ? 0 : (nm.startsWith(q) ? 1 : (nm.indexOf("_" + q) !== -1 ? 2 : (nm.indexOf(q) !== -1 ? 3 : 4)));
                    if (r < rank)
                        rank = r;
                }
                if (rank < 4)
                    hits.push({ "item": item, "rank": rank });
            }
            hits.sort(function(a, b) {
                return a.rank !== b.rank ? a.rank - b.rank : a.item.n.length - b.item.n.length;
            });
            out = hits.map(function(h) { return h.item; });
        }
        results = out;
    }

    function setCat(i) {
        const nextCat = (i + categories.length) % categories.length;
        if (nextCat !== cat)
            SettingsService.playUiSound("ui-tick");
        cat = nextCat;
        if (query !== "" || searchField.text !== "") {
            query = "";
            searchField.text = "";
        }
        rebuild();
        grid.currentIndex = 0;
        grid.positionViewAtBeginning();
    }

    function choose(item) {
        if (!item)
            return;
        SettingsService.playUiSound("ui-tick");
        Quickshell.execDetached(["wl-copy", "--", item.e]);
        let list = [item.e];
        for (let i = 0; i < recents.length; i++) {
            if (recents[i] !== item.e)
                list.push(recents[i]);
        }
        list = list.slice(0, 27);
        root.recents = list;
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$(dirname \"$2\")\" && printf '%s' \"$1\" > \"$2\"", "sh", JSON.stringify(list), recentsPath]);
        root.closeWidget();
    }

    function resetEmoji() {
        const now = Date.now();
        if (now - root._lastResetMs < 250) {
            searchField.textField.forceActiveFocus();
            return;
        }
        root._lastResetMs = now;
        root.query = "";
        root.cat = 0;
        searchField.text = "";
        recentsFile.reload();
        if (AppState.emojiList && AppState.emojiList.length > 0)
            populateData(AppState.emojiList);
        else if (!loadEmojiProc.running)
            loadEmojiProc.running = true;
        rebuild();
        grid.currentIndex = 0;
        grid.positionViewAtBeginning();
        searchField.textField.forceActiveFocus();
    }

    Component.onCompleted: resetEmoji()

    FileView {
        id: recentsFile

        path: root.recentsPath
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (Array.isArray(parsed))
                    root.recents = parsed;
            } catch (e) {
            }
            root.rebuild();
        }
    }

    Process {
        id: loadEmojiProc

        command: ["python3", Quickshell.shellDir + "/emoji/get_emoji.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.populateData(data);
                } catch (e) {
                    console.error("emoji data: " + e);
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.layoutSpacing

        // Top Bento Row: Search Bar (Island) + Emote Dex Badge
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
                Layout.preferredWidth: SettingsService.barConvexMode ? -1 : 192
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
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        Layout.alignment: Qt.AlignVCenter
                        radius: Tokens.radiusSm
                        color: Tokens.surface0
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "pixel-sparkles"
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
                                text: "EMOTE DEX"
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
                                    text: root.query !== "" ? "FIND" : (root.cat === 0 ? "ALL" : "SET")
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
                            text: "Sticker Book"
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

        // Main Bento Body: Left Rail (Preview + Pack Keypad) + Right Grid Well
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: root.bentoBodyHeight
            spacing: root.layoutSpacing

            // Left Bento Rail
            ColumnLayout {
                Layout.fillWidth: false
                Layout.preferredWidth: 164
                Layout.fillHeight: true
                spacing: 8

                // Card 1: Selected Emote Preview
                Card {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 132
                    backgroundColor: Tokens.surface1
                    borderColor: Tokens.outlineStrong
                    cardRadius: Tokens.radiusMd
                    contentPadding: 8
                    shadowOffset: Tokens.cardShadowOffset

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 5

                        RowLayout {
                            Layout.fillWidth: true

                            ThemedText {
                                text: "SELECTED"
                                customSize: 8
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: 0.8
                                color: Tokens.textMuted
                            }

                            Item { Layout.fillWidth: true }

                            ThemedText {
                                text: String(root.results.length)
                                customSize: 9
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Tokens.accent
                            }
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 48
                            Layout.preferredHeight: 48
                            radius: Tokens.radiusSm
                            color: Tokens.surface0
                            border.width: Tokens.outlineWidth
                            border.color: root.currentEmoji ? Tokens.outlineActive : Tokens.outlineSubtle

                            Text {
                                anchors.centerIn: parent
                                visible: root.currentEmoji !== null
                                text: root.currentEmoji ? root.currentEmoji.e : ""
                                font.pixelSize: 28
                                font.family: "Noto Color Emoji"
                            }

                            SvgIcon {
                                anchors.centerIn: parent
                                visible: root.currentEmoji === null
                                icon: "pixel-search"
                                crisp: true
                                iconSize: 18
                                flat: true
                                iconColor: Tokens.textMuted
                            }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: root.currentEmoji ? root.currentEmoji.n.replace(/_/g, " ") : "No results"
                            customSize: 10
                            font.bold: true
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            visible: root.currentEmoji !== null
                            text: root.currentEmoji ? (":" + root.currentEmoji.n + ":") : ""
                            customSize: 9
                            color: Tokens.accent
                            elide: Text.ElideRight
                        }
                    }
                }

                // Card 2: PACKS 2x5 Category Keypad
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

                            ThemedText {
                                text: "PACKS"
                                customSize: 8
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: 0.8
                                color: Tokens.textMuted
                            }

                            Item { Layout.fillWidth: true }

                            ThemedText {
                                text: "Tab"
                                customSize: 8
                                font.bold: true
                                color: Tokens.textMuted
                            }
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignHCenter
                            columns: 5
                            columnSpacing: 3
                            rowSpacing: 3

                            Repeater {
                                model: root.categories

                                delegate: Rectangle {
                                    id: tabItem

                                    required property var modelData
                                    required property int index
                                    readonly property bool isActive: root.cat === tabItem.index && root.query === ""

                                    Layout.preferredWidth: 26
                                    Layout.preferredHeight: 26
                                    radius: Tokens.radiusXs
                                    color: tabItem.isActive
                                        ? Tokens.accent
                                        : (tabHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface0)
                                    border.width: (tabItem.isActive || tabHover.hovered) ? Tokens.outlineWidth : 1
                                    border.color: tabItem.isActive
                                        ? Tokens.outlineContrast
                                        : (tabHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                                    ThemedText {
                                        anchors.centerIn: parent
                                        text: tabItem.modelData.label
                                        customSize: tabItem.index === 0 ? 8 : 13
                                        font.family: tabItem.index === 0 ? Constants.fontFamily : "Noto Color Emoji"
                                        font.bold: tabItem.index === 0
                                        color: tabItem.isActive ? Tokens.surface0 : Tokens.textPrimary
                                    }

                                    HoverHandler {
                                        id: tabHover
                                        cursorShape: Qt.PointingHandCursor
                                    }

                                    TapHandler {
                                        onTapped: {
                                            root.setCat(tabItem.index);
                                            searchField.textField.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        ThemedText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: root.query !== ""
                                ? "Search results"
                                : (root.categories[root.cat].group || "All · Recents")
                            customSize: 9
                            color: Tokens.textMuted
                            elide: Text.ElideRight
                        }
                    }
                }
            }

            // Right Bento Grid Well
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Tokens.radiusMd
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong
                clip: true

                // 4-corner pixel brackets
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
                        icon: "pixel-search"
                        crisp: true
                        iconSize: 40
                        visible: opacity > 0.001
                        opacity: root.results.length === 0 ? 1 : 0
                        text: "No matching emotes"
                        isAnimating: visible

                        Behavior on opacity {
                            NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic }
                        }
                    }

                    GridView {
                        id: grid

                        anchors.fill: parent
                        cellWidth: root.cellW
                        cellHeight: root.cellH
                        clip: true
                        model: root.results
                        currentIndex: 0
                        highlightMoveDuration: 0
                        boundsBehavior: Flickable.StopAtBounds
                        visible: root.results.length > 0
                        ScrollBar.vertical: VeyraScrollBar {}

                        highlight: Item {
                            Rectangle {
                                x: 2
                                y: 4
                                width: Math.max(0, parent.width - 4)
                                height: Math.max(0, parent.height - 4)
                                radius: Tokens.radiusSm
                                color: Tokens.hardShadowColor
                            }

                            Rectangle {
                                x: 2
                                y: 2
                                width: Math.max(0, parent.width - 4)
                                height: Math.max(0, parent.height - 4)
                                radius: Tokens.radiusSm
                                color: Tokens.surfaceAccentWarm
                                border.color: Tokens.outlineActive
                                border.width: Tokens.outlineWidth
                            }
                        }

                        delegate: Item {
                            id: emojiDelegate

                            required property var modelData
                            required property int index

                            width: grid.cellWidth
                            height: grid.cellHeight

                            Text {
                                anchors.centerIn: parent
                                text: emojiDelegate.modelData.e
                                font.pixelSize: 22
                                font.family: "Noto Color Emoji"
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: grid.currentIndex = emojiDelegate.index
                                onPositionChanged: grid.currentIndex = emojiDelegate.index
                                onClicked: root.choose(emojiDelegate.modelData)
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

        // Compact Keycap Footer Strip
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
                text: "Tab"
                compact: true
            }

            ThemedText {
                text: "pack"
                customSize: 9
                color: Tokens.textMuted
            }

            KeycapBadge {
                text: "↑↓←→"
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
                text: "copy"
                customSize: 9
                color: Tokens.textMuted
            }

            Item { Layout.fillWidth: true }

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
            placeholderText: "Search emotes & shortcodes…"
            customSize: Constants.sizeSm
            onSearchRequested: (text) => {
                root.query = text;
                if (text !== "" && root.cat !== 0)
                    root.cat = 0;
                root.rebuild();
                grid.currentIndex = 0;
                grid.positionViewAtBeginning();
            }
            textField.Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    root.closeWidget();
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (root.results.length > 0 && grid.currentIndex >= 0 && grid.currentIndex < root.results.length)
                        root.choose(root.results[grid.currentIndex]);
                } else if (event.key === Qt.Key_Tab) {
                    root.setCat(root.cat + 1);
                } else if (event.key === Qt.Key_Backtab) {
                    root.setCat(root.cat - 1);
                } else if (event.key === Qt.Key_Down) {
                    grid.moveCurrentIndexDown();
                } else if (event.key === Qt.Key_Up) {
                    grid.moveCurrentIndexUp();
                } else if (event.key === Qt.Key_Left) {
                    grid.moveCurrentIndexLeft();
                } else if (event.key === Qt.Key_Right) {
                    grid.moveCurrentIndexRight();
                } else {
                    return;
                }
                event.accepted = true;
            }
        }
    }
}
