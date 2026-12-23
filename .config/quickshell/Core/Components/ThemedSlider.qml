import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property string label: ""
    property string icon: ""
    property string suffix: "%"
    property int decimals: 0
    property color accentColor: Theme.accent
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property bool enabled: true
    property bool showValue: true
    property bool crispIcon: false
    property bool iconButtonStyle: false
    property string iconTooltip: ""
    readonly property bool pressed: internalSlider.pressed

    signal moved(real val)
    signal iconClicked()

    Layout.fillWidth: true
    implicitHeight: root.label !== "" ? (labelRow.implicitHeight + mainRow.implicitHeight + 4) : mainRow.implicitHeight

    ColumnLayout {
        anchors.fill: parent
        spacing: Constants.size2Xs

        RowLayout {
            id: labelRow

            Layout.fillWidth: true
            visible: root.label !== ""

            ThemedText {
                text: root.label
                font.bold: true
                color: Theme.fg
                Layout.fillWidth: true
            }

            ThemedText {
                text: {
                    let v = root.decimals > 0 ? root.value.toFixed(root.decimals) : Math.round(root.value);
                    return v + (root.suffix !== "" ? root.suffix : "");
                }
                font.bold: true
                color: Theme.muted
                visible: root.showValue && root.icon === ""
            }
        }

        RowLayout {
            id: mainRow

            Layout.fillWidth: true
            Layout.preferredHeight: root.iconButtonStyle ? 36 : (Constants.size2Xl + 6)
            spacing: Constants.sizeSm

            // Left Icon / Optional Neo-Cartoon Icon Chip
            Item {
                id: iconChipWrap

                visible: root.icon !== ""
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: root.iconButtonStyle ? 34 : 22
                Layout.preferredHeight: root.iconButtonStyle ? 36 : 22

                MouseArea {
                    id: iconMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: root.enabled
                    cursorShape: parent.visible && root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.iconClicked()
                }

                Rectangle {
                    visible: root.iconButtonStyle && root.enabled
                    x: 0
                    y: 2
                    width: parent.width
                    height: 34
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    id: iconChip

                    x: 0
                    y: (root.iconButtonStyle && iconMouse.pressed && root.enabled) ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: root.iconButtonStyle ? 34 : parent.height
                    radius: root.iconButtonStyle ? (Tokens.pixelMode ? 0 : Tokens.radiusSm) : 0
                    color: {
                        if (!root.iconButtonStyle)
                            return "transparent";
                        if (!root.enabled)
                            return Tokens.surface1;
                        if (iconMouse.pressed)
                            return Tokens.surfaceAccentStrong;
                        if (iconMouse.containsMouse)
                            return Tokens.surfaceAccentWarm;
                        return Tokens.surface0;
                    }
                    border.width: root.iconButtonStyle ? Tokens.outlineWidth : 0
                    border.color: root.iconButtonStyle
                        ? (iconMouse.containsMouse && root.enabled ? Tokens.outlineActive : Tokens.outlineSubtle)
                        : "transparent"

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

                    SvgIcon {
                        id: sliderIcon

                        anchors.centerIn: parent
                        icon: root.icon
                        crisp: root.crispIcon
                        iconSize: root.iconButtonStyle ? 20 : 18
                        flat: true
                        iconColor: root.enabled
                            ? (iconMouse.containsMouse ? root.accentColor : Tokens.textPrimary)
                            : Tokens.textMuted
                        bgColor: "transparent"

                        Behavior on iconColor {
                            ColorAnimation {
                                duration: Constants.animFast
                            }
                        }
                    }
                }

                ThemedTooltip {
                    visible: root.iconTooltip !== "" && iconMouse.containsMouse
                    text: root.iconTooltip
                }
            }

            // Center Slider
            Slider {
                id: internalSlider

                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: 28
                from: root.from
                to: root.to
                stepSize: root.stepSize
                value: root.value
                enabled: root.enabled
                activeFocusOnTab: root.enabled
                Accessible.role: Accessible.Slider
                Accessible.name: root.label !== "" ? root.label : (root.iconTooltip !== "" ? root.iconTooltip : "Slider")
                leftPadding: 0
                rightPadding: 0
                topPadding: 0
                bottomPadding: 0
                onMoved: {
                    root.moved(internalSlider.value);
                }

                HoverHandler {
                    id: sliderHover

                    cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                }

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        let step = (root.to - root.from) / 20;
                        if (root.stepSize > 0 && root.stepSize > step)
                            step = root.stepSize;

                        let delta = event.angleDelta.y > 0 ? step : -step;
                        let newVal = Math.max(root.from, Math.min(root.to, root.value + delta));
                        if (newVal !== root.value)
                            root.moved(newVal);
                    }
                }

                background: Item {
                    x: internalSlider.leftPadding
                    y: Math.round(internalSlider.topPadding + (internalSlider.availableHeight - height) / 2)
                    width: internalSlider.availableWidth
                    height: 16

                    Rectangle {
                        id: trackRect

                        visible: !Tokens.pixelMode
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 12
                        radius: height / 2
                        color: Theme.isDark
                            ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.08)
                            : Tokens.surface1
                        border.width: 0

                        Rectangle {
                            id: progressRect

                            x: 0
                            y: 0
                            width: {
                                if (internalSlider.value <= internalSlider.from)
                                    return 0;

                                if (internalSlider.value >= internalSlider.to)
                                    return parent.width;

                                return Math.max(0, Math.min(parent.width, sliderHandle.x + sliderHandle.width / 2));
                            }
                            height: parent.height
                            radius: height / 2
                            color: root.enabled ? root.accentColor : Tokens.textMuted

                            Behavior on width {
                                enabled: HyprlandService.enableAnimations && !internalSlider.pressed && !sliderHover.hovered

                                NumberAnimation {
                                    duration: Constants.animFast
                                    easing.type: Easing.OutQuad
                                }
                            }
                        }

                        // Crisp 2px track outline painted over the fill bar
                        Rectangle {
                            z: 2
                            anchors.fill: parent
                            radius: parent.radius
                            color: "transparent"
                            border.width: Tokens.outlineWidth
                            border.color: (sliderHover.hovered || internalSlider.pressed || internalSlider.activeFocus) && root.enabled
                                ? Tokens.outlineActive
                                : Tokens.outlineSubtle

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: Constants.animFast
                                }
                            }
                        }
                    }

                    Item {
                        id: pixelTrackHost

                        anchors.fill: parent
                        visible: Tokens.pixelMode

                        LazyLoader {
                            id: pixelSliderLoader

                            active: Tokens.pixelMode

                            component: Component {
                                PixelSegmentedBar {
                                    parent: pixelTrackHost
                                    anchors.fill: parent
                                    from: root.from
                                    to: root.to
                                    value: internalSlider.value
                                    accentColor: root.accentColor
                                    enabled: root.enabled
                                    segments: 14
                                }
                            }
                        }
                    }
                }

                handle: Rectangle {
                    id: sliderHandle

                    readonly property real trackWidth: internalSlider.availableWidth - width

                    x: Math.round(internalSlider.leftPadding + internalSlider.visualPosition * trackWidth)
                    y: Math.round(internalSlider.topPadding + (internalSlider.availableHeight - height) / 2)
                    width: Tokens.pixelMode ? 14 : 22
                    height: 22
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                    color: Tokens.surface0
                    border.width: Tokens.outlineWidth
                    border.color: root.enabled ? root.accentColor : Tokens.textMuted
                    scale: internalSlider.pressed ? 1.14 : (sliderHover.hovered ? 1.08 : 1.0)
                    transformOrigin: Item.Center

                    Rectangle {
                        visible: internalSlider.activeFocus
                        anchors.fill: parent
                        anchors.margins: -3
                        radius: Tokens.pixelMode ? 0 : (parent.radius + 2)
                        color: "transparent"
                        border.width: 2
                        border.color: Tokens.focusRing
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: Tokens.pixelMode ? 6 : 8
                        height: Tokens.pixelMode ? 10 : 8
                        radius: Tokens.pixelMode ? 0 : 4
                        color: root.enabled ? root.accentColor : Tokens.textMuted
                    }

                    Behavior on scale {
                        NumberAnimation {
                            duration: Tokens.pressDuration
                            easing.type: Easing.OutBack
                        }
                    }

                    Behavior on x {
                        enabled: HyprlandService.enableAnimations && !internalSlider.pressed && !sliderHover.hovered

                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutQuad
                        }
                    }
                }
            }

            // Right Value
            ThemedText {
                id: valueLabel

                text: {
                    let v = root.decimals > 0 ? root.value.toFixed(root.decimals) : Math.round(root.value);
                    return v + (root.suffix !== "" ? root.suffix : "");
                }
                font.bold: true
                color: (sliderHover.hovered || internalSlider.pressed) && root.enabled
                    ? root.accentColor
                    : (root.enabled ? Tokens.textPrimary : Tokens.textMuted)
                visible: root.showValue
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: 42
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
