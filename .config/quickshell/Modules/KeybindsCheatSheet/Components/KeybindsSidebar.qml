import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

AppSidebar {
    id: sidebarRoot

    required property var keybindsRoot
    property bool groupsExpanded: true

    title: "KEYBINDS MANAGER"
    subtitle: "MANAGE YOUR SHORTCUTS"
    brandIcon: "keybinds-icon"

    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: Constants.sizeSm
        Layout.rightMargin: Constants.sizeSm
        Layout.preferredHeight: 30
        radius: Chrome.radiusSm
        color: secHover.hovered ? Theme.bgTertiary : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Constants.sizeSm
            anchors.rightMargin: Constants.sizeSm
            spacing: Constants.sizeXs

            ThemedText {
                text: "SHORTCUT GROUPS"
                customSize: Constants.sizeXs
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                color: secHover.hovered ? Theme.fg : Theme.muted
                Layout.fillWidth: true
            }

            SvgIcon {
                icon: "chevron-down"
                iconSize: 13
                flat: true
                iconColor: secHover.hovered ? Theme.fg : Theme.muted
                rotation: sidebarRoot.groupsExpanded ? 0 : -90

                Behavior on rotation {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        HoverHandler {
            id: secHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: sidebarRoot.groupsExpanded = !sidebarRoot.groupsExpanded
        }

        Behavior on color { ColorAnimation { duration: Constants.animFast } }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: sidebarRoot.groupsExpanded ? groupsCol.implicitHeight : 0
        clip: true
        opacity: sidebarRoot.groupsExpanded ? 1 : 0

        Behavior on Layout.preferredHeight {
            NumberAnimation {
                duration: Constants.animNormal
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation { duration: Constants.animFast }
        }

        ColumnLayout {
            id: groupsCol
            width: parent.width
            spacing: 2

            // All Keybinds (Tab)
            Item {
                Layout.fillWidth: true
                Layout.leftMargin: Constants.sizeSm
                Layout.rightMargin: Constants.sizeSm
                Layout.preferredHeight: 38

                SidebarNavRow {
                    anchors.fill: parent
                    iconName: "keyboard"
                    labelText: "All Shortcuts"
                    statusText: keybindsRoot.totalKeybinds > 0 ? (keybindsRoot.totalKeybinds + "") : ""
                    isActive: keybindsRoot.selectedCategory === "All"
                    onRowClicked: keybindsRoot.selectCategory("All")
                }

            }

            Repeater {
                model: keybindsRoot.hyprlandData

                Item {
                    Layout.fillWidth: true
                    Layout.leftMargin: Constants.sizeSm
                    Layout.rightMargin: Constants.sizeSm
                    Layout.preferredHeight: 38

                    SidebarNavRow {
                        anchors.fill: parent
                        iconName: keybindsRoot.categoryIcon(modelData.section)
                        labelText: modelData.section
                        statusText: modelData.bindCount > 0 ? (modelData.bindCount + "") : ""
                        isActive: keybindsRoot.selectedCategory === modelData.section
                        onRowClicked: keybindsRoot.selectCategory(modelData.section)
                    }

                }

            }
        }
    }

    Item {
        Layout.preferredHeight: Constants.sizeMd
    }

}
