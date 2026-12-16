import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    property string icon: ""
    property string label: ""
    property string value: ""
    property string detail: ""
    property bool active: false
    property bool attention: false
    property bool clickable: false

    signal clicked()

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: 1
    implicitWidth: Math.max(160, tileRow.implicitWidth + Constants.sizeMd * 2)
    implicitHeight: Math.max(82, tileRow.implicitHeight + Constants.sizeMd * 2 + Tokens.buttonShadowOffset)

    // Hard-offset Neo-Cartoon shadow
    Rectangle {
        z: 0
        x: 0
        y: Tokens.buttonShadowOffset
        width: parent.width
        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
        radius: Tokens.radiusLg
        color: Tokens.hardShadowColor
    }

    // Opaque tile face with physical push-down
    Rectangle {
        z: 1
        x: 0
        y: root.clickable && tileMouse.pressed ? Tokens.pressShiftY : 0
        width: parent.width
        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
        radius: Tokens.radiusLg
        color: root.attention
            ? Tokens.dangerTint
            : (root.active
                ? Tokens.surfaceAccentWarm
                : (root.clickable && tileMouse.containsMouse ? Tokens.surface2 : Tokens.surface1))
        border.width: Tokens.outlineWidth
        border.color: root.attention
            ? Tokens.danger
            : ((root.active || (root.clickable && tileMouse.containsMouse))
                ? Tokens.outlineActive
                : Tokens.outlineSubtle)

        Behavior on y {
            NumberAnimation {
                duration: Tokens.pressDuration
                easing.type: Easing.OutCubic
            }
        }

        Behavior on color {
            ColorAnimation { duration: Constants.animFast }
        }

        Behavior on border.color {
            ColorAnimation { duration: Constants.animFast }
        }

        RowLayout {
            id: tileRow

            anchors.fill: parent
            anchors.margins: Constants.sizeMd
            spacing: Constants.sizeSm

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 3

                ThemedText {
                    text: root.label.toUpperCase()
                    customSize: Constants.sizeXs
                    font.weight: Font.Bold
                    font.letterSpacing: 0.7
                    color: Tokens.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    text: root.value
                    customSize: Constants.sizeMd + 1
                    font.weight: Font.Bold
                    font.features: ({ "tnum": 1 })
                    color: root.attention
                        ? Tokens.danger
                        : (root.active ? Tokens.accent : Tokens.textPrimary)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.detail !== ""
                    text: root.detail
                    customSize: Constants.sizeXs
                    color: Tokens.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                visible: root.icon !== ""
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                Layout.alignment: Qt.AlignTop
                radius: Tokens.radiusSm
                color: root.attention
                    ? Tokens.dangerTint
                    : (root.active ? Tokens.surfaceAccentStrong : Tokens.surface2)
                border.width: Tokens.outlineWidth
                border.color: root.attention
                    ? Tokens.danger
                    : (root.active ? Tokens.outlineActive : Tokens.outlineSubtle)

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.icon
                    crisp: icon.startsWith("pixel-")
                    iconSize: 16
                    flat: true
                    iconColor: root.attention
                        ? Tokens.danger
                        : (root.active ? Tokens.accent : Tokens.textMuted)
                }
            }
        }
    }

    // Stationary hitbox
    MouseArea {
        id: tileMouse

        z: 2
        anchors.fill: parent
        enabled: root.clickable
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }
}
