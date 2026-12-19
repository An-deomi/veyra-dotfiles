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
    Layout.fillHeight: false
    spacing: 0

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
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

            // Chunky icon tile with hard shadow
            Item {
                visible: root.icon !== ""
                Layout.preferredWidth: 42
                Layout.preferredHeight: 42 + Tokens.buttonShadowOffset
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    z: 0
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: 42
                    height: 42
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    z: 1
                    x: 0
                    y: 0
                    width: 42
                    height: 42
                    radius: Tokens.radiusMd
                    color: Tokens.surfaceAccentWarm
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.icon
                        crisp: icon.startsWith("pixel-")
                        iconSize: 18
                        flat: true
                        iconColor: Tokens.accent
                    }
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
                        font.family: Tokens.displayFontFamily
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                    }

                    Rectangle {
                        visible: root.category !== ""
                        implicitHeight: 22
                        implicitWidth: catLbl.implicitWidth + Constants.sizeSm * 2
                        radius: Tokens.radiusSm
                        color: Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineSubtle
                        Layout.alignment: Qt.AlignVCenter

                        ThemedText {
                            id: catLbl

                            anchors.centerIn: parent
                            text: root.category
                            customSize: Constants.sizeXs
                            font.family: Tokens.displayFontFamily
                            font.weight: Font.Bold
                            font.letterSpacing: 0.7
                            color: Tokens.textMuted
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                ThemedText {
                    visible: root.subtitle !== ""
                    text: root.subtitle
                    customSize: Constants.sizeXs + 1
                    color: Tokens.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Neo-Cartoon fold/unfold push-down pill button
            Item {
                visible: root.showFoldButton
                implicitWidth: foldRow.implicitWidth + Constants.sizeMd * 2
                implicitHeight: 36
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    z: 0
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: parent.width
                    height: 33
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    z: 1
                    x: 0
                    y: foldMouse.pressed ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: 33
                    radius: Tokens.radiusMd
                    color: foldMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: foldMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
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
                            iconColor: foldMouse.containsMouse ? Tokens.accent : Tokens.textMuted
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
                            font.weight: Font.Bold
                            color: foldMouse.containsMouse ? Tokens.accent : Tokens.textPrimary
                        }
                    }
                }

                MouseArea {
                    id: foldMouse

                    z: 2
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.foldToggled()
                }
            }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.fillHeight: false
        Layout.preferredHeight: Tokens.outlineWidth
        color: Tokens.outlineSubtle
    }
}
