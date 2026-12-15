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

    implicitHeight: 38
    implicitWidth: Math.max(240, contentRow.implicitWidth + 18)

    // Hard-offset shadow
    Rectangle {
        x: 2
        y: 2
        width: Math.max(0, parent.width - 2)
        height: Math.max(0, parent.height - 2)
        radius: pillFrame.radius
        color: Tokens.cardShadowColor
    }

    Rectangle {
        id: pillFrame

        anchors.fill: parent
        anchors.rightMargin: 2
        anchors.bottomMargin: 2
        radius: Tokens.radiusMd
        color: Tokens.surface1
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineSubtle

        RowLayout {
            id: contentRow

            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 6
            spacing: 6

            SvgIcon {
                icon: {
                    if (root.powerProfile === "power-saver")
                        return "pixel-power-saver";
                    if (root.powerProfile === "performance")
                        return "rocket";
                    return "sparkles";
                }
                crisp: root.powerProfile === "power-saver"
                iconSize: 16
                flat: true
                iconColor: Tokens.accent
                Layout.alignment: Qt.AlignVCenter
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 4

                Repeater {
                    model: root.profilesList

                    delegate: Rectangle {
                        id: segPill

                        required property string modelData
                        readonly property bool active: root.powerProfile === modelData

                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignVCenter
                        radius: Tokens.radiusSm
                        color: segPill.active
                            ? Tokens.accent
                            : (segHover.hovered ? Chrome.accentTint : "transparent")
                        border.width: segPill.active ? 0 : (segHover.hovered ? 1 : 0)
                        border.color: Tokens.outlineActive
                        scale: segMouse.pressed ? Tokens.pressScale : 1.0

                        Behavior on scale {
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
                            anchors.centerIn: parent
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
}
