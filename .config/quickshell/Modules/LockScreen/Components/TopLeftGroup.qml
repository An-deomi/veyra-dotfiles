import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    implicitWidth: layout.implicitWidth + Constants.sizeXl
    implicitHeight: 39

    Rectangle {
        x: 0
        y: 3
        width: parent.width
        height: 36
        radius: Tokens.radiusPill
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: pillBg

        x: 0
        y: 0
        width: parent.width
        height: 36
        radius: Tokens.radiusPill
        color: Tokens.surface0
        border.color: Tokens.outlineStrong
        border.width: Tokens.outlineWidth

        RowLayout {
            id: layout

            anchors.centerIn: parent
            spacing: Constants.sizeSm

            SvgIcon {
                icon: "pixel-lock"
                iconSize: Constants.sizeMd
                iconColor: Tokens.accent
                flat: true
            }

            ThemedText {
                text: "LOCKED ✦"
                font.letterSpacing: Constants.size3Xs
                font.bold: true
                customSize: 11
                color: Tokens.textPrimary
            }

        }

    }

}
