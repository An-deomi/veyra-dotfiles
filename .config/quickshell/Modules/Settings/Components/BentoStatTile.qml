import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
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
    implicitHeight: Math.max(78, tileRow.implicitHeight + Constants.sizeMd * 2)
    radius: Chrome.radiusLg
    color: attention ? Chrome.attentionTint : Theme.bgSecondary
    border.width: Chrome.borderWidth
    border.color: attention
        ? Chrome.attention
        : (clickable && tileHover.hovered ? Chrome.accentTintStrong : (active ? Chrome.accentTintStrong : Chrome.borderColor))
    scale: (clickable && tileTap.pressed) ? 0.985 : 1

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
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: root.radius
        anchors.rightMargin: root.radius
        height: 1
        color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.07 : 0.18)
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
                font.weight: Font.DemiBold
                font.letterSpacing: 0.7
                color: Theme.muted
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            ThemedText {
                text: root.value
                customSize: Constants.sizeMd + 1
                font.weight: Font.Bold
                font.features: ({ "tnum": 1 })
                color: root.attention ? Chrome.attention : (root.active ? Theme.accent : Theme.fg)
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            ThemedText {
                visible: root.detail !== ""
                text: root.detail
                customSize: Constants.sizeXs
                color: Theme.muted
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Rectangle {
            visible: root.icon !== ""
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            Layout.alignment: Qt.AlignTop
            radius: Chrome.radiusMd
            color: root.attention ? Chrome.attentionTint : (root.active ? Chrome.accentTint : Theme.bgTertiary)
            border.width: Chrome.borderWidth
            border.color: root.attention ? Chrome.attention : (root.active ? Chrome.accentTintStrong : Chrome.borderColor)

            SvgIcon {
                anchors.centerIn: parent
                icon: root.icon
                iconSize: 16
                flat: true
                iconColor: root.attention ? Chrome.attention : (root.active ? Theme.accent : Theme.muted)
            }
        }
    }

    HoverHandler {
        id: tileHover

        enabled: root.clickable
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        id: tileTap

        enabled: root.clickable
        onTapped: root.clicked()
    }
}
