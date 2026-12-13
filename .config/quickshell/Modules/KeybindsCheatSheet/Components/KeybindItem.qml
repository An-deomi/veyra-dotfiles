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
    implicitHeight: Math.max(44, contentRow.implicitHeight + 16)
    radius: Chrome.radiusMd
    color: rowHover.hovered ? Theme.bgTertiary : "transparent"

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
                    implicitHeight: 18
                    implicitWidth: customBadgeText.implicitWidth + 10
                    radius: height / 2
                    color: Chrome.accentTint
                    border.width: Chrome.borderWidth
                    border.color: Chrome.accentTintStrong
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: customBadgeText
                        anchors.centerIn: parent
                        text: "CUSTOM"
                        customSize: Constants.sizeXs
                        color: Theme.accent
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }

                Rectangle {
                    visible: !root.custom && root.modified && !root.disabled
                    implicitHeight: 18
                    implicitWidth: modBadgeText.implicitWidth + 10
                    radius: height / 2
                    color: Chrome.accentTint
                    border.width: Chrome.borderWidth
                    border.color: Chrome.accentTintStrong
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: modBadgeText
                        anchors.centerIn: parent
                        text: "MODIFIED"
                        customSize: Constants.sizeXs
                        color: Theme.accent
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }

                Rectangle {
                    visible: root.disabled
                    implicitHeight: 18
                    implicitWidth: disBadgeText.implicitWidth + 10
                    radius: height / 2
                    color: Chrome.attentionTint
                    border.width: Chrome.borderWidth
                    border.color: Chrome.attention
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: disBadgeText
                        anchors.centerIn: parent
                        text: "DISABLED"
                        customSize: Constants.sizeXs
                        color: Chrome.attention
                        font.weight: Font.Bold
                        font.letterSpacing: 0.5
                    }
                }

                Rectangle {
                    visible: !root.editable
                    implicitHeight: 18
                    implicitWidth: grpBadgeText.implicitWidth + 10
                    radius: height / 2
                    color: Theme.bgSecondary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: grpBadgeText
                        anchors.centerIn: parent
                        text: "GROUPED"
                        customSize: Constants.sizeXs
                        color: Theme.muted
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

                    width: modelData.isKey ? keyCapBase.width : sepText.implicitWidth
                    height: 26

                    Rectangle {
                        id: keyCapBase

                        visible: modelData.isKey
                        width: Math.max(capText.implicitWidth + Constants.sizeMd, Constants.size2Xl + 2)
                        height: Constants.size2Xl + 2
                        radius: Chrome.radiusSm
                        color: Theme.border
                        anchors.verticalCenter: parent.verticalCenter

                        Rectangle {
                            id: keyCapSurface

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            height: parent.height - 2
                            radius: Chrome.radiusSm
                            color: isSuperCap ? Chrome.accentTint : Theme.bgTertiary
                            border.color: isSuperCap ? Chrome.accentTintStrong : Chrome.borderColor
                            border.width: Chrome.borderWidth

                            ThemedText {
                                id: capText

                                anchors.centerIn: parent
                                text: modelData.isKey ? modelData.text : ""
                                color: isSuperCap ? Theme.accent : Theme.fg
                                customSize: Constants.sizeXs + 1
                                font.bold: true
                            }
                        }
                    }

                    ThemedText {
                        id: sepText

                        visible: !modelData.isKey
                        text: !modelData.isKey ? modelData.text : ""
                        color: Theme.muted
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
            opacity: rowHover.hovered || root.modified || root.disabled ? 1.0 : 0.55

            Behavior on opacity { NumberAnimation { duration: Constants.animFast } }

            SvgIconButton {
                icon: "tune"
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
                icon: root.disabled ? "eye" : "eye-off"
                iconSize: Constants.sizeSm
                padding: Constants.size2Xs
                flat: true
                iconColor: root.disabled ? Chrome.attention : Theme.muted
                hoverColor: root.disabled ? Theme.accent : Chrome.attention
                onClicked: root.toggleDisabledRequested(root.bindData)

                ThemedTooltip {
                    visible: parent.hovered
                    text: root.disabled ? "Enable shortcut" : "Disable shortcut"
                }
            }

            SvgIconButton {
                visible: !root.custom && root.modified
                icon: "refresh-cw"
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
                icon: "trash"
                iconSize: Constants.sizeSm
                padding: Constants.size2Xs
                flat: true
                iconColor: Theme.muted
                hoverColor: Chrome.attention
                onClicked: root.deleteRequested(root.bindData)

                ThemedTooltip {
                    visible: parent.hovered
                    text: "Delete shortcut"
                }
            }
        }
    }
}
