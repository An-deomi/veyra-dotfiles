import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets
import qs.Core
import qs.Core.Services

FocusScope {
    id: root

    property int customSize: Constants.sizeSm
    property alias text: searchInput.text
    property string placeholderText: "Search..."
    property int preferredHeight: Constants.size4Xl
    property bool showClearButton: true
    property bool autoFocus: true
    property alias textField: searchInput
    property color backgroundColor: Tokens.surface1
    property int backgroundRadius: Tokens.radiusMd
    property string searchIcon: "pixel-search"
    property bool crispIcon: true

    signal searchRequested(string text)
    signal accepted()

    Keys.forwardTo: [searchInput]
    Layout.fillWidth: true
    Layout.preferredHeight: preferredHeight

    Item {
        id: bgRect

        anchors.fill: parent

        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: Tokens.outlineWidth
            radius: Math.max(0, root.backgroundRadius - Tokens.outlineWidth)
            color: searchInput.activeFocus ? Tokens.surface0 : root.backgroundColor

            // Subtle inner top shadow clipped to rounded interior corners
            Rectangle {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 3
                color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.34 : 0.13)
            }

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.backgroundRadius
            color: "transparent"
            border.width: Tokens.outlineWidth
            border.color: searchInput.activeFocus
                ? Tokens.outlineActive
                : (searchInput.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

            Behavior on border.color {
                ColorAnimation { duration: Constants.animFast }
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Constants.sizeLg
        anchors.rightMargin: Constants.sizeLg

        SvgIcon {
            icon: root.searchIcon
            crisp: root.crispIcon
            iconColor: searchInput.activeFocus ? Tokens.accent : Tokens.textMuted
            iconSize: Constants.sizeLg
            flat: true
        }

        VeyraTextField {
            id: searchInput

            focus: root.autoFocus
            Layout.fillWidth: true
            placeholderText: root.placeholderText
            placeholderTextColor: Theme.muted
            font.family: Constants.fontFamily
            font.pixelSize: Math.round(((Window.window && Window.window.title === "Veyra Settings") ? Math.max(12, root.customSize + 1) : root.customSize) * SettingsService.fontScale)
            color: Theme.fg
            selectByMouse: true
            background: null
            onTextChanged: root.searchRequested(text)
            onAccepted: root.accepted()
        }

        SvgIconButton {
            id: clearButton

            visible: root.showClearButton && searchInput.text !== ""
            icon: "pixel-close"
            crisp: true
            iconColor: Tokens.textMuted
            hoverColor: Tokens.accent
            iconSize: Constants.sizeMd
            flat: true
            onClicked: {
                searchInput.text = "";
                searchInput.forceActiveFocus();
            }
        }

    }

}
