import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool windowOpen: true
    property int maxContentWidth: 1000

    // Headless controller sharing the exact same wifi.py backend as Control Center.
    WifiControl {
        id: wifiCtrl
        visible: false
        width: 0
        height: 0
        isVisible: root.windowOpen
        expanded: root.windowOpen
    }

    Process {
        id: nmEditorProc
        command: ["nm-connection-editor"]
    }

    Item {
        anchors.fill: parent
        anchors.margins: Constants.sizeLg

        ColumnLayout {
            width: Math.min(parent.width, root.maxContentWidth)
            height: parent.height
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Constants.sizeMd

            GridLayout {
                Layout.fillWidth: true
                columns: width >= 680 ? 3 : 1
                columnSpacing: Constants.sizeMd
                rowSpacing: Constants.sizeMd

                BentoStatTile {
                    icon: wifiCtrl.wifiConnected ? "pixel-wifi" : "pixel-wifi-off"
                    label: "WI-FI"
                    value: wifiCtrl.wifiConnected
                        ? (wifiCtrl.wifiConnection || "Connected")
                        : (wifiCtrl.isActive ? "Not connected" : "Off")
                    detail: wifiCtrl.wifiConnected
                        ? ((wifiCtrl.wifiBand ? wifiCtrl.wifiBand + " · " : "") + (wifiCtrl.wifiIp || "Active"))
                        : (wifiCtrl.isActive ? "Radio enabled" : "Radio disabled")
                    active: wifiCtrl.wifiConnected
                }

                BentoStatTile {
                    icon: "pixel-ethernet"
                    label: "ETHERNET"
                    value: wifiCtrl.ethernetConnected
                        ? (wifiCtrl.ethernetConnection || wifiCtrl.ethernetDevice || "Connected")
                        : "Disconnected"
                    detail: wifiCtrl.ethernetConnected ? (wifiCtrl.ethernetDevice || "Wired link up") : "No wired link"
                    active: wifiCtrl.ethernetConnected
                }

                BentoStatTile {
                    icon: "pixel-shield"
                    label: "VPN"
                    value: wifiCtrl.vpnActive
                        ? ((wifiCtrl.vpnConnection && wifiCtrl.vpnConnection !== wifiCtrl.vpnDevice)
                            ? wifiCtrl.vpnConnection : "Connected")
                        : "Disconnected"
                    detail: wifiCtrl.vpnActive ? (wifiCtrl.vpnDevice || "Tunnel active") : "No active tunnel"
                    active: wifiCtrl.vpnActive
                }
            }

            BentoCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                fillBody: true
                showHeaderDivider: true
                eyebrow: "CONNECTIVITY"
                title: wifiList.showSavedProfiles ? "Saved Profiles" : "Wireless Networks"
                icon: "pixel-wifi"

                headerActions: [
                    VeyraButton {
                        text: "Advanced"
                        implicitHeight: 32
                        onClicked: nmEditorProc.running = true
                    },

                    Item {
                        visible: wifiList.showSavedProfiles || wifiCtrl.isActive
                        implicitWidth: scanRow.implicitWidth + Constants.sizeSm * 2 + 6
                        implicitHeight: 32

                        HoverHandler { id: scanHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            id: scanTap
                            onTapped: wifiList.showSavedProfiles
                                ? wifiList.loadSavedProfiles()
                                : wifiCtrl.scan(true)
                        }

                        Rectangle {
                            x: 0; y: 2
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0; y: scanTap.pressed ? Tokens.pressShiftY : 0
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusMd
                            color: scanHover.hovered ? Tokens.surfaceAccentStrong : Tokens.surfaceAccentWarm
                            border.width: Tokens.outlineWidth
                            border.color: Tokens.outlineActive

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Constants.animFast } }

                            RowLayout {
                                id: scanRow
                                anchors.centerIn: parent
                                spacing: 5
                                SvgIcon {
                                    icon: "pixel-refresh"
                                    iconSize: 13
                                    flat: true
                                    iconColor: Tokens.accent

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: Constants.animExpressive * 2
                                        loops: Animation.Infinite
                                        running: !wifiList.showSavedProfiles && wifiCtrl.isScanning
                                    }
                                }
                                ThemedText {
                                    text: wifiList.showSavedProfiles ? "Reload" : (wifiCtrl.isScanning ? "Scanning…" : "Scan")
                                    customSize: Constants.sizeXs + 1
                                    font.weight: Font.Bold
                                    color: Tokens.accent
                                }
                            }
                        }
                    }
                ]

                // Full Wi-Fi hero, QR sharing, Nearby & Saved profiles manager
                WifiList {
                    id: wifiList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    isVisible: root.windowOpen
                    expanded: true
                    isActive: wifiCtrl.isActive
                    wifiConnected: wifiCtrl.wifiConnected
                    connectedSsid: wifiCtrl.connectedSsid
                    wifiIp: wifiCtrl.wifiIp
                    wifiBand: wifiCtrl.wifiBand
                    wifiChannel: wifiCtrl.wifiChannel
                    activeSignal: wifiCtrl.activeSignal
                    activeProfileUuid: wifiCtrl.activeProfileUuid
                    activeCanShare: wifiCtrl.activeCanShare
                    qrAvailable: wifiCtrl.qrAvailable
                    wifiList: wifiCtrl.wifiList
                    isScanning: wifiCtrl.isScanning
                    connecting: wifiCtrl.isConnecting
                    connectError: wifiCtrl.connectError
                    connectErrorSsid: wifiCtrl.connectingSsid
                    connectionStatus: wifiCtrl.connectionStatus
                    connectionStatusSuccess: wifiCtrl.connectionStatusSuccess
                    onConnect: (ssid) => wifiCtrl.connect(ssid)
                    onPowerToggled: wifiCtrl.toggle()
                    onConnectWithPassword: (ssid, password) => wifiCtrl.connectWithPassword(ssid, password)
                    onPasswordCancelled: wifiCtrl.connectError = ""
                    onRefreshRequested: wifiCtrl.scan(true)
                }
            }
        }
    }
}
