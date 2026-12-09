import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

FocusScope {
    id: root

    property int customSize: Constants.sizeSm
    property alias text: textInput.text
    property string label: ""
    property string placeholderText: ""
    property bool isPassword: false
    property bool revealPassword: false
    property bool showSubmitHint: true
    property alias textField: textInput
    property string _savedText: ""

    signal editingFinished()

    Layout.fillWidth: true
    implicitHeight: (label !== "" ? labelText.implicitHeight + Constants.sizeXs : 0) + inputRect.implicitHeight
    Layout.preferredHeight: implicitHeight

    ColumnLayout {
        anchors.fill: parent
        spacing: Constants.sizeXs

        ThemedText {
            id: labelText

            text: root.label
            font.weight: Font.DemiBold
            color: Theme.fg
            visible: root.label !== ""
            customSize: root.customSize
        }

        Rectangle {
            id: inputRect

            Layout.fillWidth: true
            implicitHeight: 38
            Layout.preferredHeight: implicitHeight
            color: textInput.activeFocus
                ? Qt.rgba(Theme.overlayBase.r, Theme.overlayBase.g, Theme.overlayBase.b, Theme.isDark ? 0.04 : 0.06)
                : Theme.bgTertiary
            radius: Chrome.radiusMd
            border.color: textInput.activeFocus ? Chrome.focusRingColor : (textInput.hovered ? Theme.muted : Chrome.borderColor)
            border.width: textInput.activeFocus ? Chrome.focusRingWidth : Chrome.borderWidth

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm + 2
                anchors.rightMargin: Constants.sizeSm
                spacing: Constants.sizeXs

                VeyraTextField {
                    id: textInput

                    focus: true
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.alignment: Qt.AlignVCenter
                    verticalAlignment: TextInput.AlignVCenter
                    padding: 0
                    placeholderText: root.placeholderText
                    placeholderTextColor: Theme.muted
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(root.customSize * SettingsService.fontScale)
                    color: Theme.fg
                    selectByMouse: true
                    echoMode: (root.isPassword && !root.revealPassword) ? TextInput.Password : TextInput.Normal
                    background: null
                    onActiveFocusChanged: {
                        if (activeFocus)
                            root._savedText = text;
                    }
                    onEditingFinished: {
                        root._savedText = text;
                        root.editingFinished();
                    }
                }

                SvgIconButton {
                    icon: root.revealPassword ? "eye-off" : "eye"
                    iconColor: root.revealPassword ? Theme.accent : Theme.muted
                    hoverColor: Theme.accent
                    flat: true
                    iconSize: Constants.sizeMd
                    padding: Constants.size2Xs
                    Layout.alignment: Qt.AlignVCenter
                    visible: root.isPassword
                    onClicked: root.revealPassword = !root.revealPassword
                }

                SvgIconButton {
                    icon: "check"
                    iconColor: Theme.accent
                    hoverColor: Theme.fg
                    flat: true
                    iconSize: Constants.sizeMd
                    padding: Constants.size2Xs
                    Layout.alignment: Qt.AlignVCenter
                    visible: root.showSubmitHint && textInput.activeFocus && textInput.text !== root._savedText
                    onClicked: {
                        textInput.focus = false;
                        root.editingFinished();
                    }
                }
            }

            Behavior on color {
                ColorAnimation { duration: Constants.animFast }
            }

            Behavior on border.color {
                ColorAnimation { duration: Constants.animFast }
            }
        }
    }
}
