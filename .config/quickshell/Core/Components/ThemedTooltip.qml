import QtQuick
import QtQuick.Controls
import qs.Core

ToolTip {
    id: control

    delay: 300
    timeout: 3000
    bottomPadding: 8

    contentItem: ThemedText {
        text: control.text
        color: Tokens.textPrimary
        font.weight: Font.DemiBold
        customSize: Constants.sizeSm
    }

    background: Item {
        Rectangle {
            x: 0
            y: 2
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 0
            y: 0
            width: parent.width
            height: Math.max(0, parent.height - 2)
            color: Tokens.surface0
            radius: Tokens.radiusSm
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong
        }
    }

}
