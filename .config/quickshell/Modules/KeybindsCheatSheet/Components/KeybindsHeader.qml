import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components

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
        color: Theme.bgTertiary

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
                radius: Chrome.radiusMd
                color: Chrome.accentTint
                border.width: Chrome.borderWidth
                border.color: Chrome.accentTintStrong

                SvgIcon {
                    anchors.centerIn: parent
                    icon: keybindsRoot.selectedCategory === "All" ? "keyboard" : keybindsRoot.categoryIcon(keybindsRoot.selectedCategory)
                    iconSize: 18
                    flat: true
                    iconColor: Theme.accent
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
                        color: Theme.bgSecondary
                        border.width: Chrome.borderWidth
                        border.color: Chrome.borderColor
                        Layout.alignment: Qt.AlignVCenter

                        ThemedText {
                            id: catLbl
                            anchors.centerIn: parent
                            text: "KEYBINDS" + headerRoot.filterBadgeSuffix
                            customSize: Constants.sizeXs
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.7
                            color: Theme.muted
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
            Rectangle {
                implicitWidth: reloadRow.implicitWidth + Constants.sizeMd * 2
                implicitHeight: 32
                radius: height / 2
                color: reloadHover.hovered ? Chrome.accentTint : Theme.bgSecondary
                border.width: Chrome.borderWidth
                border.color: reloadHover.hovered ? Chrome.accentTintStrong : Chrome.borderColor
                Layout.alignment: Qt.AlignVCenter

                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                RowLayout {
                    id: reloadRow

                    anchors.centerIn: parent
                    spacing: 6

                    SvgIcon {
                        icon: "refresh-cw"
                        iconSize: 13
                        flat: true
                        iconColor: reloadHover.hovered ? Theme.accent : Theme.muted
                    }

                    ThemedText {
                        text: "Reload"
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.DemiBold
                        color: reloadHover.hovered ? Theme.accent : Theme.fg
                    }
                }

                ThemedTooltip {
                    visible: reloadHover.hovered
                    text: "Reload Hyprland config"
                }

                HoverHandler { id: reloadHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: keybindsRoot.reloadHyprland() }
            }

            // Fold / unfold all groups pill
            Rectangle {
                implicitWidth: foldRow.implicitWidth + Constants.sizeMd * 2
                implicitHeight: 32
                radius: height / 2
                color: foldHover.hovered ? Chrome.accentTint : Theme.bgSecondary
                border.width: Chrome.borderWidth
                border.color: foldHover.hovered ? Chrome.accentTintStrong : Chrome.borderColor
                Layout.alignment: Qt.AlignVCenter

                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                RowLayout {
                    id: foldRow

                    anchors.centerIn: parent
                    spacing: 6

                    SvgIcon {
                        icon: "chevron-down"
                        iconSize: 13
                        flat: true
                        iconColor: foldHover.hovered ? Theme.accent : Theme.muted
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
                        font.weight: Font.DemiBold
                        color: foldHover.hovered ? Theme.accent : Theme.fg
                    }
                }

                HoverHandler { id: foldHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: keybindsRoot.toggleAllGroups() }
            }

            ThemeButton {
                text: "+ Add Shortcut"
                primary: true
                implicitHeight: 32
                Layout.alignment: Qt.AlignVCenter
                onClicked: keybindsRoot.openNewShortcut()
            }
        }
    }

    Divider {}
}
