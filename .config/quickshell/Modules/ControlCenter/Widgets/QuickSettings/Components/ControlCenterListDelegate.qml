import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    property string titleText: ""
    property string subtitleText: ""
    property string iconName: ""
    property string badgeText: ""
    property bool locked: false
    property bool isActive: false
    property bool canForget: false
    property bool wifiStyle: false
    property bool isConnecting: false
    property bool bentoTile: false
    property bool highlighted: false
    property string connectLabel: "Connect"
    property string disconnectLabel: "Disconnect"

    signal clicked()
    signal actionClicked()
    signal disconnectClicked()
    signal forgetClicked()

    Layout.fillWidth: true
    implicitWidth: root.bentoTile ? 240 : 280
    implicitHeight: root.bentoTile ? 84 : 65

    HoverHandler {
        id: rowHover
    }

    MouseArea {
        id: tileMouse

        z: 0
        visible: root.bentoTile
        anchors.fill: parent
        enabled: root.bentoTile && !root.isConnecting
        cursorShape: root.isConnecting ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: {
            if (root.isActive)
                root.disconnectClicked();
            else
                root.clicked();
        }
    }

    Rectangle {
        x: 0
        y: 3
        width: parent.width
        height: Math.max(0, parent.height - 3)
        radius: cardFace.radius
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: cardFace

        z: 1
        x: 0
        y: (root.bentoTile && tileMouse.pressed && !root.isConnecting) ? Tokens.pressShiftY : 0
        width: parent.width
        height: Math.max(0, parent.height - 3)
        radius: root.bentoTile ? Tokens.radiusMd : Tokens.radiusLg
        color: (root.isActive || root.highlighted)
            ? Tokens.surfaceAccentWarm
            : (rowHover.hovered ? Tokens.surface2 : Tokens.surface1)
        border.width: Tokens.outlineWidth
        border.color: (root.isActive || root.highlighted)
            ? Tokens.outlineActive
            : (rowHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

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

        RowLayout {
            visible: !root.bentoTile
            anchors.fill: parent
            anchors.leftMargin: Constants.sizeSm + 2
            anchors.rightMargin: Constants.sizeSm + 2
            spacing: Constants.sizeSm

            Rectangle {
                width: 38
                height: 38
                radius: Tokens.radiusMd
                color: root.isActive ? Tokens.accent : Tokens.surface2
                border.width: Tokens.outlineWidth
                border.color: root.isActive ? Tokens.outlineContrast : Tokens.outlineSubtle
                Layout.alignment: Qt.AlignVCenter

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.iconName
                    iconColor: root.isActive ? Tokens.surface0 : Tokens.textPrimary
                    iconSize: 18
                    flat: true
                    visible: !root.isConnecting
                }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "pixel-refresh"
                    iconColor: root.isActive ? Tokens.surface0 : Tokens.accent
                    iconSize: 18
                    flat: true
                    visible: root.isConnecting

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: Constants.animExpressive * 2
                        loops: Animation.Infinite
                        running: root.isConnecting
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    ThemedText {
                        text: root.titleText
                        color: Tokens.textPrimary
                        font.bold: root.isActive
                        customSize: Constants.sizeSm + 1
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    SvgIcon {
                        visible: root.locked
                        icon: "pixel-lock"
                        iconSize: 11
                        flat: true
                        iconColor: Tokens.textMuted
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Rectangle {
                        visible: root.badgeText !== ""
                        implicitWidth: badgeLbl.implicitWidth + Constants.sizeXs * 2 + 2
                        implicitHeight: 18
                        radius: Tokens.radiusPill
                        color: root.isActive ? Tokens.surfaceAccentStrong : Tokens.surface2
                        border.width: 1
                        border.color: root.isActive ? Tokens.outlineActive : Tokens.outlineSubtle
                        Layout.alignment: Qt.AlignVCenter

                        ThemedText {
                            id: badgeLbl
                            anchors.centerIn: parent
                            text: root.badgeText
                            customSize: Constants.sizeXs
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: root.isActive ? Tokens.accent : Tokens.textMuted
                        }
                    }
                }

                ThemedText {
                    visible: root.subtitleText !== ""
                    text: root.subtitleText
                    color: root.isActive ? Tokens.accent : Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }

            Item {
                id: forgetBtn

                visible: root.canForget
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: 32
                implicitHeight: 34

                HoverHandler {
                    id: forgetHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    id: forgetTap
                    onTapped: root.forgetClicked()
                }

                Rectangle {
                    visible: forgetHover.hovered
                    x: 0
                    y: 2
                    width: parent.width
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: forgetTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: forgetHover.hovered ? Tokens.dangerTint : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: forgetHover.hovered ? Tokens.danger : Tokens.outlineSubtle

                    Behavior on y {
                        NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: Constants.animFast
                        }
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "pixel-trash"
                        iconColor: forgetHover.hovered ? Tokens.danger : Tokens.textMuted
                        iconSize: 14
                        flat: true
                    }
                }
            }

            Item {
                id: actionBtn

                Layout.alignment: Qt.AlignVCenter
                implicitWidth: btnText.implicitWidth + Constants.sizeMd * 2
                implicitHeight: 34

                HoverHandler {
                    id: btnHover
                    cursorShape: root.isConnecting ? Qt.ArrowCursor : Qt.PointingHandCursor
                }

                TapHandler {
                    id: btnTap
                    enabled: !root.isConnecting
                    onTapped: {
                        if (root.isActive)
                            root.disconnectClicked();
                        else
                            root.clicked();
                    }
                }

                Rectangle {
                    visible: !root.isConnecting
                    x: 0
                    y: 2
                    width: parent.width
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: (btnTap.pressed && !root.isConnecting) ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: {
                        if (root.isConnecting)
                            return Tokens.surfaceAccentWarm;
                        if (root.isActive)
                            return btnHover.hovered ? Tokens.surfaceDangerStrong : Tokens.dangerTint;
                        return btnHover.hovered ? Qt.darker(Tokens.accent, 1.08) : Tokens.accent;
                    }
                    border.width: Tokens.outlineWidth
                    border.color: {
                        if (root.isConnecting)
                            return Tokens.outlineActive;
                        if (root.isActive)
                            return Tokens.danger;
                        return Tokens.outlineContrast;
                    }

                    Behavior on y {
                        NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: Constants.animFast
                        }
                    }

                    ThemedText {
                        id: btnText
                        text: root.isConnecting
                            ? "Working…"
                            : (root.isActive ? root.disconnectLabel : root.connectLabel)
                        color: root.isConnecting
                            ? Tokens.accent
                            : (root.isActive ? Tokens.danger : Tokens.surface0)
                        customSize: Constants.sizeXs + 1
                        font.bold: true
                        anchors.centerIn: parent
                    }
                }
            }
        }

        ColumnLayout {
            visible: root.bentoTile
            anchors.fill: parent
            anchors.margins: 9
            spacing: 6

            // Top row: compact 32x32 icon badge + stacked title & subtitle
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 8

                Rectangle {
                    width: 32
                    height: 32
                    radius: Tokens.radiusSm
                    color: root.isActive ? Tokens.accent : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: root.isActive ? Tokens.outlineContrast : Tokens.outlineSubtle
                    Layout.alignment: Qt.AlignVCenter

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.iconName
                        crisp: true
                        iconColor: root.isActive ? Tokens.surface0 : Tokens.textPrimary
                        iconSize: 16
                        flat: true
                        visible: !root.isConnecting
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "pixel-refresh"
                        crisp: true
                        iconColor: root.isActive ? Tokens.surface0 : Tokens.accent
                        iconSize: 16
                        flat: true
                        visible: root.isConnecting

                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: Constants.animExpressive * 2
                            loops: Animation.Infinite
                            running: root.bentoTile && root.isConnecting
                        }
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: Constants.animFast
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        spacing: 4

                        ThemedText {
                            text: root.titleText
                            color: Tokens.textPrimary
                            font.bold: root.isActive || root.highlighted
                            customSize: Constants.sizeSm
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        SvgIcon {
                            visible: root.locked
                            icon: "pixel-lock"
                            crisp: true
                            iconSize: 11
                            flat: true
                            iconColor: Tokens.textMuted
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }

                    ThemedText {
                        visible: root.subtitleText !== ""
                        text: root.subtitleText
                        color: root.isActive ? Tokens.accent : Tokens.textMuted
                        customSize: Constants.sizeXs + 1
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                }
            }

            // Bottom row: badge pill + Forget button + Action button
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                implicitHeight: 26
                spacing: 6

                Rectangle {
                    visible: root.badgeText !== ""
                    implicitWidth: bentoBadgeLbl.implicitWidth + Constants.sizeXs * 2
                    implicitHeight: 20
                    radius: Tokens.radiusPill
                    color: root.isActive ? Tokens.surfaceAccentStrong : Tokens.surface2
                    border.width: 1
                    border.color: root.isActive ? Tokens.outlineActive : Tokens.outlineSubtle
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: bentoBadgeLbl
                        anchors.centerIn: parent
                        text: root.badgeText
                        customSize: Constants.sizeXs
                        font.bold: true
                        font.features: ({ "tnum": 1 })
                        color: root.isActive ? Tokens.accent : Tokens.textMuted
                    }
                }

                Item {
                    Layout.fillWidth: true
                }

                Item {
                    visible: root.canForget
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 26
                    implicitHeight: 26

                    MouseArea {
                        id: bentoForgetMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.forgetClicked()
                    }

                    Rectangle {
                        visible: bentoForgetMouse.containsMouse
                        x: 0
                        y: 2
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: bentoForgetMouse.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: bentoForgetMouse.containsMouse ? Tokens.dangerTint : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: bentoForgetMouse.containsMouse ? Tokens.danger : Tokens.outlineSubtle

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

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "pixel-trash"
                            crisp: true
                            iconColor: bentoForgetMouse.containsMouse ? Tokens.danger : Tokens.textMuted
                            iconSize: 13
                            flat: true
                        }
                    }
                }

                Item {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: bentoBtnText.implicitWidth + 18
                    implicitHeight: 26

                    MouseArea {
                        id: bentoBtnMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.isConnecting
                        cursorShape: root.isConnecting ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: {
                            if (root.isActive)
                                root.disconnectClicked();
                            else
                                root.clicked();
                        }
                    }

                    Rectangle {
                        visible: !root.isConnecting
                        x: 0
                        y: 2
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: (bentoBtnMouse.pressed && !root.isConnecting) ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: {
                            if (root.isConnecting)
                                return Tokens.surfaceAccentWarm;
                            if (root.isActive)
                                return bentoBtnMouse.containsMouse ? Tokens.surfaceDangerStrong : Tokens.dangerTint;
                            return bentoBtnMouse.containsMouse ? Qt.darker(Tokens.accent, 1.08) : Tokens.accent;
                        }
                        border.width: Tokens.outlineWidth
                        border.color: {
                            if (root.isConnecting)
                                return Tokens.outlineActive;
                            if (root.isActive)
                                return Tokens.danger;
                            return Tokens.outlineContrast;
                        }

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

                        ThemedText {
                            id: bentoBtnText
                            text: root.isConnecting
                                ? "Working…"
                                : (root.isActive ? root.disconnectLabel : root.connectLabel)
                            color: root.isConnecting
                                ? Tokens.accent
                                : (root.isActive ? Tokens.danger : Tokens.surface0)
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            anchors.centerIn: parent
                        }
                    }
                }
            }
        }
    }
}
