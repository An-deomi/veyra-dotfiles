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

    Layout.preferredWidth: 64
    Layout.minimumWidth: 64
    Layout.maximumWidth: 64
    Layout.fillHeight: true
    color: Theme.bgTertiary

    Divider {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        vertical: true
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: Constants.sizeMd
        anchors.bottomMargin: Constants.sizeMd
        spacing: Constants.sizeXs

        // Top brand home button
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: Chrome.radiusMd
            color: brandHover.hovered ? Chrome.accentTintStrong : Chrome.accentTint
            border.width: Chrome.borderWidth
            border.color: Chrome.accentTintStrong
            scale: brandTap.pressed ? 0.95 : 1

            Behavior on color { ColorAnimation { duration: Constants.animFast } }
            Behavior on scale { NumberAnimation { duration: Constants.animUltraFast; easing.type: Easing.OutCubic } }

            SvgIcon {
                anchors.centerIn: parent
                icon: "settings-icon"
                iconSize: 19
                flat: true
                iconColor: Theme.accent
            }

            ThemedTooltip {
                x: parent.width + 10
                y: Math.round((parent.height - height) / 2)
                visible: brandHover.hovered
                text: "Veyra Settings"
            }

            HoverHandler { id: brandHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: brandTap; onTapped: root.brandClicked() }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 28
            Layout.preferredHeight: 1
            Layout.topMargin: 4
            Layout.bottomMargin: 4
            color: Chrome.borderColor
        }

        // Primary categories
        Repeater {
            model: (root.sections || []).filter((s) => !s.bottom)

            delegate: Rectangle {
                id: railBtn

                required property var modelData
                readonly property bool isActive: modelData.id === root.activeCategoryId

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: Chrome.radiusMd
                color: isActive ? Chrome.accentTint : (itemHover.hovered ? Theme.bgSecondary : "transparent")
                border.width: Chrome.borderWidth
                border.color: isActive ? Chrome.accentTintStrong : "transparent"
                scale: itemTap.pressed ? 0.95 : 1

                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                Behavior on scale { NumberAnimation { duration: Constants.animUltraFast; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: -6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: railBtn.isActive ? 20 : 0
                    radius: 2
                    color: Theme.accent
                    opacity: railBtn.isActive ? 1 : 0

                    Behavior on height { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Constants.animFast } }
                }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: railBtn.modelData.icon
                    iconSize: 18
                    flat: true
                    iconColor: railBtn.isActive ? Theme.accent : (itemHover.hovered ? Theme.fg : Theme.muted)

                    Behavior on iconColor { ColorAnimation { duration: Constants.animFast } }
                }

                ThemedTooltip {
                    x: parent.width + 10
                    y: Math.round((parent.height - height) / 2)
                    visible: itemHover.hovered
                    text: railBtn.modelData.label
                }

                HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: itemTap; onTapped: root.categorySelected(railBtn.modelData.id) }
            }
        }

        Item {
            Layout.fillHeight: true
        }

        // Search shortcut button
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            radius: Chrome.radiusMd
            color: searchHover.hovered ? Theme.bgSecondary : "transparent"
            border.width: Chrome.borderWidth
            border.color: searchHover.hovered ? Chrome.borderColor : "transparent"
            scale: searchTap.pressed ? 0.95 : 1

            Behavior on color { ColorAnimation { duration: Constants.animFast } }
            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
            Behavior on scale { NumberAnimation { duration: Constants.animUltraFast; easing.type: Easing.OutCubic } }

            SvgIcon {
                anchors.centerIn: parent
                icon: "search"
                iconSize: 16
                flat: true
                iconColor: searchHover.hovered ? Theme.fg : Theme.muted

                Behavior on iconColor { ColorAnimation { duration: Constants.animFast } }
            }

            ThemedTooltip {
                x: parent.width + 10
                y: Math.round((parent.height - height) / 2)
                visible: searchHover.hovered
                text: "Search settings (Ctrl+K)"
            }

            HoverHandler { id: searchHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: searchTap; onTapped: root.searchClicked() }
        }

        // Bottom-anchored categories (e.g. About)
        Repeater {
            model: (root.sections || []).filter((s) => Boolean(s.bottom))

            delegate: Rectangle {
                id: bottomBtn

                required property var modelData
                readonly property bool isActive: modelData.id === root.activeCategoryId

                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: Chrome.radiusMd
                color: isActive ? Chrome.accentTint : (bottomHover.hovered ? Theme.bgSecondary : "transparent")
                border.width: Chrome.borderWidth
                border.color: isActive ? Chrome.accentTintStrong : "transparent"
                scale: bottomTap.pressed ? 0.95 : 1

                Behavior on color { ColorAnimation { duration: Constants.animFast } }
                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                Behavior on scale { NumberAnimation { duration: Constants.animUltraFast; easing.type: Easing.OutCubic } }

                Rectangle {
                    anchors.left: parent.left
                    anchors.leftMargin: -6
                    anchors.verticalCenter: parent.verticalCenter
                    width: 3
                    height: bottomBtn.isActive ? 20 : 0
                    radius: 2
                    color: Theme.accent
                    opacity: bottomBtn.isActive ? 1 : 0

                    Behavior on height { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Constants.animFast } }
                }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: bottomBtn.modelData.icon
                    iconSize: 18
                    flat: true
                    iconColor: bottomBtn.isActive ? Theme.accent : (bottomHover.hovered ? Theme.fg : Theme.muted)

                    Behavior on iconColor { ColorAnimation { duration: Constants.animFast } }
                }

                ThemedTooltip {
                    x: parent.width + 10
                    y: Math.round((parent.height - height) / 2)
                    visible: bottomHover.hovered
                    text: bottomBtn.modelData.label
                }

                HoverHandler { id: bottomHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: bottomTap; onTapped: root.categorySelected(bottomBtn.modelData.id) }
            }
        }

        // Mini live palette pill
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Constants.size2Xs
            Layout.preferredWidth: 34
            Layout.preferredHeight: 18
            radius: 9
            color: Theme.opaqueBg
            border.width: Chrome.borderWidth
            border.color: palHover.hovered ? Theme.accent : Chrome.borderColor
            scale: palTap.pressed ? 0.94 : 1

            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
            Behavior on scale { NumberAnimation { duration: Constants.animUltraFast; easing.type: Easing.OutCubic } }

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

            ThemedTooltip {
                x: parent.width + 10
                y: Math.round((parent.height - height) / 2)
                visible: palHover.hovered
                text: Theme.currentScheme || "Theme Studio"
            }

            HoverHandler { id: palHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { id: palTap; onTapped: root.paletteClicked() }
        }
    }
}
