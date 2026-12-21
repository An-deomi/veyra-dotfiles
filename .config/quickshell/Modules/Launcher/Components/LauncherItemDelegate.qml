import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components

Item {
    id: delegateRoot

    property var modelData
    property bool isCurrent: false
    property bool isPinned: false
    readonly property bool hasActions: Boolean(modelData && modelData.actions && modelData.actions.length > 0)
    readonly property bool isSpecialRow: Boolean(modelData && modelData.id && String(modelData.id).startsWith("__"))
    readonly property bool isCartridge: Boolean(modelData && modelData.isCartridge)
    readonly property bool isVibe: Boolean(modelData && modelData.isVibe)
    readonly property string subtitleText: {
        if (!modelData)
            return "";
        if (modelData.genericName && modelData.genericName !== modelData.name)
            return modelData.genericName;
        return modelData.comment || "";
    }

    signal selected()
    signal launchRequested(string exec, bool inTerminal, string appId)
    signal pinToggleRequested(string appId)

    width: GridView.view ? GridView.view.cellWidth : 310
    height: GridView.view ? GridView.view.cellHeight : 55

    Item {
        id: tileWrapper

        anchors.fill: parent
        anchors.leftMargin: 3
        anchors.rightMargin: 3
        anchors.topMargin: 2
        anchors.bottomMargin: 4

        Rectangle {
            x: 0
            y: Tokens.buttonShadowOffset
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
            visible: delegateRoot.isCurrent || hoverHandler.hovered
        }

        Rectangle {
            id: tileFace

            x: 0
            y: (tileMouseArea.pressed && hoverHandler.hovered) ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: delegateRoot.isCurrent
                ? Tokens.surfaceAccentWarm
                : (hoverHandler.hovered ? Tokens.surface2 : Tokens.surface0)
            border.width: (delegateRoot.isCurrent || hoverHandler.hovered) ? Tokens.outlineWidth : 1
            border.color: delegateRoot.isCurrent
                ? Tokens.outlineActive
                : (hoverHandler.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

            Behavior on y {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            Behavior on border.color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            Rectangle {
                visible: delegateRoot.isCurrent
                width: 3
                height: 22
                radius: Tokens.pixelMode ? 0 : 2
                anchors.left: parent.left
                anchors.leftMargin: 5
                anchors.verticalCenter: parent.verticalCenter
                color: Tokens.accent
            }

            HoverHandler {
                id: hoverHandler
            }

            MouseArea {
                id: tileMouseArea

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: function(mouse) {
                    delegateRoot.selected();
                    if (mouse.button === Qt.RightButton)
                        appContextMenu.popup(tileFace, mouse.x, mouse.y);
                    else if (delegateRoot.modelData)
                        delegateRoot.launchRequested(delegateRoot.modelData.exec, delegateRoot.modelData.terminal, delegateRoot.modelData.id);
                }
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: delegateRoot.isCurrent ? 12 : 8
                anchors.rightMargin: 6
                spacing: 8

                Rectangle {
                    Layout.preferredWidth: delegateRoot.isCartridge ? 44 : 32
                    Layout.preferredHeight: delegateRoot.isCartridge ? 56 : 32
                    Layout.alignment: Qt.AlignVCenter
                    radius: Tokens.radiusSm
                    color: delegateRoot.isCurrent ? Tokens.surface0 : Tokens.surface1
                    border.width: (delegateRoot.isCartridge || delegateRoot.isVibe) ? Tokens.outlineWidth : 1
                    border.color: delegateRoot.isCurrent ? Tokens.outlineActive : Tokens.outlineSubtle
                    clip: true

                    // 3-band palette preview swatch for Vibe Cartridges
                    Column {
                        anchors.fill: parent
                        anchors.margins: 2
                        visible: delegateRoot.isVibe && delegateRoot.modelData && delegateRoot.modelData.vibeData

                        Rectangle {
                            width: parent.width
                            height: Math.floor(parent.height / 3)
                            color: (delegateRoot.modelData && delegateRoot.modelData.vibeData && delegateRoot.modelData.vibeData.bg) ? delegateRoot.modelData.vibeData.bg : Tokens.surface0
                        }
                        Rectangle {
                            width: parent.width
                            height: Math.floor(parent.height / 3)
                            color: (delegateRoot.modelData && delegateRoot.modelData.vibeData && delegateRoot.modelData.vibeData.accent) ? delegateRoot.modelData.vibeData.accent : Tokens.accent
                        }
                        Rectangle {
                            width: parent.width
                            height: parent.height - 2 * Math.floor(parent.height / 3)
                            color: (delegateRoot.modelData && delegateRoot.modelData.vibeData && delegateRoot.modelData.vibeData.accentComplementary) ? delegateRoot.modelData.vibeData.accentComplementary : Tokens.accentComplementary
                        }
                    }

                    Image {
                        id: appIcon

                        width: delegateRoot.isCartridge ? parent.width : 24
                        height: delegateRoot.isCartridge ? parent.height : 24
                        anchors.centerIn: parent
                        sourceSize: delegateRoot.isCartridge ? Qt.size(96, 128) : Qt.size(48, 48)
                        source: {
                            if (delegateRoot.isVibe || !delegateRoot.modelData || !delegateRoot.modelData.icon)
                                return "";

                            let path = delegateRoot.modelData.icon;
                            const home = Quickshell.env("HOME");
                            if (path.startsWith("$HOME"))
                                path = home + path.substring(5);
                            else if (path.startsWith("~"))
                                path = home + path.substring(1);
                            if (path.startsWith("file://") || path.startsWith("https://") || path.startsWith("http://"))
                                return path;
                            if (path.startsWith("/"))
                                return "file://" + path;

                            return Quickshell.iconPath(path, true);
                        }
                        fillMode: delegateRoot.isCartridge ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                        asynchronous: true
                        visible: !delegateRoot.isVibe && status === Image.Ready
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: delegateRoot.isCartridge ? "pixel-gamepad" : "pixel-rocket"
                        crisp: true
                        iconSize: delegateRoot.isCartridge ? 22 : 18
                        flat: true
                        iconColor: delegateRoot.isCurrent ? Theme.accent : Theme.muted
                        visible: !delegateRoot.isVibe && !appIcon.visible
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1

                    ThemedText {
                        Layout.fillWidth: true
                        text: delegateRoot.modelData ? (delegateRoot.modelData.name || "") : ""
                        color: delegateRoot.isCurrent ? Theme.accent : Tokens.textPrimary
                        font.bold: delegateRoot.isCurrent
                        customSize: Constants.sizeSm + 1
                        elide: Text.ElideRight

                        Behavior on color {
                            ColorAnimation {
                                duration: Constants.animNormal
                            }
                        }
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: delegateRoot.subtitleText
                        customSize: 10
                        color: Tokens.textMuted
                        elide: Text.ElideRight
                        visible: !delegateRoot.isCartridge && delegateRoot.subtitleText !== ""
                    }

                    Rectangle {
                        visible: delegateRoot.isCartridge && delegateRoot.modelData && Boolean(delegateRoot.modelData.sourceBadge)
                        Layout.preferredWidth: sourceBadgeText.implicitWidth + 10
                        Layout.preferredHeight: 16
                        radius: Tokens.radiusXs
                        color: Tokens.surfaceAccentWarm
                        border.width: 1
                        border.color: Theme.accent

                        ThemedText {
                            id: sourceBadgeText

                            anchors.centerIn: parent
                            text: (delegateRoot.modelData && delegateRoot.modelData.sourceBadge) ? String(delegateRoot.modelData.sourceBadge) : ""
                            customSize: 8
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Theme.accent
                        }
                    }
                }

                Row {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2
                    z: 5

                    SvgIconButton {
                        id: pinButton

                        visible: !delegateRoot.isSpecialRow
                        icon: delegateRoot.isPinned ? "pixel-star-filled" : "pixel-star"
                        crisp: true
                        iconSize: Constants.sizeSm + 1
                        padding: Constants.size2Xs
                        flat: true
                        iconColor: delegateRoot.isPinned ? Tokens.accent : Tokens.textMuted
                        hoverColor: Tokens.accent
                        opacity: (delegateRoot.isPinned || delegateRoot.isCurrent || hoverHandler.hovered) ? 1.0 : 0.3
                        onClicked: {
                            if (delegateRoot.modelData)
                                delegateRoot.pinToggleRequested(delegateRoot.modelData.id);
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: Constants.animFast
                            }
                        }
                    }

                    SvgIconButton {
                        id: actionsButton

                        visible: delegateRoot.hasActions
                        icon: "pixel-chevron-right"
                        crisp: true
                        iconSize: Constants.sizeSm + 1
                        padding: Constants.size2Xs
                        flat: true
                        iconColor: (delegateRoot.isCurrent || hoverHandler.hovered) ? Tokens.textPrimary : Tokens.textMuted
                        hoverColor: Tokens.accent
                        onClicked: {
                            delegateRoot.selected();
                            appContextMenu.popup(tileFace, tileFace.width - 236, tileFace.height);
                        }
                    }
                }
            }
        }
    }

    Menu {
        id: appContextMenu

        width: 236
        leftPadding: Constants.sizeXs
        topPadding: Constants.sizeXs
        rightPadding: Constants.sizeXs + Tokens.cardShadowOffset
        bottomPadding: Constants.sizeXs + Tokens.cardShadowOffset
        modal: false
        focus: true

        delegate: MenuItem {
            id: contextMenuItem

            implicitWidth: 220
            implicitHeight: 34
            hoverEnabled: true

            contentItem: Text {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeMd
                anchors.rightMargin: Constants.sizeMd
                text: contextMenuItem.text
                color: !contextMenuItem.enabled ? Tokens.textMuted
                     : (contextMenuItem.hovered || contextMenuItem.highlighted
                        ? Tokens.accent : Tokens.textPrimary)
                font.family: Constants.fontFamily
                font.pixelSize: 13
                font.bold: contextMenuItem.hovered || contextMenuItem.highlighted
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: contextMenuItem.down ? Tokens.surfaceAccentStrong
                     : (contextMenuItem.hovered || contextMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: contextMenuItem.hovered || contextMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }
        }

        background: Item {
            Rectangle {
                x: Tokens.cardShadowOffset
                y: Tokens.cardShadowOffset
                width: Math.max(0, parent.width - Tokens.cardShadowOffset)
                height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: Tokens.cardShadowOffset
                anchors.bottomMargin: Tokens.cardShadowOffset
                color: Tokens.surface0
                radius: Tokens.radiusMd
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive
            }
        }

        MenuItem {
            id: launchMenuItem

            hoverEnabled: true
            implicitHeight: 34
            text: "Launch"

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm
                anchors.rightMargin: Constants.sizeSm
                spacing: Constants.sizeXs

                SvgIcon {
                    icon: "pixel-rocket"
                    crisp: true
                    iconSize: 14
                    flat: true
                    iconColor: (launchMenuItem.hovered || launchMenuItem.highlighted) ? Tokens.accent : Tokens.textMuted
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: launchMenuItem.text
                    customSize: Constants.sizeSm
                    font.bold: launchMenuItem.hovered || launchMenuItem.highlighted
                    color: !launchMenuItem.enabled ? Tokens.textMuted
                         : (launchMenuItem.hovered || launchMenuItem.highlighted ? Tokens.accent : Tokens.textPrimary)
                    elide: Text.ElideRight
                }
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: launchMenuItem.down ? Tokens.surfaceAccentStrong
                     : (launchMenuItem.hovered || launchMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: launchMenuItem.hovered || launchMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }

            onTriggered: {
                if (delegateRoot.modelData)
                    delegateRoot.launchRequested(delegateRoot.modelData.exec, delegateRoot.modelData.terminal, delegateRoot.modelData.id);
            }
        }

        MenuItem {
            id: terminalMenuItem

            hoverEnabled: true
            implicitHeight: 34
            text: "Launch in Terminal"

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm
                anchors.rightMargin: Constants.sizeSm
                spacing: Constants.sizeXs

                SvgIcon {
                    icon: "pixel-terminal"
                    crisp: true
                    iconSize: 14
                    flat: true
                    iconColor: (terminalMenuItem.hovered || terminalMenuItem.highlighted) ? Tokens.accent : Tokens.textMuted
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: terminalMenuItem.text
                    customSize: Constants.sizeSm
                    font.bold: terminalMenuItem.hovered || terminalMenuItem.highlighted
                    color: !terminalMenuItem.enabled ? Tokens.textMuted
                         : (terminalMenuItem.hovered || terminalMenuItem.highlighted ? Tokens.accent : Tokens.textPrimary)
                    elide: Text.ElideRight
                }
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: terminalMenuItem.down ? Tokens.surfaceAccentStrong
                     : (terminalMenuItem.hovered || terminalMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: terminalMenuItem.hovered || terminalMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }

            onTriggered: {
                if (delegateRoot.modelData)
                    delegateRoot.launchRequested(delegateRoot.modelData.exec, true, delegateRoot.modelData.id);
            }
        }

        MenuSeparator {
            visible: !delegateRoot.isSpecialRow
            height: visible ? implicitHeight : 0

            contentItem: Rectangle {
                implicitHeight: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }
        }

        MenuItem {
            id: pinMenuItem

            visible: !delegateRoot.isSpecialRow
            height: visible ? implicitHeight : 0
            hoverEnabled: true
            implicitHeight: 34
            text: delegateRoot.isPinned ? "Unpin from Favorites" : "Pin to Favorites"

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeSm
                anchors.rightMargin: Constants.sizeSm
                spacing: Constants.sizeXs

                SvgIcon {
                    icon: delegateRoot.isPinned ? "pixel-star-filled" : "pixel-star"
                    crisp: true
                    iconSize: 14
                    flat: true
                    iconColor: delegateRoot.isPinned || pinMenuItem.hovered || pinMenuItem.highlighted ? Tokens.accent : Tokens.textMuted
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: pinMenuItem.text
                    customSize: Constants.sizeSm
                    font.bold: pinMenuItem.hovered || pinMenuItem.highlighted
                    color: !pinMenuItem.enabled ? Tokens.textMuted
                         : (pinMenuItem.hovered || pinMenuItem.highlighted ? Tokens.accent : Tokens.textPrimary)
                    elide: Text.ElideRight
                }
            }

            background: Rectangle {
                radius: Tokens.radiusSm
                color: pinMenuItem.down ? Tokens.surfaceAccentStrong
                     : (pinMenuItem.hovered || pinMenuItem.highlighted
                        ? Tokens.surfaceAccentWarm : Tokens.surface1)
                border.width: pinMenuItem.hovered || pinMenuItem.highlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
            }

            onTriggered: {
                if (delegateRoot.modelData)
                    delegateRoot.pinToggleRequested(delegateRoot.modelData.id);
            }
        }

        MenuSeparator {
            visible: delegateRoot.hasActions
            height: visible ? implicitHeight : 0

            contentItem: Rectangle {
                implicitHeight: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }
        }

        Repeater {
            model: (delegateRoot.modelData && delegateRoot.modelData.actions) ? delegateRoot.modelData.actions : []

            delegate: MenuItem {
                text: modelData.name
                onTriggered: {
                    if (delegateRoot.modelData)
                        delegateRoot.launchRequested(modelData.exec, false, delegateRoot.modelData.id);
                }
            }
        }
    }
}
