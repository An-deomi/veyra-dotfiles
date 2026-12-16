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

    readonly property int cols: 9
    readonly property int cellW: 48
    readonly property int cellH: 44
    readonly property int searchBarHeight: Constants.size4Xl
    readonly property int tabsHeight: 36
    readonly property int gridHeight: cellH * 6
    readonly property int footerHeight: 22
    readonly property int layoutSpacing: Constants.sizeSm

    implicitWidth: cols * cellW
    implicitHeight: searchBarHeight + tabsHeight + gridHeight + footerHeight + layoutSpacing * 3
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
        cat = (i + categories.length) % categories.length;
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

        Item {
            id: topSearchContainer

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.searchBarHeight
            visible: !SettingsService.barConvexMode
        }

        Row {
            id: tabs

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.tabsHeight

            Repeater {
                model: root.categories

                delegate: Item {
                    id: tabItem

                    required property var modelData
                    required property int index

                    readonly property bool isActive: root.cat === tabItem.index && root.query === ""

                    width: tabs.width / root.categories.length
                    height: tabs.height

                    HoverHandler {
                        id: tabHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        id: tabTap
                        onTapped: {
                            root.setCat(tabItem.index);
                            searchField.textField.forceActiveFocus();
                        }
                    }

                    Rectangle {
                        visible: tabItem.isActive
                        x: 2
                        y: 4
                        width: Math.max(0, parent.width - 4)
                        height: Math.max(0, parent.height - 6)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 2
                        y: tabTap.pressed ? 4 : 2
                        width: Math.max(0, parent.width - 4)
                        height: Math.max(0, parent.height - 6)
                        radius: Tokens.radiusSm
                        color: tabItem.isActive
                            ? Tokens.accent
                            : (tabHover.hovered ? Tokens.surface2 : "transparent")
                        border.width: (tabItem.isActive || tabHover.hovered) ? Tokens.outlineWidth : 0
                        border.color: tabItem.isActive ? Tokens.outlineContrast : Tokens.outlineSubtle

                        Behavior on y {
                            NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                        }

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }

                        Behavior on border.color {
                            ColorAnimation { duration: Constants.animFast }
                        }

                        ThemedText {
                            anchors.centerIn: parent
                            text: tabItem.modelData.label
                            customSize: tabItem.index === 0 ? Constants.sizeXs : Constants.sizeLg
                            font.family: tabItem.index === 0 ? Constants.fontFamily : "Noto Color Emoji"
                            font.weight: tabItem.isActive ? Font.Bold : Font.Normal
                            color: tabItem.isActive ? Tokens.surface0 : Tokens.textPrimary
                        }
                    }
                }
            }
        }

        GridView {
            id: grid

            Layout.fillWidth: true
            Layout.fillHeight: true
            cellWidth: root.cellW
            cellHeight: root.cellH
            clip: true
            model: root.results
            currentIndex: 0
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds

            highlight: Item {
                Rectangle {
                    x: 2
                    y: 4
                    width: Math.max(0, parent.width - 4)
                    height: Math.max(0, parent.height - 4)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 2
                    y: 2
                    width: Math.max(0, parent.width - 4)
                    height: Math.max(0, parent.height - 4)
                    radius: Tokens.radiusMd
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
                    font.pixelSize: 24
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

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.footerHeight
            spacing: Constants.sizeSm

            ThemedText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                color: Tokens.accent
                font.weight: Font.DemiBold
                customSize: Constants.sizeXs
                text: (root.results.length > 0 && grid.currentIndex >= 0 && grid.currentIndex < root.results.length)
                    ? root.results[grid.currentIndex].n.replace(/_/g, " ")
                    : "No results"
            }

            ThemedText {
                color: Tokens.textMuted
                customSize: Constants.sizeXs
                text: "Tab category  ·  Esc close"
            }
        }

        Item {
            id: bottomSearchContainer

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: root.searchBarHeight
            visible: SettingsService.barConvexMode
        }
    }

    RowLayout {
        id: searchRow

        parent: SettingsService.barConvexMode ? bottomSearchContainer : topSearchContainer
        anchors.fill: parent
        spacing: Constants.sizeXs

        ThemedSearchBar {
            id: searchField

            Layout.fillWidth: true
            preferredHeight: root.searchBarHeight
            backgroundColor: Tokens.surface1
            backgroundRadius: Tokens.radiusMd
            placeholderText: "Search emoji..."
            customSize: Constants.sizeMd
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
