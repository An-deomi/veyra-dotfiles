import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

ColumnLayout {
    id: headerRoot

    required property var keybindsRoot

    readonly property string filterBadgeSuffix: {
        if (keybindsRoot.filterMode === "custom")
            return " · CUSTOM";
        if (keybindsRoot.filterMode === "modified")
            return " · MODIFIED";
        if (keybindsRoot.filterMode === "disabled")
            return " · DISABLED";
        return "";
    }

    Layout.fillWidth: true
    spacing: 0

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.max(headerRow.implicitHeight + Constants.sizeMd * 2, 74)
        color: Tokens.surface1

        RowLayout {
            id: headerRow

            anchors.fill: parent
            anchors.leftMargin: Constants.sizeXl
            anchors.rightMargin: Constants.sizeXl
            anchors.topMargin: Constants.sizeSm + 2
            anchors.bottomMargin: Constants.sizeSm + 2
            spacing: Constants.sizeMd

            Rectangle {
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                radius: Tokens.radiusMd
                color: Tokens.surfaceAccentWarm
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive

                SvgIcon {
                    anchors.centerIn: parent
                    icon: keybindsRoot.selectedCategory === "All" ? "pixel-keyboard" : keybindsRoot.categoryIcon(keybindsRoot.selectedCategory)
                    crisp: keybindsRoot.selectedCategory === "All"
                    iconSize: 20
                    flat: true
                    iconColor: Tokens.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    ThemedText {
                        text: keybindsRoot.selectedCategory === "All" ? "All Shortcuts" : keybindsRoot.selectedCategory
                        customSize: Constants.sizeXl
                        font.weight: Font.Bold
                        color: Theme.fg
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        implicitHeight: 22
                        implicitWidth: catLbl.implicitWidth + Constants.sizeSm * 2
                        radius: height / 2
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineSubtle
                        Layout.alignment: Qt.AlignVCenter

                        ThemedText {
                            id: catLbl
                            anchors.centerIn: parent
                            text: "KEYBINDS" + headerRoot.filterBadgeSuffix
                            customSize: Constants.sizeXs
                            font.weight: Font.Bold
                            font.letterSpacing: 0.7
                            color: Tokens.textMuted
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                ThemedText {
                    text: {
                        if (keybindsRoot.searchText.trim() !== "")
                            return keybindsRoot.visibleBindCount + " shortcuts found";
                        if (keybindsRoot.selectedCategory === "All") {
                            return keybindsRoot.visibleBindCount + " shortcuts shown"
                                + (keybindsRoot.disabledKeybinds > 0 ? " · " + keybindsRoot.disabledKeybinds + " disabled" : "");
                        }
                        return keybindsRoot.visibleBindCount + " shortcuts in " + keybindsRoot.selectedCategory;
                    }
                    customSize: Constants.sizeXs + 1
                    color: Theme.muted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Manual Hyprland reload pill button
            Item {
                implicitWidth: reloadRow.implicitWidth + Constants.sizeMd * 2 + 2
                implicitHeight: 34
                Layout.alignment: Qt.AlignVCenter
                scale: reloadTap.pressed ? Tokens.pressScale : 1.0

                Behavior on scale { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                Rectangle {
                    x: 2
                    y: 2
                    width: Math.max(0, parent.width - 2)
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: Tokens.cardShadowColor
                }

                Rectangle {
                    x: reloadTap.pressed ? 2 : 0
                    y: reloadTap.pressed ? 2 : 0
                    width: Math.max(0, parent.width - 2)
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: reloadHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: reloadHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                    RowLayout {
                        id: reloadRow

                        anchors.centerIn: parent
                        spacing: 6

                        SvgIcon {
                            icon: "pixel-reboot"
                            crisp: true
                            iconSize: 13
                            flat: true
                            iconColor: reloadHover.hovered ? Tokens.accent : Tokens.textMuted
                        }

                        ThemedText {
                            text: "Reload"
                            customSize: Constants.sizeXs + 1
                            font.weight: Font.Bold
                            color: reloadHover.hovered ? Tokens.accent : Tokens.textPrimary
                        }
                    }
                }

                ThemedTooltip {
                    visible: reloadHover.hovered
                    text: "Reload Hyprland config"
                }

                HoverHandler { id: reloadHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: reloadTap; onTapped: keybindsRoot.reloadHyprland() }
            }

            // Fold / unfold all groups pill
            Item {
                implicitWidth: foldRow.implicitWidth + Constants.sizeMd * 2 + 2
                implicitHeight: 34
                Layout.alignment: Qt.AlignVCenter
                scale: foldTap.pressed ? Tokens.pressScale : 1.0

                Behavior on scale { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                Rectangle {
                    x: 2
                    y: 2
                    width: Math.max(0, parent.width - 2)
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: Tokens.cardShadowColor
                }

                Rectangle {
                    x: foldTap.pressed ? 2 : 0
                    y: foldTap.pressed ? 2 : 0
                    width: Math.max(0, parent.width - 2)
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: foldHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: foldHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                    RowLayout {
                        id: foldRow

                        anchors.centerIn: parent
                        spacing: 6

                        SvgIcon {
                            icon: "pixel-chevron-down"
                            crisp: true
                            iconSize: 13
                            flat: true
                            iconColor: foldHover.hovered ? Tokens.accent : Tokens.textMuted
                            rotation: keybindsRoot.allCollapsed ? 0 : 180

                            Behavior on rotation {
                                NumberAnimation {
                                    duration: Constants.animFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        ThemedText {
                            text: keybindsRoot.allCollapsed ? "Expand all" : "Collapse all"
                            customSize: Constants.sizeXs + 1
                            font.weight: Font.Bold
                            color: foldHover.hovered ? Tokens.accent : Tokens.textPrimary
                        }
                    }
                }

                HoverHandler { id: foldHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: foldTap; onTapped: keybindsRoot.toggleAllGroups() }
            }

            VeyraButton {
                text: "+ Add Shortcut"
                variant: "primary"
                implicitHeight: 32
                Layout.alignment: Qt.AlignVCenter
                onClicked: keybindsRoot.openNewShortcut()
            }
        }
    }

    Divider {}
}
