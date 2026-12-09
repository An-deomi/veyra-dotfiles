import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property int contentPadding: Constants.sizeLg
    property int bodySpacing: Constants.sizeMd
    property int headerSpacing: Constants.sizeSm
    property bool emphasized: false
    property bool attention: false
    property bool interactive: false
    property bool showSheen: true
    property bool showHeaderDivider: false
    property bool fillBody: false
    property string eyebrow: ""
    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property color backgroundColor: attention ? Chrome.attentionTint : (emphasized ? Chrome.accentTint : Theme.bgSecondary)
    property color borderColor: attention ? Chrome.attention : (emphasized ? Chrome.accentTintStrong : (interactive && cardHover.hovered ? Theme.muted : Chrome.borderColor))

    property alias headerActions: headerActionsSlot.data
    default property alias content: bodyCol.data

    signal clicked()

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    radius: Chrome.radiusLg
    color: root.backgroundColor
    border.width: Chrome.borderWidth
    border.color: root.borderColor
    implicitWidth: outerCol.implicitWidth + contentPadding * 2
    implicitHeight: outerCol.implicitHeight + contentPadding * 2
    scale: (interactive && cardTap.pressed) ? 0.99 : 1

    Behavior on color {
        ColorAnimation { duration: Constants.animFast }
    }

    Behavior on border.color {
        ColorAnimation { duration: Constants.animFast }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animUltraFast
            easing.type: Easing.OutCubic
        }
    }

    // Recessed top glass sheen hairline
    Rectangle {
        visible: root.showSheen
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.radius
        anchors.rightMargin: root.radius
        height: 1
        color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.07 : 0.18)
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
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                Layout.alignment: Qt.AlignVCenter
                radius: Chrome.radiusSm
                color: root.attention ? Chrome.attentionTint : (root.emphasized ? Chrome.accentTint : Theme.bgTertiary)
                border.width: Chrome.borderWidth
                border.color: root.attention ? Chrome.attention : (root.emphasized ? Chrome.accentTintStrong : Chrome.borderColor)

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.icon
                    iconSize: 15
                    flat: true
                    iconColor: root.attention ? Chrome.attention : (root.emphasized ? Theme.accent : Theme.muted)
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
                    color: root.attention ? Chrome.attention : Theme.muted
                    opacity: 0.8
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.title !== ""
                    text: root.title
                    customSize: Constants.sizeMd
                    font.weight: Font.DemiBold
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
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

            RowLayout {
                id: headerActionsSlot

                Layout.alignment: Qt.AlignVCenter
                spacing: Constants.sizeXs
            }
        }

        Divider {
            visible: root.showHeaderDivider && headerRow.visible
        }

        ColumnLayout {
            id: bodyCol

            Layout.fillWidth: true
            Layout.fillHeight: root.fillBody
            spacing: root.bodySpacing
        }
    }

    HoverHandler {
        id: cardHover

        enabled: root.interactive
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        id: cardTap

        enabled: root.interactive
        onTapped: root.clicked()
    }
}
