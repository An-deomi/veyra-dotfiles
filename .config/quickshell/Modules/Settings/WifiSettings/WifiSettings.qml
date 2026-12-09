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
                    icon: wifiCtrl.wifiConnected ? "wifi" : "wifi-off"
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
                    icon: "ethernet"
                    label: "ETHERNET"
                    value: wifiCtrl.ethernetConnected
                        ? (wifiCtrl.ethernetConnection || wifiCtrl.ethernetDevice || "Connected")
                        : "Disconnected"
                    detail: wifiCtrl.ethernetConnected ? (wifiCtrl.ethernetDevice || "Wired link up") : "No wired link"
                    active: wifiCtrl.ethernetConnected
                }

                BentoStatTile {
                    icon: wifiCtrl.vpnActive ? "vpn" : "shield-off"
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
                icon: "wifi"

                headerActions: [
                    ThemeButton {
                        text: "Advanced"
                        implicitHeight: 30
                        onClicked: nmEditorProc.running = true
                    },

                    Rectangle {
                        visible: wifiList.showSavedProfiles || wifiCtrl.isActive
                        implicitWidth: scanRow.implicitWidth + Constants.sizeSm * 2 + 6
                        implicitHeight: 30
                        radius: Chrome.radiusMd
                        color: scanHover.hovered ? Chrome.accentTintStrong : Chrome.accentTint
                        border.width: Chrome.borderWidth
                        border.color: Chrome.accentTintStrong

                        Behavior on color { ColorAnimation { duration: Constants.animFast } }

                        RowLayout {
                            id: scanRow
                            anchors.centerIn: parent
                            spacing: 5
                            SvgIcon {
                                icon: "reload"
                                iconSize: 13
                                flat: true
                                iconColor: Theme.accent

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
                                font.weight: Font.DemiBold
                                color: Theme.accent
                            }
                        }

                        HoverHandler { id: scanHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: wifiList.showSavedProfiles
                                ? wifiList.loadSavedProfiles()
                                : wifiCtrl.scan(true)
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
