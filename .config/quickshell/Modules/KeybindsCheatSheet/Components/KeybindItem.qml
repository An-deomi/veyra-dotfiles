import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property var uiElements: []
    property var defaultKeys: []
    property string desc: ""
    property string command: ""
    property bool custom: false
    property bool editable: true
    property bool modified: false
    property bool disabled: false
    property var bindData: ({})

    readonly property string subLineText: {
        let parts = [];
        if (!root.custom && root.modified && root.defaultKeys && root.defaultKeys.length > 0 && root.bindData.rawCombo !== root.bindData.defaultCombo)
            parts.push("Default: " + root.defaultKeys.join(" + "));
        if (root.command !== "")
            parts.push(root.command);
        return parts.join(" · ");
    }

    signal editRequested(var data)
    signal deleteRequested(var data)
    signal toggleDisabledRequested(var data)
    signal resetRequested(var data)

    Layout.fillWidth: true
    implicitHeight: Math.max(46, contentRow.implicitHeight + 16)
    radius: Tokens.radiusMd
    color: rowHover.hovered ? Tokens.surface1 : "transparent"
    border.width: rowHover.hovered ? Tokens.outlineWidth : 0
    border.color: Tokens.outlineSubtle

    Behavior on color { ColorAnimation { duration: Constants.animFast } }

    HoverHandler { id: rowHover }
    TapHandler {
        enabled: root.editable
        onDoubleTapped: root.editRequested(root.bindData)
    }

    RowLayout {
        id: contentRow

        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        anchors.topMargin: 8
        anchors.bottomMargin: 8
        spacing: Constants.sizeMd

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                ThemedText {
                    text: root.desc
                    customSize: Constants.sizeSm
                    font.weight: Font.DemiBold
                    font.strikeout: root.disabled
                    color: root.disabled ? Theme.muted : Theme.fg
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    elide: Text.ElideRight
                    Layout.alignment: Qt.AlignVCenter
                }

                Rectangle {
                    visible: root.custom
                    implicitHeight: 20
                    implicitWidth: customBadgeText.implicitWidth + 12
                    radius: Tokens.radiusPill
                    color: Tokens.surfaceAccentWarm
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: customBadgeText
                        anchors.centerIn: parent
                        text: "CUSTOM"
                        customSize: Constants.sizeXs
                        color: Tokens.accent
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }

                Rectangle {
                    visible: !root.custom && root.modified && !root.disabled
                    implicitHeight: 20
                    implicitWidth: modBadgeText.implicitWidth + 12
                    radius: Tokens.radiusPill
                    color: Tokens.surfaceAccentWarm
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: modBadgeText
                        anchors.centerIn: parent
                        text: "MODIFIED"
                        customSize: Constants.sizeXs
                        color: Tokens.accent
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }

                Rectangle {
                    visible: root.disabled
                    implicitHeight: 20
                    implicitWidth: disBadgeText.implicitWidth + 12
                    radius: Tokens.radiusPill
                    color: Tokens.dangerTint
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.danger
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: disBadgeText
                        anchors.centerIn: parent
                        text: "DISABLED"
                        customSize: Constants.sizeXs
                        color: Tokens.danger
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }

                Rectangle {
                    visible: !root.editable
                    implicitHeight: 20
                    implicitWidth: grpBadgeText.implicitWidth + 12
                    radius: Tokens.radiusPill
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: grpBadgeText
                        anchors.centerIn: parent
                        text: "GROUPED"
                        customSize: Constants.sizeXs
                        color: Tokens.textMuted
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.5
                    }
                }
            }

            ThemedText {
                visible: root.subLineText !== ""
                text: root.subLineText
                customSize: Constants.sizeXs
                color: Theme.muted
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Row {
            spacing: 5
            opacity: root.disabled ? 0.45 : 1
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                model: root.uiElements

                delegate: Item {
                    required property var modelData
                    readonly property bool isSuperCap: modelData.isKey && String(modelData.text || "").toLowerCase() === "super"

                    width: modelData.isKey ? keyCapBadge.implicitWidth : sepText.implicitWidth
                    height: 28

                    KeycapBadge {
                        id: keyCapBadge

                        visible: modelData.isKey
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.isKey ? modelData.text : ""
                        accent: isSuperCap
                    }

                    ThemedText {
                        id: sepText

                        visible: !modelData.isKey
                        text: !modelData.isKey ? modelData.text : ""
                        color: Tokens.textMuted
                        customSize: Constants.sizeXs + 1
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }

        RowLayout {
            visible: root.editable
            spacing: Constants.size2Xs
            Layout.alignment: Qt.AlignVCenter
            opacity: rowHover.hovered || root.modified || root.disabled ? 1.0 : 0.80

            Behavior on opacity { NumberAnimation { duration: Constants.animFast } }

            SvgIconButton {
                icon: "pixel-sliders"
                iconSize: Constants.sizeSm
                padding: Constants.size2Xs
                flat: true
                iconColor: Theme.muted
                hoverColor: Theme.accent
                onClicked: root.editRequested(root.bindData)

                ThemedTooltip {
                    visible: parent.hovered
                    text: root.custom ? "Edit shortcut" : "Rebind / edit"
                }
            }

            SvgIconButton {
                visible: !root.custom
                icon: root.disabled ? "pixel-eye" : "pixel-eye-off"
                iconSize: Constants.sizeSm
                padding: Constants.size2Xs
                flat: true
                iconColor: root.disabled ? Tokens.danger : Tokens.textMuted
                hoverColor: root.disabled ? Tokens.accent : Tokens.danger
                onClicked: root.toggleDisabledRequested(root.bindData)

                ThemedTooltip {
                    visible: parent.hovered
                    text: root.disabled ? "Enable shortcut" : "Disable shortcut"
                }
            }

            SvgIconButton {
                visible: !root.custom && root.modified
                icon: "pixel-refresh"
                iconSize: Constants.sizeSm
                padding: Constants.size2Xs
                flat: true
                iconColor: Theme.muted
                hoverColor: Theme.accent
                onClicked: root.resetRequested(root.bindData)

                ThemedTooltip {
                    visible: parent.hovered
                    text: "Reset to default"
                }
            }

            SvgIconButton {
                visible: root.custom
                icon: "pixel-trash"
                crisp: true
                iconSize: Constants.sizeSm
                padding: Constants.size2Xs
                flat: true
                iconColor: Tokens.textMuted
                hoverColor: Tokens.danger
                onClicked: root.deleteRequested(root.bindData)

                ThemedTooltip {
                    visible: parent.hovered
                    text: "Delete shortcut"
                }
            }
        }
    }
}
