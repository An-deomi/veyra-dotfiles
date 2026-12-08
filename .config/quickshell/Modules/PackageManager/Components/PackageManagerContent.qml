import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Utils

ColumnLayout {
    id: contentRoot

    property var managerRoot

    function setSearchText(text) {
    }

    function focusSearchField() {
    }

    function focusListView() {
        if (pkgView.visible)
            pkgView.forceActiveFocus();

    }

    function getListView() {
        return pkgView;
    }

    spacing: 0

    Item {
        Layout.margins: 0
        Layout.fillWidth: true
        Layout.fillHeight: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            Card {
                visible: managerRoot.actionMode === "update" && managerRoot.resultsModel.count > 0 && !managerRoot.isSearching
                Layout.fillWidth: true
                Layout.bottomMargin: Constants.sizeMd
                cardRadius: Chrome.radiusLg
                useBorder: true
                backgroundColor: Theme.bgAccent
                borderColor: Chrome.accentTintStrong
                contentPadding: Constants.sizeLg

                RowLayout {
                    anchors.fill: parent
                    spacing: Constants.sizeMd

                    Rectangle {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 42
                        radius: Chrome.radiusMd
                        color: Chrome.accentTint
                        border.width: Chrome.borderWidth
                        border.color: Chrome.accentTintStrong

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "update"
                            iconSize: 20
                            flat: true
                            iconColor: Theme.accent
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        ThemedText {
                            text: managerRoot.resultsModel.count + (managerRoot.resultsModel.count === 1 ? " package update ready" : " package updates ready")
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            customSize: Constants.sizeMd
                            color: Theme.fg
                        }

                        ThemedText {
                            text: managerRoot.selectedPackages.length + " selected for batch upgrade"
                            font.features: ({ "tnum": 1 })
                            customSize: Constants.sizeXs + 1
                            color: Theme.muted
                        }
                    }

                    Rectangle {
                        Layout.preferredHeight: 34
                        Layout.preferredWidth: selToggleText.implicitWidth + Constants.sizeMd * 2
                        radius: Chrome.radiusMd
                        color: selToggleHover.hovered ? Chrome.accentTintStrong : Theme.bgTertiary
                        border.width: Chrome.borderWidth
                        border.color: Chrome.accentTintStrong

                        ThemedText {
                            id: selToggleText
                            anchors.centerIn: parent
                            text: managerRoot.selectedPackages.length === managerRoot.resultsModel.count ? "Clear selection" : "Select all"
                            customSize: Constants.sizeXs + 1
                            font.weight: Font.DemiBold
                            color: Theme.accent
                        }

                        HoverHandler {
                            id: selToggleHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            onTapped: {
                                if (managerRoot.selectedPackages.length === managerRoot.resultsModel.count)
                                    managerRoot.clearSelection();
                                else
                                    managerRoot.selectAllVisible();
                            }
                        }

                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    }
                }
            }

            RowLayout {
                visible: managerRoot.actionMode === "install"
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                Layout.leftMargin: Constants.sizeSm
                Layout.rightMargin: Constants.sizeSm
                spacing: Constants.sizeSm

                ThemedText {
                    text: "BROWSE"
                    color: Theme.muted
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.8
                }

                Item { Layout.fillWidth: true }

                ThemedText {
                    text: "Installed only"
                    color: managerRoot.installedOnly ? Theme.fg : Theme.muted
                    customSize: Constants.sizeXs + 1
                }

                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 24
                    radius: 12
                    color: managerRoot.installedOnly ? Theme.accent : Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: managerRoot.installedOnly ? Theme.accent : Chrome.borderColor

                    Rectangle {
                        width: 18
                        height: 18
                        radius: 9
                        y: 3
                        x: managerRoot.installedOnly ? parent.width - width - 3 : 3
                        color: managerRoot.installedOnly ? Theme.bg : Theme.muted
                        Behavior on x { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            managerRoot.selectedPackages = [];
                            managerRoot.selectedPackageObjects = ({ });
                            managerRoot.installedOnly = !managerRoot.installedOnly;
                        }
                    }

                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                }

                ThemedSelect {
                    Layout.preferredWidth: 210
                    label: "Sort by"
                    model: ["Curated", "Name A-Z", "Name Z-A", "Installed first"]
                    currentIndex: ["curated", "name-asc", "name-desc", "installed-first"].indexOf(managerRoot.sortMode)
                    comboWidth: 132
                    onActivated: (index) => {
                        const modes = ["curated", "name-asc", "name-desc", "installed-first"];
                        managerRoot.sortMode = modes[index] || "curated";
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                GhostEmptyState {
                    anchors.centerIn: parent
                    visible: managerRoot.resultsModel.count === 0 && !managerRoot.isSearching && !managerRoot.isDebounceTimerRunning() && !(managerRoot.actionMode === "install" && managerRoot.searchText.length < 2)
                    icon: managerRoot.actionMode === "update" ? "check" : "ghost"
                    iconColor: managerRoot.actionMode === "update" ? Theme.accent : Theme.muted
                    text: managerRoot.actionMode === "update" ? "System is up to date" : "No packages found"
                    isAnimating: visible && managerRoot.actionMode !== "update"
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: managerRoot.isSearching

                    SvgIcon {
                        icon: "reload"
                        iconColor: Theme.accent
                        iconSize: 36
                        flat: true
                        Layout.alignment: Qt.AlignHCenter

                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: Constants.animExpressive * 2
                            loops: Animation.Infinite
                            running: managerRoot.isSearching
                        }

                    }

                    ThemedText {
                        text: "Searching"
                        color: Theme.fg
                        font.bold: true
                        customSize: Constants.sizeMd
                        Layout.alignment: Qt.AlignHCenter
                    }

                    TypewriterText {
                        text: "for packages..."
                        color: Theme.muted
                        customSize: Constants.sizeSm
                        Layout.alignment: Qt.AlignHCenter
                        typeInterval: 50
                    }

                }

                GridView {
                    id: pkgView

                    readonly property int cols: width >= 900 ? 3 : (width >= 560 ? 2 : 1)

                    anchors.fill: parent
                    anchors.leftMargin: 0
                    anchors.rightMargin: -Constants.sizeSm
                    anchors.bottomMargin: Constants.sizeLg
                    clip: true
                    model: managerRoot.resultsModel
                    cellWidth: width / cols
                    cellHeight: 168
                    currentIndex: -1
                    visible: managerRoot.resultsModel.count > 0 && !managerRoot.isSearching
                    Keys.onPressed: function(event) {
                        managerRoot.handleKeyPress(event, false);
                    }

                    add: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Constants.animNormal
                            easing.type: Easing.OutQuint
                        }

                    }

                    remove: Transition {
                        NumberAnimation {
                            property: "opacity"
                            to: 0
                            duration: Constants.animFast
                        }

                    }

                    removeDisplaced: Transition {
                        NumberAnimation {
                            properties: "y"
                            duration: Constants.animFast
                            easing.type: Easing.OutExpo
                        }

                    }

                    addDisplaced: Transition {
                        NumberAnimation {
                            properties: "y"
                            duration: Constants.animNormal
                            easing.type: Easing.OutExpo
                        }

                    }

                    displaced: Transition {
                        NumberAnimation {
                            properties: "y"
                            duration: Constants.animNormal
                            easing.type: Easing.OutExpo
                        }

                    }

                    populate: Transition {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: Constants.animNormal
                            easing.type: Easing.OutQuint
                        }

                    }

                    delegate: PackageDelegate {
                        rootRef: managerRoot
                        listViewRef: pkgView
                    }

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AlwaysOff
                        active: true
                    }

                }

                // Floating Action Button
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.right: parent.right
                    anchors.margins: Constants.sizeLg
                    width: actionLayout.implicitWidth + Constants.size3Xl
                    height: Constants.size5Xl
                    radius: height / 2
                    color: Theme.accent
                    visible: managerRoot.selectedPackages.length > 0
                    opacity: visible ? 1 : 0
                    scale: execTap.pressed ? 0.95 : (visible ? 1 : 0.8)
                    z: 10

                    RowLayout {
                        id: actionLayout

                        anchors.centerIn: parent
                        spacing: Constants.sizeSm

                        ThemedText {
                            text: managerRoot.selectedPackages.length + " selected"
                            font.bold: true
                            color: Theme.bg
                            customSize: Constants.sizeSm
                        }

                        Rectangle {
                            Layout.preferredWidth: Constants.size3Xs
                            Layout.preferredHeight: Constants.sizeSm
                            color: Theme.bg
                            opacity: 0.3
                            radius: width / 2
                        }

                        RowLayout {
                            spacing: Constants.size2Xs

                            SvgIcon {
                                icon: managerRoot.actionMode === "install" ? "download" : managerRoot.actionMode === "update" ? "update" : "trash"
                                iconSize: Constants.sizeLg
                                iconColor: Theme.bg
                                flat: true
                            }

                            ThemedText {
                                text: managerRoot.actionMode === "install" ? "Install" : managerRoot.actionMode === "update" ? "Update" : "Remove"
                                font.bold: true
                                color: Theme.bg
                                customSize: Constants.sizeSm
                            }

                        }

                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Theme.bg
                        opacity: execHover.hovered ? 0.15 : 0

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Constants.animFast
                            }

                        }

                    }

                    HoverHandler {
                        id: execHover

                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        id: execTap

                        onTapped: managerRoot.executeBatch()
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Constants.animFast
                        }

                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutBack
                        }

                    }

                }

            }

        }

    }

}
