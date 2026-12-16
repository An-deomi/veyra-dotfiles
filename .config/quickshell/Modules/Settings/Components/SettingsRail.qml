import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property var sections: []
    property string activeCategoryId: "personalization"

    signal categorySelected(string categoryId)
    signal brandClicked()
    signal searchClicked()
    signal paletteClicked()

    Layout.preferredWidth: 66
    Layout.minimumWidth: 66
    Layout.maximumWidth: 66
    Layout.fillHeight: true
    color: Tokens.surface0

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Tokens.outlineWidth
        color: Tokens.outlineSubtle
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Constants.sizeMd
        anchors.bottomMargin: Constants.sizeMd
        spacing: Constants.sizeXs

        // Top brand home button
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 42
            Layout.preferredHeight: 42 + Tokens.buttonShadowOffset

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
                y: brandMouse.pressed ? Tokens.pressShiftY : 0
                width: 42
                height: 42
                radius: Tokens.radiusMd
                color: brandMouse.containsMouse ? Tokens.surfaceAccentStrong : Tokens.surfaceAccentWarm
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive

                Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Constants.animFast } }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "pixel-settings"
                    crisp: true
                    iconSize: 19
                    flat: true
                    iconColor: Tokens.accent
                }
            }

            ThemedTooltip {
                x: parent.width + 10
                y: Math.round((parent.height - height) / 2)
                visible: brandMouse.containsMouse
                text: "Veyra Settings"
            }

            MouseArea {
                id: brandMouse

                z: 2
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.brandClicked()
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 30
            Layout.preferredHeight: Tokens.outlineWidth
            Layout.topMargin: 2
            Layout.bottomMargin: 2
            radius: 1
            color: Tokens.outlineSubtle
        }

        // Primary categories
        Repeater {
            model: (root.sections || []).filter((s) => !s.bottom)

            delegate: Item {
                id: railBtn

                required property var modelData
                readonly property bool isActive: modelData.id === root.activeCategoryId

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44 + Tokens.buttonShadowOffset

                Rectangle {
                    z: 0
                    visible: railBtn.isActive || itemMouse.containsMouse
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: 44
                    height: 44
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    z: 1
                    x: 0
                    y: itemMouse.pressed ? Tokens.pressShiftY : 0
                    width: 44
                    height: 44
                    radius: Tokens.radiusMd
                    color: railBtn.isActive
                        ? Tokens.accent
                        : (itemMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: railBtn.isActive
                        ? Tokens.outlineContrast
                        : (itemMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: railBtn.modelData.icon
                        crisp: icon.startsWith("pixel-")
                        iconSize: 18
                        flat: true
                        iconColor: railBtn.isActive
                            ? Tokens.surface0
                            : (itemMouse.containsMouse ? Tokens.accent : Tokens.textMuted)

                        Behavior on iconColor { ColorAnimation { duration: Constants.animFast } }
                    }
                }

                ThemedTooltip {
                    x: parent.width + 10
                    y: Math.round((parent.height - height) / 2)
                    visible: itemMouse.containsMouse
                    text: railBtn.modelData.label
                }

                MouseArea {
                    id: itemMouse

                    z: 2
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.categorySelected(railBtn.modelData.id)
                }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        // Search shortcut button
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38 + Tokens.buttonShadowOffset

            Rectangle {
                z: 0
                x: 0
                y: Tokens.buttonShadowOffset
                width: 38
                height: 38
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                z: 1
                x: 0
                y: searchMouse.pressed ? Tokens.pressShiftY : 0
                width: 38
                height: 38
                radius: Tokens.radiusMd
                color: searchMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: searchMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "pixel-search"
                    crisp: true
                    iconSize: 16
                    flat: true
                    iconColor: searchMouse.containsMouse ? Tokens.accent : Tokens.textMuted

                    Behavior on iconColor { ColorAnimation { duration: Constants.animFast } }
                }
            }

            ThemedTooltip {
                x: parent.width + 10
                y: Math.round((parent.height - height) / 2)
                visible: searchMouse.containsMouse
                text: "Search settings (Ctrl+K)"
            }

            MouseArea {
                id: searchMouse

                z: 2
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.searchClicked()
            }
        }

        // Bottom-anchored categories (e.g. About)
        Repeater {
            model: (root.sections || []).filter((s) => Boolean(s.bottom))

            delegate: Item {
                id: bottomBtn

                required property var modelData
                readonly property bool isActive: modelData.id === root.activeCategoryId

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44 + Tokens.buttonShadowOffset

                Rectangle {
                    z: 0
                    visible: bottomBtn.isActive || bottomMouse.containsMouse
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: 44
                    height: 44
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    z: 1
                    x: 0
                    y: bottomMouse.pressed ? Tokens.pressShiftY : 0
                    width: 44
                    height: 44
                    radius: Tokens.radiusMd
                    color: bottomBtn.isActive
                        ? Tokens.accent
                        : (bottomMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: bottomBtn.isActive
                        ? Tokens.outlineContrast
                        : (bottomMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: bottomBtn.modelData.icon
                        crisp: icon.startsWith("pixel-")
                        iconSize: 18
                        flat: true
                        iconColor: bottomBtn.isActive
                            ? Tokens.surface0
                            : (bottomMouse.containsMouse ? Tokens.accent : Tokens.textMuted)

                        Behavior on iconColor { ColorAnimation { duration: Constants.animFast } }
                    }
                }

                ThemedTooltip {
                    x: parent.width + 10
                    y: Math.round((parent.height - height) / 2)
                    visible: bottomMouse.containsMouse
                    text: bottomBtn.modelData.label
                }

                MouseArea {
                    id: bottomMouse

                    z: 2
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.categorySelected(bottomBtn.modelData.id)
                }
            }
        }

        // Mini live palette pill
        Item {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Constants.size2Xs
            Layout.preferredWidth: 36
            Layout.preferredHeight: 20 + Tokens.buttonShadowOffset

            Rectangle {
                z: 0
                x: 0
                y: 2
                width: 36
                height: 20
                radius: 10
                color: Tokens.hardShadowColor
            }

            Rectangle {
                z: 1
                x: 0
                y: palMouse.pressed ? 1 : 0
                width: 36
                height: 20
                radius: 10
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: palMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                Row {
                    anchors.centerIn: parent
                    spacing: 4

                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.accent
                    }

                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.accentComplementary
                    }
                }
            }

            ThemedTooltip {
                x: parent.width + 10
                y: Math.round((parent.height - height) / 2)
                visible: palMouse.containsMouse
                text: Theme.currentScheme || "Theme Studio"
            }

            MouseArea {
                id: palMouse

                z: 2
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.paletteClicked()
            }
        }
    }
}
