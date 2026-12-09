import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

Rectangle {
    id: sidebarRoot

    property var sections: []
    property string activeCategoryId: "personalization"
    property int activeTab: 0
    property string filterText: ""
    // Individual controls matching the query, from Scripts/settings/search_settings.py.
    property var settingMatches: []

    readonly property int normalizedActiveTab: sidebarRoot.activeTab === 3 ? 2 : sidebarRoot.activeTab
    readonly property bool searching: sidebarRoot.filterText.trim() !== ""
    readonly property var activeSection: {
        const list = sidebarRoot.sections || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === sidebarRoot.activeCategoryId)
                return list[i];
        }
        return list.length > 0 ? list[0] : ({ id: "", label: "", items: [] });
    }
    readonly property var globalPageMatches: {
        const q = sidebarRoot.filterText.trim().toLowerCase();
        if (q === "")
            return [];
        const matches = [];
        const list = sidebarRoot.sections || [];
        for (let i = 0; i < list.length; i++) {
            const sec = list[i];
            const items = sec.items || [];
            for (let j = 0; j < items.length; j++) {
                const item = items[j];
                const hay = (item.label + " " + (item.blurb || "") + " " + (item.keywords || "") + " " + sec.label).toLowerCase();
                if (hay.includes(q)) {
                    matches.push({
                        id: item.id,
                        label: item.label,
                        icon: item.icon,
                        blurb: item.blurb || "",
                        sectionLabel: sec.label
                    });
                }
            }
        }
        return matches;
    }

    signal tabClicked(int index)
    signal settingClicked(int page, string label, string group)

    function focusSearch() {
        searchBar.textField.forceActiveFocus();
        searchBar.textField.selectAll();
    }

    function clearSearch() {
        searchBar.text = "";
        sidebarRoot.filterText = "";
    }

    function shortSchemeLabel(raw) {
        const map = {
            "auto": "Auto",
            "scheme-fidelity": "Fidelity",
            "scheme-tonal-spot": "Tonal",
            "scheme-expressive": "Expressive",
            "scheme-vibrant": "Vibrant",
            "scheme-content": "Content",
            "scheme-neutral": "Neutral",
            "scheme-monochrome": "Mono",
            "scheme-rainbow": "Rainbow",
            "scheme-fruit-salad": "Fruit"
        };
        return map[raw] || "Auto";
    }

    function navStatusFor(tabId) {
        if (tabId === 1)
            return SettingsService.barStyle === "convex" ? "Convex" : "Island";
        if (tabId === 17)
            return shortSchemeLabel(SettingsService.matugenSchemeType);
        if (tabId === 10 && SettingsService.notificationsDndEnabled)
            return "DND";
        if (tabId === 13) {
            const p = SettingsService.powerProfile || "";
            if (p === "performance") return "Perf";
            if (p === "power-saver") return "Eco";
            if (p === "balanced") return "Bal";
        }
        return "";
    }

    onFilterTextChanged: {
        if (filterText.trim() === "") {
            settingMatches = [];
            searchDebounce.stop();
            return;
        }
        searchDebounce.restart();
    }

    Timer {
        id: searchDebounce

        interval: 180
        repeat: false
        onTriggered: {
            searchProc.running = false;
            searchProc.running = true;
        }
    }

    Process {
        id: searchProc

        command: ["python3", Quickshell.shellDir + "/Scripts/settings/search_settings.py", sidebarRoot.filterText]
        running: false

        stdout: SplitParser {
            onRead: (data) => {
                try {
                    let parsed = JSON.parse(data.trim());
                    sidebarRoot.settingMatches = Array.isArray(parsed) ? parsed : [];
                } catch (e) {
                    sidebarRoot.settingMatches = [];
                }
            }
        }
    }

    Layout.preferredWidth: 236
    Layout.minimumWidth: 220
    Layout.maximumWidth: 248
    Layout.fillHeight: true
    color: Theme.bgSecondary

    Divider {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        vertical: true
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top sub-pane title block
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeMd
            Layout.rightMargin: Constants.sizeMd
            Layout.topMargin: Constants.sizeMd + 2
            Layout.bottomMargin: Constants.sizeSm
            spacing: 2

            ThemedText {
                text: "VEYRA SETTINGS"
                customSize: Constants.sizeXs
                font.weight: Font.DemiBold
                font.letterSpacing: 0.9
                color: Theme.muted
                opacity: 0.78
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                ThemedText {
                    text: sidebarRoot.searching ? "Search" : (sidebarRoot.activeSection ? sidebarRoot.activeSection.label : "")
                    customSize: Constants.sizeLg + 1
                    font.weight: Font.Bold
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitHeight: 20
                    implicitWidth: Math.max(24, cntLbl.implicitWidth + 12)
                    radius: height / 2
                    color: Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: cntLbl
                        anchors.centerIn: parent
                        text: String(sidebarRoot.searching
                            ? (sidebarRoot.globalPageMatches.length + sidebarRoot.settingMatches.length)
                            : ((sidebarRoot.activeSection && sidebarRoot.activeSection.items) ? sidebarRoot.activeSection.items.length : 0))
                        customSize: Constants.sizeXs
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                        color: Theme.muted
                    }
                }
            }
        }

        ThemedSearchBar {
            id: searchBar

            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeSm + 2
            Layout.rightMargin: Constants.sizeSm + 2
            Layout.bottomMargin: Constants.sizeSm
            preferredHeight: 36
            backgroundColor: Theme.bgTertiary
            backgroundRadius: Chrome.radiusMd
            autoFocus: false
            customSize: Constants.sizeXs + 2
            placeholderText: "Search…  Ctrl+K"
            onSearchRequested: (value) => sidebarRoot.filterText = value
            Keys.onEscapePressed: (event) => {
                if (sidebarRoot.filterText !== "") {
                    sidebarRoot.clearSearch();
                    event.accepted = true;
                }
            }
        }

        Divider {
            Layout.leftMargin: Constants.sizeMd
            Layout.rightMargin: Constants.sizeMd
            opacity: 0.6
        }

        Flickable {
            id: navFlickable

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: navCol.implicitHeight + Constants.sizeMd

            ColumnLayout {
                id: navCol

                width: navFlickable.width
                spacing: Constants.size2Xs

                Item {
                    Layout.preferredHeight: Constants.sizeXs
                }

                // Category mode: pages in the selected category
                Repeater {
                    model: !sidebarRoot.searching && sidebarRoot.activeSection ? sidebarRoot.activeSection.items : []

                    delegate: Rectangle {
                        id: pageCard

                        required property var modelData
                        readonly property bool isActive: sidebarRoot.normalizedActiveTab === modelData.id
                        readonly property string statusText: sidebarRoot.navStatusFor(modelData.id)
                        readonly property bool isAttentionStatus: statusText === "DND"

                        Layout.fillWidth: true
                        Layout.leftMargin: Constants.sizeSm
                        Layout.rightMargin: Constants.sizeSm
                        implicitHeight: Math.max(54, cardRow.implicitHeight + 16)
                        radius: Chrome.radiusMd
                        scale: cardTap.pressed ? 0.985 : 1
                        color: isActive ? Chrome.accentTint : (cardHover.hovered ? Theme.bgTertiary : "transparent")
                        border.width: Chrome.borderWidth
                        border.color: isActive ? Chrome.accentTintStrong : (cardHover.hovered ? Chrome.borderColor : "transparent")

                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on scale { NumberAnimation { duration: Constants.animUltraFast; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: pageCard.isActive ? 22 : 0
                            radius: 2
                            color: Theme.accent
                            opacity: pageCard.isActive ? 1 : 0

                            Behavior on height { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: Constants.animFast } }
                        }

                        RowLayout {
                            id: cardRow

                            anchors.fill: parent
                            anchors.leftMargin: Constants.sizeSm + 4
                            anchors.rightMargin: Constants.sizeSm
                            anchors.topMargin: 8
                            anchors.bottomMargin: 8
                            spacing: Constants.sizeSm

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                Layout.alignment: Qt.AlignVCenter
                                radius: Chrome.radiusSm
                                color: pageCard.isActive ? Chrome.accentTintStrong : Theme.bgTertiary
                                border.width: Chrome.borderWidth
                                border.color: pageCard.isActive ? Chrome.accentTintStrong : Chrome.borderColor

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: pageCard.modelData.icon
                                    iconSize: 15
                                    flat: true
                                    iconColor: pageCard.isActive ? Theme.accent : (cardHover.hovered ? Theme.fg : Theme.muted)
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Constants.size2Xs

                                    ThemedText {
                                        text: pageCard.modelData.label
                                        customSize: Constants.sizeSm
                                        font.weight: pageCard.isActive ? Font.DemiBold : Font.Normal
                                        color: pageCard.isActive ? Theme.fg : (cardHover.hovered ? Theme.fg : Theme.muted)
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        visible: pageCard.statusText !== ""
                                        implicitHeight: 18
                                        implicitWidth: Math.max(statusLbl.implicitWidth + 10, 20)
                                        radius: height / 2
                                        color: pageCard.isAttentionStatus
                                            ? Chrome.attentionTint
                                            : (pageCard.isActive ? Chrome.accentTintStrong : Theme.bgTertiary)
                                        border.width: pageCard.isAttentionStatus ? Chrome.borderWidth : 0
                                        border.color: Chrome.attention

                                        ThemedText {
                                            id: statusLbl
                                            anchors.centerIn: parent
                                            text: pageCard.statusText
                                            customSize: Constants.sizeXs
                                            font.weight: (pageCard.isActive || pageCard.isAttentionStatus) ? Font.DemiBold : Font.Normal
                                            font.features: ({ "tnum": 1 })
                                            color: pageCard.isAttentionStatus
                                                ? Chrome.attention
                                                : (pageCard.isActive ? Theme.accent : Theme.muted)
                                        }
                                    }
                                }

                                ThemedText {
                                    visible: (pageCard.modelData.blurb || "") !== ""
                                    text: pageCard.modelData.blurb || ""
                                    customSize: Constants.sizeXs
                                    color: Theme.muted
                                    opacity: pageCard.isActive ? 0.9 : 0.78
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        HoverHandler { id: cardHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: cardTap; onTapped: sidebarRoot.tabClicked(pageCard.modelData.id) }
                    }
                }

                // Search mode: matching pages across all categories
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: sidebarRoot.searching && sidebarRoot.globalPageMatches.length > 0
                    spacing: Constants.size2Xs

                    ThemedText {
                        text: "PAGES"
                        customSize: Constants.sizeXs
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: Theme.muted
                        Layout.leftMargin: Constants.sizeMd
                        Layout.topMargin: Constants.sizeXs
                        Layout.bottomMargin: Constants.size3Xs
                    }

                    Repeater {
                        model: sidebarRoot.globalPageMatches

                        delegate: Rectangle {
                            id: matchPageCard

                            required property var modelData
                            readonly property bool isActive: sidebarRoot.normalizedActiveTab === modelData.id

                            Layout.fillWidth: true
                            Layout.leftMargin: Constants.sizeSm
                            Layout.rightMargin: Constants.sizeSm
                            implicitHeight: Math.max(50, matchRow.implicitHeight + 14)
                            radius: Chrome.radiusMd
                            scale: matchTap.pressed ? 0.985 : 1
                            color: isActive ? Chrome.accentTint : (matchHover.hovered ? Theme.bgTertiary : "transparent")
                            border.width: Chrome.borderWidth
                            border.color: isActive ? Chrome.accentTintStrong : (matchHover.hovered ? Chrome.borderColor : "transparent")

                            RowLayout {
                                id: matchRow

                                anchors.fill: parent
                                anchors.leftMargin: Constants.sizeSm + 2
                                anchors.rightMargin: Constants.sizeSm
                                anchors.topMargin: 7
                                anchors.bottomMargin: 7
                                spacing: Constants.sizeSm

                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Chrome.radiusSm
                                    color: matchPageCard.isActive ? Chrome.accentTintStrong : Theme.bgTertiary
                                    border.width: Chrome.borderWidth
                                    border.color: matchPageCard.isActive ? Chrome.accentTintStrong : Chrome.borderColor

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: matchPageCard.modelData.icon
                                        iconSize: 14
                                        flat: true
                                        iconColor: matchPageCard.isActive ? Theme.accent : (matchHover.hovered ? Theme.fg : Theme.muted)
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1

                                    ThemedText {
                                        text: matchPageCard.modelData.label
                                        customSize: Constants.sizeSm
                                        font.weight: Font.DemiBold
                                        color: matchPageCard.isActive ? Theme.fg : (matchHover.hovered ? Theme.fg : Theme.muted)
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    ThemedText {
                                        text: matchPageCard.modelData.sectionLabel
                                        customSize: Constants.sizeXs
                                        color: Theme.muted
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            HoverHandler { id: matchHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: matchTap; onTapped: sidebarRoot.tabClicked(matchPageCard.modelData.id) }
                        }
                    }
                }

                // Search mode: matching controls from search_settings.py
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: sidebarRoot.searching && sidebarRoot.settingMatches.length > 0
                    spacing: Constants.size2Xs

                    ThemedText {
                        text: "CONTROLS"
                        customSize: Constants.sizeXs
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: Theme.muted
                        Layout.leftMargin: Constants.sizeMd
                        Layout.topMargin: Constants.sizeSm
                        Layout.bottomMargin: Constants.size3Xs
                    }

                    Repeater {
                        model: sidebarRoot.settingMatches

                        delegate: Rectangle {
                            id: controlCard

                            required property var modelData

                            Layout.fillWidth: true
                            Layout.leftMargin: Constants.sizeSm
                            Layout.rightMargin: Constants.sizeSm
                            implicitHeight: Math.max(48, ctrlRow.implicitHeight + 14)
                            radius: Chrome.radiusMd
                            scale: ctrlTap.pressed ? 0.985 : 1
                            color: ctrlHover.hovered ? Theme.bgTertiary : "transparent"
                            border.width: Chrome.borderWidth
                            border.color: ctrlHover.hovered ? Chrome.borderColor : "transparent"

                            RowLayout {
                                id: ctrlRow

                                anchors.fill: parent
                                anchors.leftMargin: Constants.sizeSm + 2
                                anchors.rightMargin: Constants.sizeSm
                                anchors.topMargin: 7
                                anchors.bottomMargin: 7
                                spacing: Constants.sizeSm

                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Chrome.radiusSm
                                    color: Theme.bgTertiary
                                    border.width: Chrome.borderWidth
                                    border.color: Chrome.borderColor

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: "sliders"
                                        iconSize: 13
                                        flat: true
                                        iconColor: ctrlHover.hovered ? Theme.accent : Theme.muted
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1

                                    ThemedText {
                                        text: controlCard.modelData.label
                                        customSize: Constants.sizeSm
                                        font.weight: Font.DemiBold
                                        color: ctrlHover.hovered ? Theme.fg : Theme.muted
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    ThemedText {
                                        text: controlCard.modelData.pageTitle + (controlCard.modelData.group ? " · " + controlCard.modelData.group : "")
                                        customSize: Constants.sizeXs
                                        color: Theme.muted
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }

                            HoverHandler { id: ctrlHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                id: ctrlTap
                                onTapped: sidebarRoot.settingClicked(controlCard.modelData.page, controlCard.modelData.label, controlCard.modelData.group || "")
                            }
                        }
                    }
                }

                // Empty search state
                Rectangle {
                    visible: sidebarRoot.searching && sidebarRoot.globalPageMatches.length === 0 && sidebarRoot.settingMatches.length === 0
                    Layout.fillWidth: true
                    Layout.margins: Constants.sizeMd
                    implicitHeight: emptyCol.implicitHeight + Constants.sizeLg * 2
                    radius: Chrome.radiusMd
                    color: Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor

                    ColumnLayout {
                        id: emptyCol

                        anchors.centerIn: parent
                        width: parent.width - Constants.sizeLg * 2
                        spacing: Constants.sizeXs

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 34
                            Layout.preferredHeight: 34
                            radius: Chrome.radiusSm
                            color: Theme.bgSecondary
                            border.width: Chrome.borderWidth
                            border.color: Chrome.borderColor

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: "search"
                                iconSize: 15
                                flat: true
                                iconColor: Theme.muted
                            }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "No matching settings"
                            customSize: Constants.sizeSm
                            font.weight: Font.DemiBold
                            color: Theme.fg
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "Try another keyword"
                            customSize: Constants.sizeXs
                            color: Theme.muted
                        }
                    }
                }
            }

            ScrollBar.vertical: ScrollBar {
                parent: navFlickable
                anchors.right: navFlickable.right
                anchors.top: navFlickable.top
                anchors.bottom: navFlickable.bottom
                policy: ScrollBar.AsNeeded
                width: Constants.size2Xs
            }
        }

        // Bottom pinned theme & shortcut footer
        Rectangle {
            Layout.fillWidth: true
            Layout.margins: Constants.sizeSm
            implicitHeight: 38
            radius: Chrome.radiusMd
            color: Theme.bgTertiary
            border.width: Chrome.borderWidth
            border.color: Chrome.borderColor

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm + 2
                anchors.rightMargin: Constants.sizeSm + 2
                spacing: Constants.sizeXs

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    Layout.alignment: Qt.AlignVCenter
                    radius: 4
                    color: Theme.accent
                }

                ThemedText {
                    text: Theme.currentScheme || "Default"
                    customSize: Constants.sizeXs
                    font.weight: Font.DemiBold
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    text: "Ctrl+Tab"
                    customSize: Constants.sizeXs
                    font.features: ({ "tnum": 1 })
                    color: Theme.muted
                }
            }
        }
    }
}
