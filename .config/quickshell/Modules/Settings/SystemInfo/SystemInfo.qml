import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "About System"
    pageDescription: "A quick overview of your system, hardware and Veyra session."
    pageIcon: "pixel-info"
    property string osName: SystemStats.osName
    property string hostModel: SystemStats.hostModel
    property string kernel: SystemStats.kernel
    property string hostname: SystemStats.hostname
    property string username: SystemStats.username
    property string shell: SystemStats.shell
    property string wm: SystemStats.wm
    property string packages: SystemStats.packages
    property string display: SystemStats.display
    property string cpuModel: SystemStats.cpuModel
    property string cpuCores: SystemStats.cpuCores
    property string memTotal: SystemStats.memTotal
    property string diskTotal: SystemStats.diskTotal
    property string gpuName: SystemStats.gpuName

    // System Overview Hero Card
    Card {
        Layout.fillWidth: true
        contentPadding: Constants.sizeLg
        cardRadius: Tokens.radiusXl
        useBorder: true
        backgroundColor: Tokens.surfaceAccentWarm
        borderColor: Tokens.outlineActive

        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeLg

            AnimatedVeyra {
                iconSize: Constants.size5Xl
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3

                ThemedText {
                    text: root.username + "@" + root.hostname
                    font.weight: Font.Bold
                    customSize: Constants.sizeLg + 2
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    text: root.osName + (root.hostModel !== "" ? (" · " + root.hostModel) : "")
                    customSize: Constants.sizeSm
                    color: Tokens.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            RowLayout {
                spacing: Constants.sizeXs
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    visible: root.wm !== ""
                    implicitWidth: wmLbl.implicitWidth + Constants.sizeSm * 2 + 2
                    implicitHeight: 24
                    radius: height / 2
                    color: Tokens.surfaceAccentStrong
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    ThemedText {
                        id: wmLbl
                        anchors.centerIn: parent
                        text: root.wm
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.Bold
                        color: Tokens.accent
                    }
                }

                Rectangle {
                    visible: root.kernel !== ""
                    implicitWidth: kernLbl.implicitWidth + Constants.sizeSm * 2 + 2
                    implicitHeight: 24
                    radius: height / 2
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ThemedText {
                        id: kernLbl
                        anchors.centerIn: parent
                        text: root.kernel
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: Tokens.textPrimary
                    }
                }
            }
        }
    }

    SettingsBentoGrid {
        id: sysGrid

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "System Information"
            icon: "pixel-info"
            showBadge: true
            badge: root.osName

            InfoRow {
                icon: "pixel-monitor"
                label: "Host Model"
                value: root.hostModel
                visible: root.hostModel !== ""
            }

            InfoRow {
                icon: "pixel-layers"
                label: "OS"
                value: root.osName
            }

            InfoRow {
                icon: "pixel-settings"
                label: "Kernel"
                value: root.kernel
            }

            InfoRow {
                icon: "pixel-window"
                label: "Desktop / WM"
                value: root.wm
            }

            InfoRow {
                icon: "pixel-terminal"
                label: "Shell"
                value: root.shell
            }

            InfoRow {
                icon: "pixel-box"
                label: "Packages"
                value: root.packages
            }

            InfoRow {
                icon: "pixel-monitor"
                label: "Display"
                value: root.display
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Hardware Specifications"
            icon: "pixel-cpu"
            showBadge: true
            badge: root.memTotal

            InfoRow {
                icon: "pixel-cpu"
                label: "Processor"
                value: root.cpuModel
            }

            InfoRow {
                icon: "pixel-sliders"
                label: "Cores & Threads"
                value: root.cpuCores
            }

            InfoRow {
                icon: "pixel-layers"
                label: "Installed Memory"
                value: root.memTotal
            }

            InfoRow {
                icon: "pixel-folder"
                label: "Storage (/)"
                value: root.diskTotal
            }

            InfoRow {
                icon: "pixel-monitor"
                label: "Graphics"
                value: root.gpuName
                visible: root.gpuName !== "" && root.gpuName !== "None"
            }
        }
    }
}
