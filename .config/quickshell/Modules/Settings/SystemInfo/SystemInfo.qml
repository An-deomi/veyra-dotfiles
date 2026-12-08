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
    pageIcon: "info"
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
        cardRadius: Chrome.radiusXl
        useBorder: true
        backgroundColor: Theme.bgAccent
        borderColor: Chrome.accentTintStrong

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
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    text: root.osName + (root.hostModel !== "" ? (" · " + root.hostModel) : "")
                    customSize: Constants.sizeSm
                    color: Theme.muted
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
                    color: Chrome.accentTint
                    border.width: Chrome.borderWidth
                    border.color: Chrome.accentTintStrong

                    ThemedText {
                        id: wmLbl
                        anchors.centerIn: parent
                        text: root.wm
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.DemiBold
                        color: Theme.accent
                    }
                }

                Rectangle {
                    visible: root.kernel !== ""
                    implicitWidth: kernLbl.implicitWidth + Constants.sizeSm * 2 + 2
                    implicitHeight: 24
                    radius: height / 2
                    color: Theme.bgSecondary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor

                    ThemedText {
                        id: kernLbl
                        anchors.centerIn: parent
                        text: root.kernel
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                        color: Theme.fg
                    }
                }
            }
        }
    }

    AppGroup {
        collapsible: true
        title: "System Information"
        icon: "info"
        showBadge: true
        badge: root.osName

        InfoRow {
            icon: "monitor"
            label: "Host Model"
            value: root.hostModel
            visible: root.hostModel !== ""
        }

        InfoRow {
            icon: "layers"
            label: "OS"
            value: root.osName
        }

        InfoRow {
            icon: "settings-icon"
            label: "Kernel"
            value: root.kernel
        }

        InfoRow {
            icon: "window"
            label: "Desktop / WM"
            value: root.wm
        }

        InfoRow {
            icon: "terminal"
            label: "Shell"
            value: root.shell
        }

        InfoRow {
            icon: "box"
            label: "Packages"
            value: root.packages
        }

        InfoRow {
            icon: "monitor"
            label: "Display"
            value: root.display
        }
    }

    AppGroup {
        collapsible: true
        title: "Hardware Specifications"
        icon: "cpu"
        showBadge: true
        badge: root.memTotal

        InfoRow {
            icon: "cpu"
            label: "Processor"
            value: root.cpuModel
        }

        InfoRow {
            icon: "sliders"
            label: "Cores & Threads"
            value: root.cpuCores
        }

        InfoRow {
            icon: "layers"
            label: "Installed Memory"
            value: root.memTotal
        }

        InfoRow {
            icon: "folder"
            label: "Storage (/)"
            value: root.diskTotal
        }

        InfoRow {
            icon: "monitor-cog"
            label: "Graphics"
            value: root.gpuName
            visible: root.gpuName !== "" && root.gpuName !== "None"
        }
    }

    AppGroup {
        collapsible: true
        title: "System Updates"
        icon: "update"

        SettingToggle {
            label: "Auto-check System Updates"
            checked: UpdateService.packageManagerChecksEnabled
            onCheckedChanged: UpdateService.packageManagerChecksEnabled = checked
        }

        ThemedSelect {
            enabled: UpdateService.packageManagerChecksEnabled
            opacity: enabled ? 1 : 0.5
            label: "Check Interval"
            description: "Frequency of update checks"
            model: ["1 hour", "6 hours", "12 hours", "24 hours"]
            currentIndex: {
                let val = UpdateService.packageManagerCheckInterval;
                if (val === 3.6e+06)
                    return 0;

                if (val === 2.16e+07)
                    return 1;

                if (val === 4.32e+07)
                    return 2;

                if (val === 8.64e+07)
                    return 3;

                return 3;
            }
            onActivated: (index) => {
                let intervals = [3.6e+06, 2.16e+07, 4.32e+07, 8.64e+07];
                UpdateService.packageManagerCheckInterval = intervals[index];
            }
        }
    }
}
