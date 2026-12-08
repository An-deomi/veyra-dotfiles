import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

AppSidebar {
    id: sidebarRoot

    required property var managerRoot
    property bool modesExpanded: true
    property bool categoriesExpanded: true

    title: "PACKAGES"
    subtitle: "SOFTWARE & SYSTEM UPDATES"
    brandIcon: "packagemanager-icon"

    Rectangle {
        Layout.fillWidth: true
        Layout.leftMargin: Constants.sizeSm
        Layout.rightMargin: Constants.sizeSm
        Layout.preferredHeight: 30
        radius: Chrome.radiusSm
        color: modesHover.hovered ? Theme.bgTertiary : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Constants.sizeSm
            anchors.rightMargin: Constants.sizeSm
            spacing: Constants.sizeXs

            ThemedText {
                text: "MODES"
                customSize: Constants.sizeXs
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                color: modesHover.hovered ? Theme.fg : Theme.muted
                Layout.fillWidth: true
            }

            SvgIcon {
                icon: "chevron-down"
                iconSize: 13
                flat: true
                iconColor: modesHover.hovered ? Theme.fg : Theme.muted
                rotation: sidebarRoot.modesExpanded ? 0 : -90

                Behavior on rotation {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        HoverHandler {
            id: modesHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: sidebarRoot.modesExpanded = !sidebarRoot.modesExpanded
        }

        Behavior on color { ColorAnimation { duration: Constants.animFast } }
    }

    Item {
        Layout.fillWidth: true
        Layout.preferredHeight: sidebarRoot.modesExpanded ? modesCol.implicitHeight : 0
        clip: true
        opacity: sidebarRoot.modesExpanded ? 1 : 0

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
            id: modesCol
            width: parent.width
            spacing: 2

            // Mode 1: Discover
            Item {
                Layout.fillWidth: true
                Layout.leftMargin: Constants.sizeSm
                Layout.rightMargin: Constants.sizeSm
                Layout.preferredHeight: 38

                SidebarNavRow {
                    anchors.fill: parent
                    iconName: "rocket"
                    labelText: "Discover"
                    statusText: ""
                    isActive: managerRoot.actionMode === "install"
                    onRowClicked: managerRoot.switchMode("install")
                }

            }

            // Mode 2: Installed
            Item {
                Layout.fillWidth: true
                Layout.leftMargin: Constants.sizeSm
                Layout.rightMargin: Constants.sizeSm
                Layout.preferredHeight: 38

                SidebarNavRow {
                    anchors.fill: parent
                    iconName: "box"
                    labelText: "Installed"
                    statusText: managerRoot.actionMode === "remove" && managerRoot.resultsModel.count > 0 ? (managerRoot.resultsModel.count + "") : ""
                    isActive: managerRoot.actionMode === "remove"
                    onRowClicked: managerRoot.switchMode("remove")
                }

            }

            // Mode 3: Updates
            Item {
                Layout.fillWidth: true
                Layout.leftMargin: Constants.sizeSm
                Layout.rightMargin: Constants.sizeSm
                Layout.preferredHeight: 38

                SidebarNavRow {
                    anchors.fill: parent
                    iconName: "update"
                    labelText: "Updates"
                    statusText: {
                        if (managerRoot.actionMode === "update" && managerRoot.allResults.length > 0)
                            return managerRoot.allResults.length + "";

                        return "";
                    }
                    isActive: managerRoot.actionMode === "update"
                    onRowClicked: managerRoot.switchMode("update")
                }

            }
        }
    }

    // Categories Section (Featured for Discover Mode)
    Rectangle {
        visible: managerRoot.actionMode === "install"
        Layout.fillWidth: true
        Layout.leftMargin: Constants.sizeSm
        Layout.rightMargin: Constants.sizeSm
        Layout.topMargin: Constants.sizeSm
        Layout.preferredHeight: 30
        radius: Chrome.radiusSm
        color: catsHover.hovered ? Theme.bgTertiary : "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Constants.sizeSm
            anchors.rightMargin: Constants.sizeSm
            spacing: Constants.sizeXs

            ThemedText {
                text: "CATEGORIES"
                customSize: Constants.sizeXs
                font.weight: Font.Bold
                font.letterSpacing: 0.8
                color: catsHover.hovered ? Theme.fg : Theme.muted
                Layout.fillWidth: true
            }

            SvgIcon {
                icon: "chevron-down"
                iconSize: 13
                flat: true
                iconColor: catsHover.hovered ? Theme.fg : Theme.muted
                rotation: sidebarRoot.categoriesExpanded ? 0 : -90

                Behavior on rotation {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }

        HoverHandler {
            id: catsHover
            cursorShape: Qt.PointingHandCursor
        }

        TapHandler {
            onTapped: sidebarRoot.categoriesExpanded = !sidebarRoot.categoriesExpanded
        }

        Behavior on color { ColorAnimation { duration: Constants.animFast } }
    }

    Item {
        visible: managerRoot.actionMode === "install"
        Layout.fillWidth: true
        Layout.preferredHeight: (managerRoot.actionMode === "install" && sidebarRoot.categoriesExpanded) ? catsCol.implicitHeight : 0
        clip: true
        opacity: sidebarRoot.categoriesExpanded ? 1 : 0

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
            id: catsCol
            width: parent.width
            spacing: 2

            Repeater {
                model: managerRoot.actionMode === "install" ? [{
                    "label": "All Packages",
                    "val": "all",
                    "icon": "apps"
                }, {
                    "label": "Featured",
                    "val": "featured",
                    "icon": "sparkles"
                }, {
                    "label": "Internet",
                    "val": "internet",
                    "icon": "wifi"
                }, {
                    "label": "Development",
                    "val": "development",
                    "icon": "code"
                }, {
                    "label": "Multimedia",
                    "val": "multimedia",
                    "icon": "music"
                }, {
                    "label": "Gaming",
                    "val": "gaming",
                    "icon": "gamepad"
                }, {
                    "label": "Utilities",
                    "val": "utilities",
                    "icon": "tune"
                }, {
                    "label": "Office",
                    "val": "office",
                    "icon": "clipboard"
                }] : []

                Item {
                    Layout.fillWidth: true
                    Layout.leftMargin: Constants.sizeSm
                    Layout.rightMargin: Constants.sizeSm
                    Layout.preferredHeight: 38

                    SidebarNavRow {
                        anchors.fill: parent
                        iconName: modelData.icon
                        labelText: modelData.label
                        isActive: managerRoot.selectedCategory === modelData.val && managerRoot.searchText === ""
                        onRowClicked: managerRoot.switchCategory(modelData.val)
                    }

                }

            }
        }
    }

    Item {
        Layout.preferredHeight: Constants.sizeMd
    }

}
