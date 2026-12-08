import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

AppSidebar {
    id: sidebarRoot

    property int activeTab: 0
    property string filterText: ""
    // Individual controls matching the query, from Scripts/settings/search_settings.py.
    property var settingMatches: []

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

    signal tabClicked(int index)
    signal settingClicked(int page, string label, string group)

    function isSectionCollapsed(sectionTitle) {
        if (sidebarRoot.filterText.trim() !== "")
            return false;
        const list = SettingsService.collapsedSettingsSections || [];
        return list.indexOf(sectionTitle) !== -1;
    }

    function toggleSection(sectionTitle) {
        let next = (SettingsService.collapsedSettingsSections || []).slice();
        const idx = next.indexOf(sectionTitle);
        if (idx !== -1)
            next.splice(idx, 1);
        else
            next.push(sectionTitle);
        SettingsService.collapsedSettingsSections = next;
    }

    function ensureActiveSectionExpanded() {
        for (let i = 0; i < sidebarRoot.sections.length; i++) {
            const sec = sidebarRoot.sections[i];
            for (let j = 0; j < sec.items.length; j++) {
                if (sec.items[j].id === sidebarRoot.activeTab) {
                    const list = SettingsService.collapsedSettingsSections || [];
                    const idx = list.indexOf(sec.title);
                    if (idx !== -1) {
                        let next = list.slice();
                        next.splice(idx, 1);
                        SettingsService.collapsedSettingsSections = next;
                    }
                    return;
                }
            }
        }
    }

    onActiveTabChanged: ensureActiveSectionExpanded()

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
        onTriggered: searchProc.running = true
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

    title: "VEYRA"
    subtitle: "SYSTEM CONFIGURATION"

    readonly property var sections: [
        { title: "PERSONALIZATION", items: [
            { id: 0, label: "Appearance", icon: "color-palette", keywords: "font typography app templates" },
            { id: 17, label: "Theme Studio", icon: "palette", keywords: "theme colors palette accent wallpaper presets preview import export" },
            { id: 8, label: "Wallpaper", icon: "picture", keywords: "background image transition shuffle" },
        ]},
        { title: "VEYRA SHELL", items: [
            { id: 1, label: "Shell", icon: "bar", keywords: "quickshell panel bar widgets island tray opacity" },
            { id: 21, label: "Desktop & Widgets", icon: "widgets", keywords: "desktop widgets clock calendar sticky notes visualizer cava waveform edit layout" }
        ]},
        { title: "CONNECTIVITY", items: [
            { id: 15, label: "Wi-Fi & Network", icon: "wifi", keywords: "wifi wireless network internet ethernet vpn saved password qr" },
            { id: 18, label: "Hotspot", icon: "network", keywords: "hotspot tethering access point share internet vpn qr devices" },
            { id: 19, label: "Bluetooth", icon: "bluetooth", keywords: "bluetooth wireless headphones audio keyboard mouse pair devices rfkill" }
        ]},
        { title: "COMPOSITOR", items: [
            { id: 2, label: "Hyprland", icon: "monitor", keywords: "window layout dwindle master gaps blur opacity shadows animations effects borders" },
            { id: 16, label: "Window Rules & Displays", icon: "monitor-cog", keywords: "window rules application class title float pin opacity blur shadow animation monitor display resolution refresh rate scale rotation profile" }
        ]},
        { title: "INPUT", items: [
            { id: 5, label: "Mouse & Touchpad", icon: "cursor", keywords: "pointer sensitivity scrolling gestures" },
            { id: 6, label: "Keyboard & Clipboard", icon: "keyboard", keywords: "layout repeat shortcuts clipboard" }
        ]},
        { title: "SYSTEM", items: [
            { id: 9, label: "Lock Screen", icon: "lock", keywords: "idle timeout lock appearance" },
            { id: 20, label: "Sound & Audio", icon: "volume", keywords: "audio sound volume speaker headphones microphone pipewire output input stream" },
            { id: 11, label: "Screen Capture", icon: "record-icon", keywords: "screenshot recording audio" },
            { id: 13, label: "Power & Battery", icon: "battery-charging", keywords: "performance profile energy" },
            { id: 14, label: "Startup Applications", icon: "rocket", keywords: "autostart login launch" }
        ]},
        { title: "APPS & SERVICES", items: [
            { id: 4, label: "Integrations & Apps", icon: "apps", keywords: "weather github music services" },
            { id: 12, label: "Default Apps", icon: "apps", keywords: "browser terminal editor file manager" },
            { id: 10, label: "Notifications", icon: "bell", keywords: "do not disturb popup history" }
        ]},
        { title: "ABOUT", items: [
            { id: 7, label: "About System", icon: "info", keywords: "hardware kernel system information" }
        ]}
    ]

    ThemedSearchBar {
        Layout.fillWidth: true
        Layout.leftMargin: Constants.sizeSm
        Layout.rightMargin: Constants.sizeSm
        Layout.bottomMargin: Constants.sizeXs
        Layout.preferredHeight: 38
        backgroundColor: Theme.bgTertiary
        backgroundRadius: Chrome.radiusMd
        autoFocus: false
        customSize: Constants.sizeXs + 2
        placeholderText: "Search settings…"
        onSearchRequested: (value) => sidebarRoot.filterText = value
    }

    Repeater {
        model: sidebarRoot.sections

        delegate: ColumnLayout {
            id: sectionRoot

            required property var modelData
            readonly property var filteredItems: {
                const query = sidebarRoot.filterText.trim().toLowerCase();
                return modelData.items.filter((entry) => {
                    const searchable = (entry.label + " " + (entry.keywords || "")).toLowerCase();
                    return query === "" || searchable.includes(query);
                });
            }
            readonly property bool expanded: !sidebarRoot.isSectionCollapsed(modelData.title)
            readonly property bool hasActiveChild: modelData.items.some((entry) => entry.id === sidebarRoot.activeTab)

            Layout.fillWidth: true
            spacing: 2
            visible: filteredItems.length > 0

            // Clickable folder header with sliding arrow
            Rectangle {
                Layout.fillWidth: true
                Layout.leftMargin: Constants.sizeSm
                Layout.rightMargin: Constants.sizeSm
                Layout.topMargin: Constants.sizeXs
                Layout.preferredHeight: 28
                radius: Chrome.radiusSm
                color: secHover.hovered ? Theme.bgTertiary : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Constants.animFast }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Constants.sizeSm
                    anchors.rightMargin: Constants.sizeSm
                    spacing: Constants.sizeXs

                    ThemedText {
                        text: sectionRoot.modelData.title
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.Bold
                        font.letterSpacing: 0.7
                        color: (!sectionRoot.expanded && sectionRoot.hasActiveChild)
                            ? Theme.accent
                            : (secHover.hovered ? Theme.fg : Theme.muted)
                        elide: Text.ElideRight
                        Layout.fillWidth: true

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }

                    Rectangle {
                        visible: !sectionRoot.expanded
                        implicitWidth: Math.max(18, cntLbl.implicitWidth + 8)
                        implicitHeight: 16
                        radius: height / 2
                        color: sectionRoot.hasActiveChild ? Chrome.accentTint : Theme.bgTertiary

                        ThemedText {
                            id: cntLbl
                            anchors.centerIn: parent
                            text: String(sectionRoot.filteredItems.length)
                            customSize: Constants.sizeXs
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: sectionRoot.hasActiveChild ? Theme.accent : Theme.muted
                        }
                    }

                    SvgIcon {
                        icon: "chevron-down"
                        iconSize: 13
                        flat: true
                        iconColor: secHover.hovered ? Theme.fg : Theme.muted
                        rotation: sectionRoot.expanded ? 0 : -90
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on rotation {
                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on iconColor {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }
                }

                HoverHandler {
                    id: secHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: sidebarRoot.toggleSection(sectionRoot.modelData.title)
                }
            }

            // Smoothly sliding folder drawer for section items
            Item {
                id: folderDrawer

                Layout.fillWidth: true
                Layout.preferredHeight: sectionRoot.expanded ? itemsCol.implicitHeight : 0
                clip: true
                opacity: sectionRoot.expanded ? 1 : 0
                visible: Layout.preferredHeight > 0.5 || sectionRoot.expanded

                Behavior on Layout.preferredHeight {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Constants.animFast
                        easing.type: Easing.OutCubic
                    }
                }

                ColumnLayout {
                    id: itemsCol
                    width: parent.width
                    spacing: Constants.size3Xs
                    y: sectionRoot.expanded ? 0 : -6

                    Behavior on y {
                        NumberAnimation {
                            duration: Constants.animNormal
                            easing.type: Easing.OutCubic
                        }
                    }

                    Repeater {
                        model: sectionRoot.filteredItems

                        delegate: Item {
                            id: navItem
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.leftMargin: Constants.sizeSm
                            Layout.rightMargin: Constants.sizeSm
                            Layout.preferredHeight: 35

                            SidebarNavRow {
                                anchors.fill: parent
                                iconName: navItem.modelData.icon
                                labelText: navItem.modelData.label
                                statusText: sidebarRoot.navStatusFor(navItem.modelData.id)
                                isActive: sidebarRoot.activeTab === navItem.modelData.id
                                onRowClicked: sidebarRoot.tabClicked(navItem.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: sidebarRoot.filterText.trim() !== "" && sidebarRoot.settingMatches.length > 0
        spacing: Constants.size3Xs

        ThemedText {
            text: "CONTROLS"
            customSize: Constants.sizeXs + 1
            font.weight: Font.Bold
            font.letterSpacing: 0.7
            color: Theme.muted
            Layout.leftMargin: Constants.sizeLg
            Layout.topMargin: Constants.sizeMd
            Layout.bottomMargin: Constants.size2Xs
        }

        Repeater {
            model: sidebarRoot.settingMatches

            delegate: Item {
                id: controlItem
                required property var modelData

                Layout.fillWidth: true
                Layout.leftMargin: Constants.sizeSm
                Layout.rightMargin: Constants.sizeSm
                Layout.preferredHeight: 38

                SidebarNavRow {
                    anchors.fill: parent
                    iconName: "sliders"
                    labelText: controlItem.modelData.pageTitle + " · " + controlItem.modelData.label
                    isActive: false
                    onRowClicked: sidebarRoot.settingClicked(controlItem.modelData.page, controlItem.modelData.label, controlItem.modelData.group || "")
                }
            }
        }
    }

    ThemedText {
        visible: sidebarRoot.filterText.trim() !== "" && sidebarRoot.settingMatches.length === 0 && sidebarRoot.sections.every((section) => !section.items.some((entry) => (entry.label + " " + (entry.keywords || "")).toLowerCase().includes(sidebarRoot.filterText.trim().toLowerCase())))
        text: "No settings found"
        customSize: Constants.sizeXs + 1
        color: Theme.muted
        Layout.leftMargin: Constants.sizeLg
        Layout.topMargin: Constants.sizeMd
    }

    Item {
        Layout.preferredHeight: Constants.sizeMd
    }
}
