import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

RowLayout {
    id: root

    property string processName: ""
    property string pidText: ""
    property string cpuText: ""
    property string memoryText: ""

    Layout.fillWidth: true
    Layout.preferredHeight: 22
    spacing: 8

    ThemedText {
        Layout.fillWidth: true
        text: root.processName
        customSize: 10
        font.weight: Font.DemiBold
        color: Tokens.textPrimary
        elide: Text.ElideRight
    }

    ThemedText {
        text: root.pidText.length ? "#" + root.pidText : ""
        customSize: 8
        color: Tokens.textMuted
        font.features: ({ "tnum": 1 })
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 34
    }

    ThemedText {
        text: root.cpuText
        customSize: 10
        font.bold: true
        font.features: ({ "tnum": 1 })
        color: Tokens.accent
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 42
    }

    ThemedText {
        text: root.memoryText
        customSize: 10
        font.features: ({ "tnum": 1 })
        color: Tokens.textMuted
        horizontalAlignment: Text.AlignRight
        Layout.preferredWidth: 42
    }
}
