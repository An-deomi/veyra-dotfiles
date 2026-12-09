import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

ColumnLayout {
    id: root

    property string title: ""
    property string category: ""
    property string subtitle: ""
    property string icon: ""
    property bool showFoldButton: false
    property bool allGroupsCollapsed: true

    signal foldToggled()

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
                visible: root.icon !== ""
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                Layout.alignment: Qt.AlignVCenter
                radius: Chrome.radiusMd
                color: Chrome.accentTint
                border.width: Chrome.borderWidth
                border.color: Chrome.accentTintStrong

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.icon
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
                        text: root.title
                        customSize: Constants.sizeXl
                        font.weight: Font.Bold
                        color: Theme.fg
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: root.category !== ""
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
                            text: root.category
                            customSize: Constants.sizeXs
                            font.weight: Font.DemiBold
                            font.letterSpacing: 0.7
                            color: Theme.muted
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                ThemedText {
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    customSize: Constants.sizeXs + 1
                    color: Theme.muted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                visible: root.showFoldButton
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
                        rotation: root.allGroupsCollapsed ? 0 : 180

                        Behavior on rotation {
                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    ThemedText {
                        text: root.allGroupsCollapsed ? "Expand all" : "Collapse all"
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.DemiBold
                        color: foldHover.hovered ? Theme.accent : Theme.fg
                    }
                }

                HoverHandler { id: foldHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.foldToggled() }
            }
        }
    }

    Divider {}
}
