import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Shared Veyra input primitive. Supports optional label, password visibility
// toggle, submit check button, and full background/sizing customization.
TextField {
    id: control

    property string label: ""
    property int customSize: 0
    property real cornerRadius: Tokens.radiusMd
    property bool isPassword: false
    property bool revealPassword: false
    property bool showSubmitHint: false
    property string _savedText: ""
    readonly property TextField textField: control
    readonly property bool _showCheck: showSubmitHint && activeFocus && text !== _savedText
    readonly property int _trailingCount: (isPassword ? 1 : 0) + (_showCheck ? 1 : 0)

    font.family: Tokens.fontFamily
    font.pixelSize: customSize > 0 ? Math.round(customSize * SettingsService.fontScale) : Tokens.fontBody
    color: Tokens.textPrimary
    placeholderTextColor: Tokens.textMuted
    selectionColor: Tokens.accent
    selectedTextColor: Theme.isDark ? Tokens.surface0 : Tokens.textPrimary
    selectByMouse: true
    verticalAlignment: TextInput.AlignVCenter
    echoMode: (isPassword && !revealPassword) ? TextInput.Password : TextInput.Normal

    topInset: label !== "" ? labelText.implicitHeight + Tokens.spaceXs : 0
    leftPadding: Tokens.spaceMd
    rightPadding: _trailingCount > 0
        ? (Tokens.spaceSm + _trailingCount * 28 + (_trailingCount - 1) * Tokens.space2Xs)
        : Tokens.spaceMd
    topPadding: topInset + Tokens.space2Xs
    bottomPadding: Tokens.space2Xs
    implicitHeight: topInset + 38

    onActiveFocusChanged: {
        if (activeFocus)
            _savedText = text;
    }
    onEditingFinished: {
        _savedText = text;
    }

    ThemedText {
        id: labelText

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        text: control.label
        font.weight: Font.DemiBold
        color: Tokens.textPrimary
        visible: control.label !== ""
        customSize: control.customSize > 0 ? control.customSize : Constants.sizeSm
        elide: Text.ElideRight
    }

    Row {
        id: trailingRow

        anchors.right: parent.right
        anchors.rightMargin: Tokens.spaceXs
        y: control.topInset + Math.round((control.height - control.topInset - height) / 2)
        spacing: Tokens.space2Xs
        visible: control._trailingCount > 0

        SvgIconButton {
            icon: control.revealPassword ? "eye-off" : "eye"
            iconColor: control.revealPassword ? Tokens.accent : Tokens.textMuted
            hoverColor: Tokens.accent
            flat: true
            iconSize: Constants.sizeMd
            padding: Tokens.space2Xs
            visible: control.isPassword
            onClicked: control.revealPassword = !control.revealPassword
        }

        SvgIconButton {
            icon: "check"
            iconColor: Tokens.accent
            hoverColor: Tokens.textPrimary
            flat: true
            iconSize: Constants.sizeMd
            padding: Tokens.space2Xs
            visible: control._showCheck
            onClicked: {
                control.focus = false;
                control.editingFinished();
            }
        }
    }

    background: Rectangle {
        radius: control.cornerRadius
        color: !control.enabled
            ? Qt.rgba(Tokens.surface2.r, Tokens.surface2.g, Tokens.surface2.b, 0.5)
            : (control.activeFocus ? Tokens.surface1 : Tokens.surface2)
        border.width: control.activeFocus ? Chrome.focusRingWidth : Chrome.borderWidth
        border.color: control.activeFocus
            ? Tokens.focusRing
            : (control.hovered ? Tokens.textMuted : Tokens.borderSubtle)

        Behavior on border.color {
            ColorAnimation { duration: Tokens.animFast }
        }

        Behavior on color {
            ColorAnimation { duration: Tokens.animFast }
        }
    }
}
