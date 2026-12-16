import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property string powerProfile: SystemInfoService.systemProfile !== ""
        ? SystemInfoService.systemProfile
        : SystemInfoService.effectivePowerProfile
    property var profilesList: {
        let modes = ["power-saver", "balanced"];
        if (SystemInfoService.hasPerformanceProfile)
            modes.push("performance");
        return modes;
    }

    function profileIcon(mode) {
        if (mode === "power-saver")
            return "pixel-power-eco";
        if (mode === "performance")
            return "pixel-power-perf";
        return "pixel-power-balanced";
    }

    implicitHeight: 39
    implicitWidth: Math.max(260, contentRow.implicitWidth + 14)

    // Hard-offset shadow
    Rectangle {
        x: 0
        y: Tokens.buttonShadowOffset
        width: parent.width
        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
        radius: pillFrame.radius
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: pillFrame

        anchors.fill: parent
        anchors.rightMargin: 0
        anchors.bottomMargin: Tokens.buttonShadowOffset
        radius: Tokens.radiusMd
        color: Tokens.surface1
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineSubtle

        RowLayout {
            id: contentRow

            anchors.fill: parent
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            spacing: 4

            Repeater {
                model: root.profilesList

                delegate: Item {
                    id: segPill

                    required property string modelData
                    readonly property bool active: root.powerProfile === modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: 27
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        visible: segPill.active || segHover.hovered
                        x: 0
                        y: 2
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: segMouse.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: segPill.active
                            ? Tokens.accent
                            : (segHover.hovered ? Tokens.surfaceAccentWarm : "transparent")
                        border.width: (segPill.active || segHover.hovered) ? Tokens.outlineWidth : 0
                        border.color: segPill.active ? Tokens.outlineContrast : Tokens.outlineActive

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

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            SvgIcon {
                                icon: root.profileIcon(segPill.modelData)
                                crisp: true
                                iconSize: 15
                                flat: true
                                iconColor: segPill.active
                                    ? Tokens.surface0
                                    : (segHover.hovered ? Tokens.accent : Tokens.textPrimary)

                                Behavior on iconColor {
                                    ColorAnimation {
                                        duration: Constants.animFast
                                    }
                                }
                            }

                            ThemedText {
                                text: {
                                    if (segPill.modelData === "power-saver")
                                        return "Eco";
                                    if (segPill.modelData === "performance")
                                        return "Perf";
                                    return "Balanced";
                                }
                                font.bold: true
                                customSize: Constants.sizeXs + 2
                                color: segPill.active
                                    ? Tokens.surface0
                                    : (segHover.hovered ? Tokens.accent : Tokens.textPrimary)

                                Behavior on color {
                                    ColorAnimation {
                                        duration: Constants.animFast
                                    }
                                }
                            }
                        }
                    }

                    HoverHandler {
                        id: segHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        id: segMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: SystemInfoService.applyProfile(segPill.modelData)
                    }
                }
            }
        }
    }
}
