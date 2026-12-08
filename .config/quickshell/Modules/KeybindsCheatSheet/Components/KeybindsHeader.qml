import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components

AppHeader {
    id: headerRoot

    required property var keybindsRoot
    readonly property alias searchField: searchField

    title: keybindsRoot.selectedCategory === "All" ? "All Shortcuts" : keybindsRoot.selectedCategory
    category: "SHORTCUT MANAGEMENT"
    icon: keybindsRoot.selectedCategory === "All" ? "keyboard" : keybindsRoot.categoryIcon(keybindsRoot.selectedCategory)
    subtitle: keybindsRoot.searchText !== "" ? (keybindsRoot.displayedBinds.length + " shortcuts found") : (keybindsRoot.selectedCategory === "All" ? (keybindsRoot.totalKeybinds + " shortcuts configured") : (keybindsRoot.categoryBindCount(keybindsRoot.selectedCategory) + " shortcuts in this category"))
    showDivider: true

    Rectangle {
        Layout.preferredHeight: 36
        Layout.preferredWidth: foldRow.implicitWidth + Constants.sizeMd * 2
        Layout.alignment: Qt.AlignVCenter
        radius: Chrome.radiusMd
        color: foldHover.hovered ? Chrome.accentTint : Theme.bgTertiary
        border.width: Chrome.borderWidth
        border.color: foldHover.hovered ? Chrome.accentTintStrong : Chrome.borderColor

        RowLayout {
            id: foldRow
            anchors.centerIn: parent
            spacing: Constants.size2Xs

            SvgIcon {
                icon: "chevron-down"
                iconSize: 14
                flat: true
                iconColor: foldHover.hovered ? Theme.accent : Theme.muted
                rotation: keybindsRoot.allCollapsed ? -90 : 0

                Behavior on rotation {
                    NumberAnimation {
                        duration: Constants.animNormal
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

        HoverHandler {
            id: foldHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: keybindsRoot.toggleAllGroups()
        }

        Behavior on color { ColorAnimation { duration: Constants.animFast } }
        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
    }

    ThemeButton {
        text: "Add Shortcut"
        primary: true
        Layout.alignment: Qt.AlignVCenter
        onClicked: keybindsRoot.openNewShortcut()
    }

    Rectangle {
        Layout.preferredWidth: 240
        Layout.preferredHeight: 36
        color: "transparent"
        Layout.alignment: Qt.AlignVCenter

        ThemedSearchBar {
            id: searchField

            anchors.fill: parent
            preferredHeight: 36
            backgroundColor: Theme.bgTertiary
            backgroundRadius: Chrome.radiusMd
            customSize: Constants.sizeSm
            placeholderText: "Search shortcuts (/)..."
            text: keybindsRoot.searchText
            onSearchRequested: (text) => {
                keybindsRoot.searchText = text;
            }
            textField.Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    if (keybindsRoot.searchText !== "") {
                        keybindsRoot.searchText = "";
                        event.accepted = true;
                    }
                }
            }
        }

    }

}
