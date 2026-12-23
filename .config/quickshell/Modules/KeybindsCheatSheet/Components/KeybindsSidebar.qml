import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: sidebarRoot

    required property var keybindsRoot
    readonly property alias searchField: searchField

    function categoryBlurb(sectionName) {
        if (sectionName === "All")
            return "Every configured shortcut";
        if (sectionName === "Applications")
            return "Launchers & desktop apps";
        if (sectionName === "Windows")
            return "Tiling, focus & sizing";
        if (sectionName === "Workspaces")
            return "Switching & scratchpads";
        if (sectionName === "System")
            return "Audio, power & captures";
        if (sectionName === "Quickshell")
            return "Panels, overlays & shell";
        if (sectionName === "My Shortcuts")
            return "User-created commands";
        return "Shortcut group";
    }

    Layout.preferredWidth: 248
    Layout.minimumWidth: 228
    Layout.maximumWidth: 264
    Layout.fillHeight: true
    color: Tokens.surface1

    Divider {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        vertical: true
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Top brand header
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeMd
            Layout.rightMargin: Constants.sizeMd
            Layout.topMargin: Constants.sizeMd + 2
            Layout.bottomMargin: Constants.sizeSm
            spacing: Constants.sizeSm

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                Layout.alignment: Qt.AlignVCenter
                radius: Tokens.radiusMd
                color: Tokens.surfaceAccentWarm
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "pixel-keyboard"
                    crisp: true
                    iconSize: 18
                    flat: true
                    iconColor: Tokens.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                ThemedText {
                    text: "VEYRA SHELL"
                    customSize: Constants.sizeXs
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.9
                    color: Theme.muted
                    opacity: 0.78
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    text: "Keybinds"
                    customSize: Constants.sizeLg + 1
                    font.weight: Font.Bold
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                implicitHeight: 20
                implicitWidth: Math.max(24, totalCntLbl.implicitWidth + 12)
                radius: Tokens.radiusPill
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle
                Layout.alignment: Qt.AlignVCenter

                ThemedText {
                    id: totalCntLbl
                    anchors.centerIn: parent
                    text: String(keybindsRoot.totalKeybinds)
                    customSize: Constants.sizeXs
                    font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                    color: Theme.muted
                }
            }
        }

        // Embedded search
        ThemedSearchBar {
            id: searchField

            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeSm + 2
            Layout.rightMargin: Constants.sizeSm + 2
            Layout.bottomMargin: Constants.sizeSm
            preferredHeight: 36
            searchIcon: "pixel-search"
            crispIcon: true
            backgroundColor: Tokens.surface1
            backgroundRadius: Tokens.radiusMd
            autoFocus: false
            customSize: Constants.sizeXs + 2
            placeholderText: "Search…  Ctrl+K"
            text: keybindsRoot.searchText
            onSearchRequested: (text) => {
                keybindsRoot.searchText = text;
            }
            textField.Keys.onEscapePressed: (event) => {
                if (keybindsRoot.searchText !== "") {
                    keybindsRoot.searchText = "";
                    event.accepted = true;
                }
            }
        }

        // 2x2 quick filter pills
        GridLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeSm + 2
            Layout.rightMargin: Constants.sizeSm + 2
            Layout.bottomMargin: Constants.sizeSm
            columns: 2
            columnSpacing: Constants.sizeXs
            rowSpacing: Constants.sizeXs

            Repeater {
                model: [
                    { id: "all", label: "All", count: keybindsRoot.totalKeybinds, isAtt: false },
                    { id: "custom", label: "Custom", count: keybindsRoot.customKeybinds, isAtt: false },
                    { id: "modified", label: "Modified", count: keybindsRoot.modifiedKeybinds, isAtt: false },
                    { id: "disabled", label: "Disabled", count: keybindsRoot.disabledKeybinds, isAtt: true }
                ]

                delegate: Rectangle {
                    id: filterPill

                    required property var modelData
                    readonly property bool isActive: keybindsRoot.filterMode === modelData.id
                    readonly property bool useAttention: isActive && modelData.isAtt && modelData.count > 0

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: 28
                    radius: Tokens.radiusSm
                    color: useAttention
                        ? Tokens.dangerTint
                        : (isActive ? Tokens.surfaceAccentWarm : (pillHover.hovered ? Tokens.surface1 : Tokens.surface0))
                    border.width: Tokens.outlineWidth
                    border.color: useAttention
                        ? Tokens.danger
                        : (isActive ? Tokens.outlineActive : (pillHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle))
                    scale: pillTap.pressed ? Tokens.pressScale : 1

                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on scale { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Constants.sizeXs + 2
                        anchors.rightMargin: Constants.sizeXs + 2
                        spacing: Constants.size2Xs

                        ThemedText {
                            text: filterPill.modelData.label
                            customSize: Constants.sizeXs
                            font.weight: filterPill.isActive ? Font.DemiBold : Font.Normal
                            color: filterPill.useAttention
                                ? Tokens.danger
                                : (filterPill.isActive ? Tokens.accent : (pillHover.hovered ? Tokens.textPrimary : Tokens.textMuted))
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        ThemedText {
                            text: String(filterPill.modelData.count)
                            customSize: Constants.sizeXs
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                            color: filterPill.useAttention
                                ? Tokens.danger
                                : (filterPill.isActive ? Tokens.accent : Tokens.textMuted)
                        }
                    }

                    HoverHandler { id: pillHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        id: pillTap
                        onTapped: keybindsRoot.filterMode = filterPill.modelData.id
                    }
                }
            }
        }

        Divider {
            Layout.leftMargin: Constants.sizeMd
            Layout.rightMargin: Constants.sizeMd
            opacity: 0.6
        }

        // Scrollable category nav cards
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

                Repeater {
                    model: keybindsRoot.categories

                    delegate: Rectangle {
                        id: catCard

                        required property string modelData
                        readonly property bool isActive: keybindsRoot.selectedCategory === modelData
                        readonly property int count: modelData === "All"
                            ? keybindsRoot.totalKeybinds
                            : keybindsRoot.categoryBindCount(modelData)

                        Layout.fillWidth: true
                        Layout.leftMargin: Constants.sizeSm
                        Layout.rightMargin: Constants.sizeSm
                        implicitHeight: Math.max(52, catRow.implicitHeight + 14)
                        radius: Tokens.radiusMd
                        scale: catTap.pressed ? Tokens.pressScale : 1
                        color: isActive ? Tokens.surfaceAccentWarm : (catHover.hovered ? Tokens.surface1 : "transparent")
                        border.width: (isActive || catHover.hovered) ? Tokens.outlineWidth : 0
                        border.color: isActive ? Tokens.outlineActive : (catHover.hovered ? Tokens.outlineSubtle : "transparent")

                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on scale { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.leftMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 3
                            height: catCard.isActive ? 20 : 0
                            radius: Tokens.pixelMode ? 0 : 2
                            color: Theme.accent
                            opacity: catCard.isActive ? 1 : 0

                            Behavior on height { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: Constants.animFast } }
                        }

                        RowLayout {
                            id: catRow

                            anchors.fill: parent
                            anchors.leftMargin: Constants.sizeSm + 4
                            anchors.rightMargin: Constants.sizeSm
                            anchors.topMargin: 7
                            anchors.bottomMargin: 7
                            spacing: Constants.sizeSm

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: catCard.isActive ? Tokens.accent : Tokens.surface0
                                border.width: Tokens.outlineWidth
                                border.color: catCard.isActive ? Tokens.outlineActive : Tokens.outlineSubtle

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: catCard.modelData === "All" ? "pixel-keyboard" : keybindsRoot.categoryIcon(catCard.modelData)
                                    crisp: catCard.modelData === "All"
                                    iconSize: 15
                                    flat: true
                                    iconColor: catCard.isActive ? Tokens.surface0 : (catHover.hovered ? Tokens.textPrimary : Tokens.textMuted)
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
                                        text: catCard.modelData === "All" ? "All Shortcuts" : catCard.modelData
                                        customSize: Constants.sizeSm
                                        font.weight: catCard.isActive ? Font.DemiBold : Font.Normal
                                        color: catCard.isActive ? Theme.fg : (catHover.hovered ? Theme.fg : Theme.muted)
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    Rectangle {
                                        visible: catCard.count > 0
                                        implicitHeight: 18
                                        implicitWidth: Math.max(catCntLbl.implicitWidth + 10, 20)
                                        radius: Tokens.radiusPill
                                        color: catCard.isActive ? Tokens.surfaceAccentStrong : Tokens.surface2

                                        ThemedText {
                                            id: catCntLbl
                                            anchors.centerIn: parent
                                            text: String(catCard.count)
                                            customSize: Constants.sizeXs
                                            font.weight: catCard.isActive ? Font.DemiBold : Font.Normal
                                            font.features: ({ "tnum": 1 })
                                            color: catCard.isActive ? Theme.accent : Theme.muted
                                        }
                                    }
                                }

                                ThemedText {
                                    text: sidebarRoot.categoryBlurb(catCard.modelData)
                                    customSize: Constants.sizeXs
                                    color: Theme.muted
                                    opacity: catCard.isActive ? 0.9 : 0.78
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        HoverHandler { id: catHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: catTap; onTapped: keybindsRoot.selectCategory(catCard.modelData) }
                    }
                }
            }

            ScrollBar.vertical: VeyraScrollBar {
                parent: navFlickable
                anchors.right: navFlickable.right
                anchors.top: navFlickable.top
                anchors.bottom: navFlickable.bottom
            }
        }

        // Bottom pinned footer
        Rectangle {
            Layout.fillWidth: true
            Layout.margins: Constants.sizeSm
            implicitHeight: footerBody.implicitHeight + 14
            radius: Tokens.radiusMd
            color: Tokens.surface1
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineSubtle

            Item {
                id: footerBody

                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm
                anchors.rightMargin: Constants.sizeSm
                anchors.topMargin: 7
                anchors.bottomMargin: 7
                implicitHeight: keybindsRoot.modifiedKeybinds > 0 ? 30 : 22

                VeyraButton {
                    visible: keybindsRoot.modifiedKeybinds > 0
                    anchors.fill: parent
                    implicitHeight: 30
                    text: "Reset all overrides (" + keybindsRoot.modifiedKeybinds + ")"
                    onClicked: keybindsRoot.requestResetAll()
                }

                RowLayout {
                    visible: keybindsRoot.modifiedKeybinds === 0
                    anchors.fill: parent
                    spacing: Constants.sizeXs

                    Rectangle {
                        Layout.preferredWidth: 8
                        Layout.preferredHeight: 8
                        Layout.alignment: Qt.AlignVCenter
                        radius: Tokens.pixelMode ? 0 : 4
                        color: Theme.accent
                    }

                    ThemedText {
                        text: "Auto-reloads Hyprland"
                        customSize: Constants.sizeXs
                        font.weight: Font.DemiBold
                        color: Theme.fg
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    ThemedText {
                        text: "Ctrl+N"
                        customSize: Constants.sizeXs
                        font.features: ({ "tnum": 1 })
                        color: Theme.muted
                    }
                }
            }
        }
    }
}
