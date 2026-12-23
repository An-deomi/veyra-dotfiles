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
    signal settingClicked(int page, string label, string group, string subTab)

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
    color: Tokens.surface0

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Tokens.outlineWidth
        color: Tokens.outlineSubtle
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
                font.weight: Font.Bold
                font.letterSpacing: 0.9
                color: Tokens.textMuted
                opacity: 0.85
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
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitHeight: 20
                    implicitWidth: Math.max(24, cntLbl.implicitWidth + 12)
                    radius: Tokens.radiusSm
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: cntLbl

                        anchors.centerIn: parent
                        text: String(sidebarRoot.searching
                            ? (sidebarRoot.globalPageMatches.length + sidebarRoot.settingMatches.length)
                            : ((sidebarRoot.activeSection && sidebarRoot.activeSection.items) ? sidebarRoot.activeSection.items.length : 0))
                        customSize: Constants.sizeXs
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: Tokens.textMuted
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
            backgroundRadius: Tokens.radiusMd
            searchIcon: "pixel-search"
            crispIcon: true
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

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Tokens.outlineWidth
            Layout.leftMargin: Constants.sizeMd
            Layout.rightMargin: Constants.sizeMd
            color: Tokens.outlineSubtle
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
                spacing: Constants.sizeXs

                Item {
                    Layout.preferredHeight: Constants.sizeXs
                }

                // Category mode: pages in the selected category
                Repeater {
                    model: !sidebarRoot.searching && sidebarRoot.activeSection ? sidebarRoot.activeSection.items : []

                    delegate: Item {
                        id: pageCard

                        required property var modelData
                        readonly property bool isActive: sidebarRoot.normalizedActiveTab === modelData.id
                        readonly property string statusText: sidebarRoot.navStatusFor(modelData.id)
                        readonly property bool isAttentionStatus: statusText === "DND"

                        Layout.fillWidth: true
                        Layout.leftMargin: Constants.sizeSm
                        Layout.rightMargin: Constants.sizeSm
                        implicitHeight: Math.max(54, cardRow.implicitHeight + 16) + Tokens.buttonShadowOffset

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
                            y: cardMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: pageCard.isActive
                                ? Tokens.surfaceAccentWarm
                                : (cardMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: pageCard.isActive
                                ? Tokens.outlineActive
                                : (cardMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle)

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                width: 4
                                height: pageCard.isActive ? 22 : 0
                                radius: 2
                                color: Tokens.accent
                                opacity: pageCard.isActive ? 1 : 0

                                Behavior on height { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: Constants.animFast } }
                            }

                            RowLayout {
                                id: cardRow

                                anchors.fill: parent
                                anchors.leftMargin: Constants.sizeSm + 5
                                anchors.rightMargin: Constants.sizeSm
                                anchors.topMargin: 8
                                anchors.bottomMargin: 8
                                spacing: Constants.sizeSm

                                Rectangle {
                                    Layout.preferredWidth: 30
                                    Layout.preferredHeight: 30
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Tokens.radiusSm
                                    color: pageCard.isActive ? Tokens.accent : Tokens.surface2
                                    border.width: Tokens.outlineWidth
                                    border.color: pageCard.isActive ? Tokens.outlineContrast : Tokens.outlineSubtle

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: pageCard.modelData.icon
                                        crisp: icon.startsWith("pixel-")
                                        iconSize: 15
                                        flat: true
                                        iconColor: pageCard.isActive
                                            ? Tokens.surface0
                                            : (cardMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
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
                                            font.weight: pageCard.isActive ? Font.Bold : Font.DemiBold
                                            color: pageCard.isActive
                                                ? Tokens.textPrimary
                                                : (cardMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Rectangle {
                                            visible: pageCard.statusText !== ""
                                            implicitHeight: 18
                                            implicitWidth: Math.max(statusLbl.implicitWidth + 10, 20)
                                            radius: Tokens.radiusSm
                                            color: pageCard.isAttentionStatus
                                                ? Tokens.dangerTint
                                                : (pageCard.isActive ? Tokens.surfaceAccentStrong : Tokens.surface2)
                                            border.width: 1
                                            border.color: pageCard.isAttentionStatus
                                                ? Tokens.danger
                                                : (pageCard.isActive ? Tokens.outlineActive : Tokens.outlineSubtle)

                                            ThemedText {
                                                id: statusLbl

                                                anchors.centerIn: parent
                                                text: pageCard.statusText
                                                customSize: Constants.sizeXs
                                                font.weight: (pageCard.isActive || pageCard.isAttentionStatus) ? Font.Bold : Font.DemiBold
                                                font.features: ({ "tnum": 1 })
                                                color: pageCard.isAttentionStatus
                                                    ? Tokens.danger
                                                    : (pageCard.isActive ? Tokens.accent : Tokens.textMuted)
                                            }
                                        }
                                    }

                                    ThemedText {
                                        visible: (pageCard.modelData.blurb || "") !== ""
                                        text: pageCard.modelData.blurb || ""
                                        customSize: Constants.sizeXs
                                        color: Tokens.textMuted
                                        opacity: pageCard.isActive ? 0.92 : 0.8
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: cardMouse

                            z: 2
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sidebarRoot.tabClicked(pageCard.modelData.id)
                        }
                    }
                }

                // Search mode: matching pages across all categories
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: sidebarRoot.searching && sidebarRoot.globalPageMatches.length > 0
                    spacing: Constants.sizeXs

                    ThemedText {
                        text: "PAGES"
                        customSize: Constants.sizeXs
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: Tokens.textMuted
                        Layout.leftMargin: Constants.sizeMd
                        Layout.topMargin: Constants.sizeXs
                        Layout.bottomMargin: Constants.size3Xs
                    }

                    Repeater {
                        model: sidebarRoot.globalPageMatches

                        delegate: Item {
                            id: matchPageCard

                            required property var modelData
                            readonly property bool isActive: sidebarRoot.normalizedActiveTab === modelData.id

                            Layout.fillWidth: true
                            Layout.leftMargin: Constants.sizeSm
                            Layout.rightMargin: Constants.sizeSm
                            implicitHeight: Math.max(50, matchRow.implicitHeight + 14) + Tokens.buttonShadowOffset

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
                                y: matchMouse.pressed ? Tokens.pressShiftY : 0
                                width: parent.width
                                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                radius: Tokens.radiusMd
                                color: matchPageCard.isActive
                                    ? Tokens.surfaceAccentWarm
                                    : (matchMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                                border.width: Tokens.outlineWidth
                                border.color: matchPageCard.isActive
                                    ? Tokens.outlineActive
                                    : (matchMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle)

                                Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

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
                                        radius: Tokens.radiusSm
                                        color: matchPageCard.isActive ? Tokens.accent : Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: matchPageCard.isActive ? Tokens.outlineContrast : Tokens.outlineSubtle

                                        SvgIcon {
                                            anchors.centerIn: parent
                                            icon: matchPageCard.modelData.icon
                                            crisp: icon.startsWith("pixel-")
                                            iconSize: 14
                                            flat: true
                                            iconColor: matchPageCard.isActive
                                                ? Tokens.surface0
                                                : (matchMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 1

                                        ThemedText {
                                            text: matchPageCard.modelData.label
                                            customSize: Constants.sizeSm
                                            font.weight: Font.Bold
                                            color: matchPageCard.isActive || matchMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        ThemedText {
                                            text: matchPageCard.modelData.sectionLabel
                                            customSize: Constants.sizeXs
                                            color: Tokens.textMuted
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: matchMouse

                                z: 2
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sidebarRoot.tabClicked(matchPageCard.modelData.id)
                            }
                        }
                    }
                }

                // Search mode: matching controls from search_settings.py
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: sidebarRoot.searching && sidebarRoot.settingMatches.length > 0
                    spacing: Constants.sizeXs

                    ThemedText {
                        text: "CONTROLS"
                        customSize: Constants.sizeXs
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: Tokens.textMuted
                        Layout.leftMargin: Constants.sizeMd
                        Layout.topMargin: Constants.sizeSm
                        Layout.bottomMargin: Constants.size3Xs
                    }

                    Repeater {
                        model: sidebarRoot.settingMatches

                        delegate: Item {
                            id: controlCard

                            required property var modelData

                            Layout.fillWidth: true
                            Layout.leftMargin: Constants.sizeSm
                            Layout.rightMargin: Constants.sizeSm
                            implicitHeight: Math.max(48, ctrlRow.implicitHeight + 14) + Tokens.buttonShadowOffset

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
                                y: ctrlMouse.pressed ? Tokens.pressShiftY : 0
                                width: parent.width
                                height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                                radius: Tokens.radiusMd
                                color: ctrlMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: ctrlMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                                Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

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
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface2
                                        border.width: Tokens.outlineWidth
                                        border.color: ctrlMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                                        SvgIcon {
                                            anchors.centerIn: parent
                                            icon: "pixel-sliders"
                                            crisp: true
                                            iconSize: 13
                                            flat: true
                                            iconColor: ctrlMouse.containsMouse ? Tokens.accent : Tokens.textMuted
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Layout.minimumWidth: 0
                                        spacing: 1

                                        ThemedText {
                                            text: controlCard.modelData.label
                                            customSize: Constants.sizeSm
                                            font.weight: Font.Bold
                                            color: ctrlMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        ThemedText {
                                            text: controlCard.modelData.pageTitle + (controlCard.modelData.group ? " · " + controlCard.modelData.group : "")
                                            customSize: Constants.sizeXs
                                            color: Tokens.textMuted
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: ctrlMouse

                                z: 2
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sidebarRoot.settingClicked(
                                    controlCard.modelData.page,
                                    controlCard.modelData.label,
                                    controlCard.modelData.group || "",
                                    controlCard.modelData.subTab || ""
                                )
                            }
                        }
                    }
                }

                // Empty search state
                Item {
                    visible: sidebarRoot.searching && sidebarRoot.globalPageMatches.length === 0 && sidebarRoot.settingMatches.length === 0
                    Layout.fillWidth: true
                    Layout.margins: Constants.sizeMd
                    implicitHeight: emptyCol.implicitHeight + Constants.sizeLg * 2 + Tokens.buttonShadowOffset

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
                        y: 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineSubtle

                        ColumnLayout {
                            id: emptyCol

                            anchors.centerIn: parent
                            width: parent.width - Constants.sizeLg * 2
                            spacing: Constants.sizeXs

                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: Tokens.radiusSm
                                color: Tokens.surface2
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineSubtle

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: "pixel-search"
                                    crisp: true
                                    iconSize: 15
                                    flat: true
                                    iconColor: Tokens.accent
                                }
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: "No matching settings"
                                customSize: Constants.sizeSm
                                font.weight: Font.Bold
                                color: Tokens.textPrimary
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: "Try another keyword"
                                customSize: Constants.sizeXs
                                color: Tokens.textMuted
                            }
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

        // Simple | Advanced mode toggle
        Item {
            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeSm
            Layout.rightMargin: Constants.sizeSm
            Layout.bottomMargin: Constants.size2Xs
            implicitHeight: 34 + Tokens.buttonShadowOffset

            Rectangle {
                z: 0
                x: 0
                y: Tokens.buttonShadowOffset
                width: parent.width
                height: 34
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                z: 1
                x: 0
                y: 0
                width: parent.width
                height: 34
                radius: Tokens.radiusMd
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 3
                    spacing: 3

                    Rectangle {
                        id: simpleModeBtn

                        readonly property bool active: !SettingsService.settingsAdvancedMode

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: Tokens.radiusSm
                        color: active ? Tokens.accent : (simpleModeMouse.containsMouse ? Tokens.surface2 : "transparent")
                        border.width: activeFocus ? Tokens.outlineWidth : (active ? 1 : 0)
                        border.color: activeFocus ? Tokens.focusRing : (active ? Tokens.outlineContrast : "transparent")
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: "Simple settings mode"
                        Accessible.checked: active

                        Keys.onSpacePressed: (event) => {
                            if (SettingsService.settingsAdvancedMode) {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.settingsAdvancedMode = false;
                            }
                            event.accepted = true;
                        }
                        Keys.onReturnPressed: (event) => {
                            if (SettingsService.settingsAdvancedMode) {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.settingsAdvancedMode = false;
                            }
                            event.accepted = true;
                        }
                        Keys.onEnterPressed: (event) => {
                            if (SettingsService.settingsAdvancedMode) {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.settingsAdvancedMode = false;
                            }
                            event.accepted = true;
                        }

                        ThemedText {
                            anchors.centerIn: parent
                            text: "Simple"
                            customSize: Constants.sizeXs
                            font.weight: simpleModeBtn.active ? Font.Bold : Font.DemiBold
                            color: simpleModeBtn.active ? Tokens.surface0 : (simpleModeMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                        }

                        MouseArea {
                            id: simpleModeMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (SettingsService.settingsAdvancedMode) {
                                    SettingsService.playUiSound("ui-tick");
                                    SettingsService.settingsAdvancedMode = false;
                                }
                            }
                        }

                        Behavior on color { ColorAnimation { duration: Tokens.animFast } }
                    }

                    Rectangle {
                        id: advancedModeBtn

                        readonly property bool active: SettingsService.settingsAdvancedMode

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        Layout.fillHeight: true
                        radius: Tokens.radiusSm
                        color: active ? Tokens.accent : (advancedModeMouse.containsMouse ? Tokens.surface2 : "transparent")
                        border.width: activeFocus ? Tokens.outlineWidth : (active ? 1 : 0)
                        border.color: activeFocus ? Tokens.focusRing : (active ? Tokens.outlineContrast : "transparent")
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: "Advanced settings mode"
                        Accessible.checked: active

                        Keys.onSpacePressed: (event) => {
                            if (!SettingsService.settingsAdvancedMode) {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.settingsAdvancedMode = true;
                            }
                            event.accepted = true;
                        }
                        Keys.onReturnPressed: (event) => {
                            if (!SettingsService.settingsAdvancedMode) {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.settingsAdvancedMode = true;
                            }
                            event.accepted = true;
                        }
                        Keys.onEnterPressed: (event) => {
                            if (!SettingsService.settingsAdvancedMode) {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.settingsAdvancedMode = true;
                            }
                            event.accepted = true;
                        }

                        ThemedText {
                            anchors.centerIn: parent
                            text: "Advanced"
                            customSize: Constants.sizeXs
                            font.weight: advancedModeBtn.active ? Font.Bold : Font.DemiBold
                            color: advancedModeBtn.active ? Tokens.surface0 : (advancedModeMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                        }

                        MouseArea {
                            id: advancedModeMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!SettingsService.settingsAdvancedMode) {
                                    SettingsService.playUiSound("ui-tick");
                                    SettingsService.settingsAdvancedMode = true;
                                }
                            }
                        }

                        Behavior on color { ColorAnimation { duration: Tokens.animFast } }
                    }
                }
            }
        }

        // Bottom pinned theme & shortcut footer
        Item {
            Layout.fillWidth: true
            Layout.margins: Constants.sizeSm
            implicitHeight: 38 + Tokens.buttonShadowOffset

            Rectangle {
                z: 0
                x: 0
                y: Tokens.buttonShadowOffset
                width: parent.width
                height: 38
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                z: 1
                x: 0
                y: 0
                width: parent.width
                height: 38
                radius: Tokens.radiusMd
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Constants.sizeSm + 2
                    anchors.rightMargin: Constants.sizeSm + 2
                    spacing: Constants.sizeXs

                    Rectangle {
                        Layout.preferredWidth: 10
                        Layout.preferredHeight: 10
                        Layout.alignment: Qt.AlignVCenter
                        radius: 5
                        color: Theme.accent
                        border.width: 1
                        border.color: Tokens.outlineContrast
                    }

                    ThemedText {
                        text: Theme.currentScheme || "Default"
                        customSize: Constants.sizeXs
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    ThemedText {
                        text: "Ctrl+Tab"
                        customSize: Constants.sizeXs
                        font.features: ({ "tnum": 1 })
                        color: Tokens.textMuted
                    }
                }
            }
        }
    }
}
