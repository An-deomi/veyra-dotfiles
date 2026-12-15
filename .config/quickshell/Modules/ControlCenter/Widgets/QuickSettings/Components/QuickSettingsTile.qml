import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    property bool isActive: false
    property string icon: ""
    property string label: ""
    property string subtitle: ""
    property bool hasMenu: false
    property bool prominent: false

    // Neo-Cartoon layout & styling options
    property string tileStyle: "tile" // "hero" | "pill" | "tile"
    property bool crispIcon: false
    property string pillLabel: ""
    property string tooltipText: ""
    property bool tileDisabled: false

    property bool _ready: false
    property real _iconBounceScale: 1.0

    readonly property int _shadowOff: 2
    readonly property bool _pressed: !tileDisabled && (
        heroIconMouse.pressed
        || heroBodyMouse.pressed
        || pillBodyMouse.pressed
        || pillMenuMouse.pressed
        || tileIconMouse.pressed
        || tileBodyMouse.pressed
    )

    signal clicked()
    signal menuClicked()

    Component.onCompleted: _ready = true

    onIsActiveChanged: {
        if (root._ready && root.visible && Tokens.durationFactor > 0)
            iconBounceAnim.restart();
    }

    implicitHeight: tileStyle === "hero" ? 88 : (tileStyle === "pill" ? 38 : (prominent ? 56 : 52))
    implicitWidth: tileStyle === "hero" ? 140 : (tileStyle === "pill" ? 110 : 200)
    scale: root._pressed ? Tokens.pressScale : 1.0
    transformOrigin: Item.Center

    Behavior on scale {
        NumberAnimation {
            duration: Tokens.pressDuration
            easing.type: Easing.OutCubic
        }
    }

    SequentialAnimation {
        id: iconBounceAnim

        NumberAnimation {
            target: root
            property: "_iconBounceScale"
            to: 1.24
            duration: Math.max(1, Tokens.pressDuration)
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: root
            property: "_iconBounceScale"
            to: 1.0
            duration: Math.max(1, Math.round(180 * Tokens.durationFactor))
            easing.type: Easing.OutBack
        }
    }

    HoverHandler {
        id: tileHover
    }

    // Hard-offset shadow (zero shader/VRAM overhead)
    Rectangle {
        visible: !root.tileDisabled
        x: root._shadowOff
        y: root._shadowOff
        width: Math.max(0, parent.width - root._shadowOff)
        height: Math.max(0, parent.height - root._shadowOff)
        radius: tileFace.radius
        color: Tokens.cardShadowColor
    }

    // Main Neo-Cartoon tile surface
    Rectangle {
        id: tileFace

        x: root._pressed ? root._shadowOff : 0
        y: root._pressed ? root._shadowOff : 0
        width: Math.max(0, parent.width - root._shadowOff)
        height: Math.max(0, parent.height - root._shadowOff)
        radius: root.tileStyle === "pill" ? Tokens.radiusPill : Tokens.radiusMd
        opacity: root.tileDisabled ? 0.5 : 1.0
        border.width: Tokens.outlineWidth

        color: {
            if (root.tileDisabled)
                return Tokens.surface1;

            if (root.tileStyle === "pill") {
                if (root.isActive)
                    return Tokens.accent;
                if (tileHover.hovered)
                    return Chrome.accentTint;
                return Tokens.surface1;
            }

            if (root.isActive)
                return Tokens.surfaceAccentWarm;

            if (tileHover.hovered) {
                return Qt.rgba(
                    Theme.overlayBase.r,
                    Theme.overlayBase.g,
                    Theme.overlayBase.b,
                    Theme.isDark ? 0.12 : 0.16
                );
            }

            return Tokens.surface1;
        }

        border.color: {
            if (root.tileDisabled)
                return Tokens.outlineSubtle;

            if (root.tileStyle === "pill") {
                if (root.isActive)
                    return Theme.isDark ? Qt.lighter(Tokens.accent, 1.2) : Qt.darker(Tokens.accent, 1.25);
                return tileHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle;
            }

            if (root.isActive)
                return Tokens.outlineActive;

            return tileHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle;
        }

        Behavior on x {
            NumberAnimation {
                duration: Tokens.pressDuration
                easing.type: Easing.OutCubic
            }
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
                easing.type: Easing.OutCubic
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: Constants.animFast
            }
        }

        // HERO MODE: Vertical chunky bento card (icon + chevron row on top, title + status subtitle below)
        ColumnLayout {
            visible: root.tileStyle === "hero"
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    id: heroIconChip

                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: Tokens.radiusSm
                    color: root.isActive ? Tokens.accent : Tokens.surface0
                    border.width: root.isActive ? 0 : Tokens.outlineWidth
                    border.color: heroIconMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle

                    Behavior on color {
                        ColorAnimation { duration: Constants.animFast }
                    }

                    SvgIcon {
                        id: heroIcon

                        anchors.centerIn: parent
                        icon: root.icon
                        crisp: root.crispIcon
                        iconSize: 22
                        flat: true
                        iconColor: root.isActive ? Tokens.surface0 : Tokens.textPrimary
                        scale: (heroIconMouse.containsMouse ? 1.06 : 1.0) * root._iconBounceScale

                        Behavior on iconColor {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }

                    MouseArea {
                        id: heroIconMouse

                        anchors.fill: parent
                        enabled: root.tileStyle === "hero" && !root.tileDisabled
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.clicked()
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    visible: root.hasMenu
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    radius: Tokens.radiusSm
                    color: chevronMouse.containsMouse ? Chrome.accentTint : "transparent"

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "chevron-right"
                        iconSize: 14
                        flat: true
                        iconColor: (root.isActive || chevronMouse.containsMouse) ? Tokens.accent : Tokens.textMuted
                    }

                    MouseArea {
                        id: chevronMouse

                        anchors.fill: parent
                        enabled: root.tileStyle === "hero" && root.hasMenu
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.menuClicked()
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    ThemedText {
                        text: root.label
                        font.bold: true
                        customSize: Constants.sizeSm + 1
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    ThemedText {
                        text: root.subtitle
                        color: root.isActive ? Tokens.accent : Tokens.textMuted
                        font.weight: root.isActive ? Font.DemiBold : Font.Normal
                        customSize: Constants.sizeXs + 2
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        visible: text !== ""
                    }
                }

                MouseArea {
                    id: heroBodyMouse

                    anchors.fill: parent
                    enabled: root.tileStyle === "hero" && !root.tileDisabled
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.hasMenu)
                            root.menuClicked();
                        else
                            root.clicked();
                    }
                }
            }
        }

        // PILL MODE: Compact horizontal quick-toggle pill
        RowLayout {
            visible: root.tileStyle === "pill"
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: root.hasMenu ? 6 : 10
            spacing: 4

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                RowLayout {
                    id: pillContentRow

                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, parent.width)
                    spacing: 5

                    SvgIcon {
                        id: pillIcon

                        icon: root.icon
                        crisp: root.crispIcon
                        iconSize: 15
                        flat: true
                        iconColor: root.isActive
                            ? Tokens.surface0
                            : (tileHover.hovered && !root.tileDisabled ? Tokens.accent : Tokens.textPrimary)
                        scale: root._iconBounceScale
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on iconColor {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }

                    ThemedText {
                        text: root.pillLabel !== "" ? root.pillLabel : root.label
                        font.bold: true
                        customSize: Constants.sizeXs + 3
                        color: root.isActive ? Tokens.surface0 : Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }
                }

                MouseArea {
                    id: pillBodyMouse

                    anchors.fill: parent
                    enabled: root.tileStyle === "pill"
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: root.tileDisabled ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: (mouse) => {
                        if (mouse.button === Qt.RightButton && root.hasMenu)
                            root.menuClicked();
                        else if (!root.tileDisabled)
                            root.clicked();
                    }
                }
            }

            Rectangle {
                visible: root.hasMenu
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                Layout.alignment: Qt.AlignVCenter
                radius: 9
                color: pillMenuMouse.containsMouse
                    ? (root.isActive ? Qt.rgba(Tokens.surface0.r, Tokens.surface0.g, Tokens.surface0.b, 0.22) : Chrome.accentTint)
                    : "transparent"

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "chevron-right"
                    iconSize: 12
                    flat: true
                    iconColor: root.isActive ? Tokens.surface0 : (pillMenuMouse.containsMouse ? Tokens.accent : Tokens.textMuted)
                }

                MouseArea {
                    id: pillMenuMouse

                    anchors.fill: parent
                    enabled: root.tileStyle === "pill" && root.hasMenu
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.menuClicked()
                }
            }
        }

        // DEFAULT TILE MODE: Backward-compatible horizontal tile with Neo-Cartoon styling
        RowLayout {
            visible: root.tileStyle !== "hero" && root.tileStyle !== "pill"
            anchors.fill: parent
            anchors.leftMargin: Constants.sizeXs
            anchors.rightMargin: Constants.sizeXs
            spacing: Constants.sizeSm

            Rectangle {
                id: iconBg

                width: Constants.size3Xl
                height: Constants.size3Xl
                radius: Tokens.radiusSm
                color: root.isActive ? Tokens.accent : Tokens.surface0
                border.width: root.isActive ? 0 : Tokens.outlineWidth
                border.color: Tokens.outlineSubtle
                Layout.alignment: Qt.AlignVCenter

                SvgIcon {
                    id: tileIcon

                    icon: root.icon
                    crisp: root.crispIcon
                    iconSize: 18
                    flat: true
                    iconColor: root.isActive ? Tokens.surface0 : (tileIconMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                    anchors.centerIn: parent
                    scale: (tileIconMouse.containsMouse ? 1.08 : 1.0) * root._iconBounceScale

                    Behavior on iconColor {
                        ColorAnimation { duration: Constants.animFast }
                    }
                }

                MouseArea {
                    id: tileIconMouse

                    anchors.fill: parent
                    enabled: root.tileStyle !== "hero" && root.tileStyle !== "pill" && !root.tileDisabled
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: root.clicked()
                }

                Behavior on color {
                    ColorAnimation { duration: Constants.animFast }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1

                    ThemedText {
                        text: root.label
                        font.bold: true
                        customSize: Constants.sizeSm
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    ThemedText {
                        text: root.subtitle
                        color: root.isActive ? Tokens.accent : Tokens.textMuted
                        customSize: Constants.sizeXs + 2
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        visible: text !== ""
                    }
                }

                MouseArea {
                    id: tileBodyMouse

                    anchors.fill: parent
                    enabled: root.tileStyle !== "hero" && root.tileStyle !== "pill" && !root.tileDisabled
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true
                    onClicked: {
                        if (root.hasMenu)
                            root.menuClicked();
                        else
                            root.clicked();
                    }
                }
            }

            SvgIcon {
                icon: "chevron-right"
                iconSize: Constants.sizeMd
                flat: true
                iconColor: tileHover.hovered ? Tokens.textPrimary : Tokens.textMuted
                visible: root.hasMenu
                Layout.preferredWidth: root.hasMenu ? Constants.sizeMd : 0
                Layout.alignment: Qt.AlignVCenter
                opacity: tileHover.hovered ? 1 : 0.75
            }
        }
    }

    ThemedTooltip {
        visible: root.tileStyle === "pill" && tileHover.hovered && (root.tooltipText !== "" || root.label !== "")
        text: root.tooltipText !== "" ? root.tooltipText : (root.label + (root.subtitle !== "" ? " · " + root.subtitle : ""))
    }
}
