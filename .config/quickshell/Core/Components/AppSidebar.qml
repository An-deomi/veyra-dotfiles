import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property string title: ""
    property string subtitle: ""
    property string brandIcon: "settings-icon"
    property int sidebarWidth: 256
    property alias contentSpacing: contentCol.spacing
    default property alias content: contentCol.data

    Layout.preferredWidth: root.sidebarWidth
    Layout.minimumWidth: root.sidebarWidth
    Layout.maximumWidth: root.sidebarWidth
    Layout.fillHeight: true
    color: Theme.bgSecondary

    Divider {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        vertical: true
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeLg
            Layout.rightMargin: Constants.sizeLg
            Layout.topMargin: Constants.sizeLg
            Layout.bottomMargin: Constants.sizeMd
            spacing: Constants.sizeSm
            visible: root.title !== "" || root.subtitle !== ""

            Rectangle {
                visible: root.brandIcon !== ""
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                Layout.alignment: Qt.AlignVCenter
                radius: Chrome.radiusMd
                color: Chrome.accentTint
                border.width: Chrome.borderWidth
                border.color: Chrome.accentTintStrong

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.brandIcon
                    iconSize: 18
                    flat: true
                    iconColor: Theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 1

                ThemedText {
                    Layout.fillWidth: true
                    visible: root.title !== ""
                    text: root.title
                    customSize: Constants.sizeLg
                    font.weight: Font.Bold
                    font.letterSpacing: 0.8
                    color: Theme.fg
                    elide: Text.ElideRight
                }

                ThemedText {
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    customSize: Constants.sizeXs
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.7
                    color: Theme.muted
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: Constants.sizeMd
            Layout.rightMargin: Constants.sizeMd
            Layout.preferredHeight: 1
            color: Chrome.borderColor
        }

        Flickable {
            id: navFlickable

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: contentCol.implicitHeight + Constants.sizeLg

            ColumnLayout {
                id: contentCol

                width: navFlickable.width
                spacing: Constants.size2Xs

                Item {
                    Layout.preferredHeight: Constants.sizeSm
                }
            }

            ScrollBar.vertical: ScrollBar {
                parent: navFlickable
                anchors.right: navFlickable.right
                anchors.top: navFlickable.top
                anchors.bottom: navFlickable.bottom
                policy: ScrollBar.AsNeeded
                width: Constants.size2Xs
            }
        }
    }
}
