import QtQuick
import qs.Core

Item {
    id: root

    property string text: ""
    property bool accent: false
    property bool compact: false

    implicitHeight: compact ? 22 : 28
    implicitWidth: Math.max(capLbl.implicitWidth + (compact ? 12 : 16), compact ? 22 : 28)

    // Hard-offset mechanical keycap shadow
    Rectangle {
        x: 0
        y: 2
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusSm
        color: Tokens.hardShadowColor
    }

    // Keycap top surface
    Rectangle {
        x: 0
        y: 0
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusSm
        color: root.accent ? Tokens.surfaceAccentWarm : Tokens.surface1
        border.width: Tokens.outlineWidth
        border.color: root.accent ? Tokens.outlineActive : Tokens.outlineStrong

        ThemedText {
            id: capLbl

            anchors.centerIn: parent
            text: root.text
            customSize: root.compact ? 9 : Constants.sizeXs + 1
            font.bold: true
            color: root.accent ? Tokens.accent : Tokens.textPrimary
        }
    }
}
