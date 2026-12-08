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
    property bool showDivider: false
    default property alias actions: rightSlot.data

    Layout.fillWidth: true
    spacing: 0

    Item {
        Layout.fillWidth: true
        implicitHeight: Math.max(headerRow.implicitHeight + Constants.sizeLg * 2, 78)

        RowLayout {
            id: headerRow

            anchors.fill: parent
            anchors.leftMargin: Constants.sizeXl
            anchors.rightMargin: Constants.sizeXl
            anchors.topMargin: Constants.sizeMd
            anchors.bottomMargin: Constants.sizeMd
            spacing: Constants.sizeMd

            Rectangle {
                visible: root.icon !== ""
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42
                Layout.alignment: Qt.AlignVCenter
                radius: Chrome.radiusMd
                color: Chrome.accentTint
                border.width: Chrome.borderWidth
                border.color: Chrome.accentTintStrong

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.icon
                    iconSize: 19
                    flat: true
                    iconColor: Theme.accent
                }
            }

            ColumnLayout {
                spacing: 3
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    ThemedText {
                        text: root.title
                        customSize: Constants.sizeXl + 2
                        font.weight: Font.Bold
                        color: Theme.fg
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: root.category !== ""
                        implicitHeight: 22
                        implicitWidth: categoryText.implicitWidth + Constants.sizeSm * 2 + 2
                        radius: height / 2
                        color: Chrome.accentTint
                        border.width: Chrome.borderWidth
                        border.color: Chrome.accentTintStrong
                        Layout.alignment: Qt.AlignVCenter

                        ThemedText {
                            id: categoryText
                            anchors.centerIn: parent
                            text: root.category
                            customSize: Constants.sizeXs
                            font.weight: Font.Bold
                            font.letterSpacing: 0.7
                            color: Theme.accent
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                ThemedText {
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    customSize: Constants.sizeXs + 2
                    color: Theme.muted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            RowLayout {
                id: rightSlot
                Layout.alignment: Qt.AlignVCenter
                spacing: Constants.sizeSm
            }
        }
    }

    Divider {
        visible: root.showDivider
    }
}
