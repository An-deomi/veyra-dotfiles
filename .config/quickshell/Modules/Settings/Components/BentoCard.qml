import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    property int contentPadding: Constants.sizeLg
    property int bodySpacing: Constants.sizeMd
    property int headerSpacing: Constants.sizeSm
    property bool emphasized: false
    property bool attention: false
    property bool interactive: false
    property bool showSheen: false
    property bool showHeaderDivider: false
    property bool fillBody: false
    property string eyebrow: ""
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property color backgroundColor: attention
        ? Tokens.dangerTint
        : (emphasized ? Tokens.surfaceAccentWarm : Tokens.surface1)
    property color borderColor: attention
        ? Tokens.danger
        : (emphasized
            ? Tokens.outlineActive
            : (interactive && cardMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle))

    property alias headerActions: headerActionsSlot.data
    default property alias content: bodyCol.data

    signal clicked()

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    implicitWidth: outerCol.implicitWidth + contentPadding * 2
    implicitHeight: outerCol.implicitHeight + contentPadding * 2 + Tokens.cardShadowOffset

    // Stationary hitbox behind the face so headerActions inside remain clickable
    MouseArea {
        id: cardMouse

        z: 0
        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.clicked()
    }

    // Hard-offset Neo-Cartoon shadow
    Rectangle {
        z: 0
        x: 0
        y: Tokens.cardShadowOffset
        width: parent.width
        height: Math.max(0, parent.height - Tokens.cardShadowOffset)
        radius: Tokens.radiusLg
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: faceRect

        z: 1
        x: 0
        y: root.interactive && cardMouse.pressed ? Tokens.pressShiftY : 0
        width: parent.width
        height: Math.max(0, parent.height - Tokens.cardShadowOffset)
        radius: Tokens.radiusLg
        color: root.backgroundColor
        border.width: Tokens.outlineWidth
        border.color: root.borderColor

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

        ColumnLayout {
            id: outerCol

            anchors.fill: parent
            anchors.margins: root.contentPadding
            spacing: root.headerSpacing

            RowLayout {
                id: headerRow

                Layout.fillWidth: true
                spacing: Constants.sizeSm
                visible: root.title !== "" || root.eyebrow !== "" || headerActionsSlot.children.length > 0

                Rectangle {
                    visible: root.icon !== ""
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    Layout.alignment: Qt.AlignVCenter
                    radius: Tokens.radiusSm
                    color: root.attention
                        ? Tokens.dangerTint
                        : (root.emphasized ? Tokens.surfaceAccentStrong : Tokens.surface2)
                    border.width: Tokens.outlineWidth
                    border.color: root.attention
                        ? Tokens.danger
                        : (root.emphasized ? Tokens.outlineActive : Tokens.outlineSubtle)

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.icon
                        crisp: icon.startsWith("pixel-")
                        iconSize: 16
                        flat: true
                        iconColor: root.attention
                            ? Tokens.danger
                            : (root.emphasized ? Tokens.accent : Tokens.textMuted)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    ThemedText {
                        visible: root.eyebrow !== ""
                        text: root.eyebrow.toUpperCase()
                        customSize: Constants.sizeXs
                        font.weight: Font.Bold
                        font.letterSpacing: 0.8
                        color: root.attention ? Tokens.danger : Tokens.textMuted
                        opacity: 0.85
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    ThemedText {
                        visible: root.title !== ""
                        text: root.title
                        customSize: Constants.sizeMd
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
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

                RowLayout {
                    id: headerActionsSlot

                    Layout.alignment: Qt.AlignVCenter
                    spacing: Constants.sizeXs
                }
            }

            Rectangle {
                visible: root.showHeaderDivider && headerRow.visible
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }

            ColumnLayout {
                id: bodyCol

                Layout.fillWidth: true
                Layout.fillHeight: root.fillBody
                spacing: root.bodySpacing
            }
        }
    }
}
