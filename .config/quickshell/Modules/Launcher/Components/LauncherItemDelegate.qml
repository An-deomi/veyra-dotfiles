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
    property bool isExpanded: false
    property bool isPinned: false
    property int currentActionIndex: -1
    readonly property bool hasActions: modelData.actions && modelData.actions.length > 0
    readonly property int actionCount: modelData.actions ? modelData.actions.length : 0

    signal toggleExpanded()
    signal launchRequested(string exec, bool inTerminal, string appId)
    signal pinToggleRequested(string appId)

    onIsExpandedChanged: {
        if (!isExpanded)
            currentActionIndex = -1;

    }
    width: ListView.view ? ListView.view.width : 400
    height: 46 + (isExpanded ? actionsColumn.implicitHeight + Constants.sizeXs : 0)
    z: 2
    clip: true

    Item {
        id: mainContent

        width: parent.width
        height: 46

        Rectangle {
            x: 0
            y: Tokens.buttonShadowOffset
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
            visible: hoverHandler.hovered && !isCurrent
        }

        Rectangle {
            x: 0
            y: cardMouseArea.pressed ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.surface1
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong
            visible: hoverHandler.hovered && !isCurrent

            Behavior on y {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }
        }

        RowLayout {
            readonly property int _rowPressShift: (hoverHandler.hovered && !isCurrent && cardMouseArea.pressed) ? Tokens.pressShiftY : 0

            anchors.fill: parent
            anchors.leftMargin: Constants.sizeLg
            anchors.rightMargin: Constants.size4Xl + Constants.sizeXl
            anchors.topMargin: _rowPressShift
            anchors.bottomMargin: Tokens.buttonShadowOffset - _rowPressShift
            spacing: Constants.sizeLg

            Behavior on anchors.topMargin {
                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
            }

            Behavior on anchors.bottomMargin {
                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
            }

            Item {
                Layout.preferredWidth: Constants.size2Xl
                Layout.preferredHeight: Constants.size2Xl

                Image {
                    id: appIcon

                    anchors.fill: parent
                    sourceSize: Qt.size(64, 64)
                    source: {
                        if (!modelData.icon)
                            return "";

                        let path = modelData.icon;
                        let home = Quickshell.env("HOME");
                        if (path.startsWith("$HOME"))
                            path = home + path.substring(5);
                        else if (path.startsWith("~"))
                            path = home + path.substring(1);
                        if (path.startsWith("/") || path.startsWith("file://"))
                            return path.startsWith("file://") ? path : "file://" + path;

                        return Quickshell.iconPath(path, true);
                    }
                    fillMode: Image.PreserveAspectFit
                    visible: status === Image.Ready
                }

                SvgIcon {
                    anchors.fill: parent
                    icon: "pixel-rocket"
                    iconSize: Constants.size2Xl
                    flat: true
                    iconColor: isCurrent ? Theme.accent : Theme.muted
                    visible: !appIcon.visible
                }

            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 1

                ThemedText {
                    text: modelData.name
                    color: isCurrent ? Theme.accent : Theme.fg
                    font.bold: isCurrent
                    customSize: Constants.sizeMd
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    scale: isCurrent ? 1.02 : 1
                    transformOrigin: Item.Left

                    Behavior on color {
                        ColorAnimation {
                            duration: Constants.animNormal
                        }

                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Constants.animNormal
                            easing.type: Easing.OutQuint
                        }

                    }

                }

                ThemedText {
                    readonly property string subtitleText: (modelData.genericName && modelData.genericName !== modelData.name) ? modelData.genericName : (modelData.comment || "")

                    text: subtitleText
                    customSize: 10
                    color: Theme.muted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    visible: subtitleText !== "" && (isCurrent || hoverHandler.hovered)
                }

            }

        }

        HoverHandler {
            id: hoverHandler
        }

        MouseArea {
            id: cardMouseArea

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) {
                    appContextMenu.popup(mainContent, mouse.x, mouse.y);
                } else {
                    delegateRoot.launchRequested(delegateRoot.modelData.exec, delegateRoot.modelData.terminal, delegateRoot.modelData.id);
                }
            }
        }

        SvgIconButton {
            id: pinButton
            icon: delegateRoot.isPinned ? "pixel-star-filled" : "pixel-star"
            crisp: true
            iconSize: Constants.sizeMd
            padding: Constants.size2Xs
            flat: true
            iconColor: delegateRoot.isPinned ? Tokens.accent : Tokens.textMuted
            hoverColor: Tokens.accent
            opacity: (delegateRoot.isPinned || delegateRoot.isCurrent || hoverHandler.hovered) ? 1.0 : 0.35
            anchors.right: parent.right
            anchors.rightMargin: delegateRoot.hasActions ? Constants.size4Xl : Constants.sizeXs
            anchors.verticalCenter: mainContent.verticalCenter
            anchors.verticalCenterOffset: -Math.floor(Tokens.buttonShadowOffset / 2) + ((hoverHandler.hovered && !isCurrent && cardMouseArea.pressed) ? Tokens.pressShiftY : 0)
            z: 5
            onClicked: delegateRoot.pinToggleRequested(modelData.id)

            Behavior on anchors.verticalCenterOffset {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animFast
                }
            }
        }

        SvgIconButton {
            icon: "pixel-chevron-right"
            crisp: true
            iconSize: Constants.sizeMd
            visible: delegateRoot.hasActions
            iconColor: delegateRoot.isExpanded ? Tokens.textPrimary : Tokens.textMuted
            anchors.right: parent.right
            anchors.rightMargin: Constants.sizeXs
            anchors.verticalCenter: mainContent.verticalCenter
            anchors.verticalCenterOffset: -Math.floor(Tokens.buttonShadowOffset / 2) + ((hoverHandler.hovered && !isCurrent && cardMouseArea.pressed) ? Tokens.pressShiftY : 0)
            rotation: delegateRoot.isExpanded ? 90 : 0
            flat: true
            onClicked: {
                delegateRoot.toggleExpanded();
            }

            Behavior on anchors.verticalCenterOffset {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on rotation {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutQuint
                }

            }

        }

    }

    Item {
        id: connectorLines

        y: 44 + Constants.sizeXs / 2
        width: parent.width
        height: actionsColumn.implicitHeight
        visible: delegateRoot.isExpanded

        Rectangle {
            x: Constants.sizeLg + 11
            y: -Constants.sizeXs / 2
            width: Constants.size3Xs
            height: parent.height - 12
            color: Tokens.outlineSubtle
            radius: width / 2
        }

        Repeater {
            model: modelData.actions || []

            Rectangle {
                x: Constants.sizeLg + 11
                y: index * (34 + actionsColumn.spacing) + 16
                width: Constants.sizeLg
                height: Constants.size3Xs
                color: Tokens.outlineSubtle
                radius: height / 2
            }

        }

    }

    ColumnLayout {
        id: actionsColumn

        y: 44 + Constants.sizeXs / 2
        width: parent.width
        spacing: Constants.size2Xs
        visible: delegateRoot.isExpanded

        Repeater {
            model: modelData.actions || []

            delegate: Rectangle {
                readonly property bool actionHighlighted: (delegateRoot.isExpanded && delegateRoot.currentActionIndex === index) || actionMouseArea.containsMouse

                Layout.fillWidth: true
                Layout.preferredHeight: 34
                Layout.leftMargin: Constants.size4Xl
                color: actionHighlighted ? Tokens.surfaceAccentWarm : "transparent"
                border.width: actionHighlighted ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive
                radius: Tokens.radiusSm

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Constants.sizeMd
                    anchors.rightMargin: Constants.sizeLg
                    spacing: Constants.sizeXs

                    Item {
                        Layout.preferredWidth: Constants.sizeXs
                        Layout.preferredHeight: Constants.sizeXs
                        Layout.alignment: Qt.AlignVCenter

                        Rectangle {
                            anchors.centerIn: parent
                            width: 6
                            height: 6
                            radius: width / 2
                            color: ((delegateRoot.isExpanded && delegateRoot.currentActionIndex === index) || actionMouseArea.containsMouse) ? Tokens.accent : Tokens.textMuted
                            scale: ((delegateRoot.isExpanded && delegateRoot.currentActionIndex === index) || actionMouseArea.containsMouse) ? 1.5 : 1

                            Behavior on color {
                                ColorAnimation {
                                    duration: Constants.animFast
                                }

                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: Constants.animFast
                                    easing.type: Easing.OutBack
                                }

                            }

                        }

                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: modelData.name
                        color: ((delegateRoot.isExpanded && delegateRoot.currentActionIndex === index) || actionMouseArea.containsMouse) ? Tokens.accent : Tokens.textPrimary
                        customSize: Constants.sizeMd
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color {
                            ColorAnimation {
                                duration: Constants.animFast
                            }

                        }

                    }

                }

                MouseArea {
                    id: actionMouseArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: delegateRoot.launchRequested(modelData.exec, false, delegateRoot.modelData.id)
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

            onTriggered: delegateRoot.launchRequested(delegateRoot.modelData.exec, delegateRoot.modelData.terminal, delegateRoot.modelData.id)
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

            onTriggered: delegateRoot.launchRequested(delegateRoot.modelData.exec, true, delegateRoot.modelData.id)
        }

        MenuSeparator {
            contentItem: Rectangle {
                implicitHeight: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }
        }

        MenuItem {
            id: pinMenuItem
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

            onTriggered: delegateRoot.pinToggleRequested(delegateRoot.modelData.id)
        }

        MenuSeparator {
            visible: delegateRoot.hasActions
            contentItem: Rectangle {
                implicitHeight: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }
        }

        Repeater {
            model: delegateRoot.modelData.actions || []

            delegate: MenuItem {
                text: modelData.name
                onTriggered: delegateRoot.launchRequested(modelData.exec, false, delegateRoot.modelData.id)
            }
        }
    }

    Behavior on height {
        NumberAnimation {
            duration: Constants.animNormal
            easing.type: Easing.OutQuint
        }

    }

}
