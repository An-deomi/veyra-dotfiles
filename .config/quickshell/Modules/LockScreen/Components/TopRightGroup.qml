import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

RowLayout {
    id: root

    spacing: Constants.sizeSm

    // System stats chip (CPU, RAM, Uptime)
    Item {
        implicitWidth: statsLayout.implicitWidth + Constants.sizeLg
        implicitHeight: 39

        Rectangle {
            x: 0
            y: 3
            width: parent.width
            height: 36
            radius: Tokens.radiusPill
            color: Tokens.hardShadowColor
        }

        Rectangle {
            id: statsBg

            x: 0
            y: 0
            width: parent.width
            height: 36
            radius: Tokens.radiusPill
            color: Tokens.surface0
            border.color: Tokens.outlineStrong
            border.width: Tokens.outlineWidth

            RowLayout {
                id: statsLayout

                anchors.centerIn: parent
                spacing: Constants.sizeMd

                RowLayout {
                    spacing: Constants.sizeXs

                    SvgIcon {
                        icon: "pixel-cpu"
                        iconSize: 13
                        iconColor: Tokens.accent
                        flat: true
                    }

                    ThemedText {
                        text: Math.round(SystemStats.cpuUsage) + "%"
                        customSize: 11
                        font.bold: true
                        color: Tokens.textPrimary
                    }

                }

                Rectangle {
                    width: Tokens.outlineWidth
                    height: Constants.sizeMd
                    color: Tokens.outlineSubtle
                }

                ThemedText {
                    text: "RAM " + SystemStats.memUsed.toFixed(1) + "G"
                    customSize: 11
                    color: Tokens.textMuted
                }

                Rectangle {
                    width: Tokens.outlineWidth
                    height: Constants.sizeMd
                    color: Tokens.outlineSubtle
                }

                ThemedText {
                    text: "UP " + SystemStats.uptime
                    customSize: 11
                    color: Tokens.textMuted
                }

            }

        }

    }

    // Power buttons chip
    Item {
        implicitWidth: powerLayout.implicitWidth + Constants.sizeSm
        implicitHeight: 39

        Rectangle {
            x: 0
            y: 3
            width: parent.width
            height: 36
            radius: Tokens.radiusPill
            color: Tokens.hardShadowColor
        }

        Rectangle {
            id: powerBg

            x: 0
            y: 0
            width: parent.width
            height: 36
            radius: Tokens.radiusPill
            color: Tokens.surface0
            border.color: Tokens.outlineStrong
            border.width: Tokens.outlineWidth

            RowLayout {
                id: powerLayout

                anchors.centerIn: parent
                spacing: Constants.size3Xs

                SvgIconButton {
                    id: suspendBtn

                    icon: "pixel-moon"
                    iconSize: Constants.sizeMd
                    iconColor: Tokens.textPrimary
                    flat: true
                    onClicked: {
                        suspendProc.running = true;
                    }

                    ThemedTooltip {
                        visible: suspendBtn.hovered
                        text: "Suspend"
                    }

                }

                SvgIconButton {
                    id: powerBtn

                    icon: "pixel-power"
                    iconSize: Constants.sizeMd
                    iconColor: Tokens.danger
                    flat: true
                    onClicked: {
                        powerProc.running = true;
                    }

                    ThemedTooltip {
                        visible: powerBtn.hovered
                        text: "Power Off"
                    }

                }

            }

        }

    }

    Process {
        id: suspendProc

        command: ["systemctl", "suspend"]
    }

    Process {
        id: powerProc

        command: ["systemctl", "poweroff"]
    }

}
