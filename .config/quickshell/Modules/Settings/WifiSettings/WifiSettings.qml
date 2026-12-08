import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool windowOpen: true
    property int maxContentWidth: 920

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

            // Top summary & actions bar: Wi-Fi / Ethernet / VPN overview + scan/editor actions
            Card {
                Layout.fillWidth: true
                cardRadius: Chrome.radiusLg
                contentPadding: Constants.sizeMd
                backgroundColor: Theme.bgSecondary
                borderColor: Chrome.borderColor

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: Constants.sizeSm

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeXs

                        ThemedText {
                            text: "NETWORK OVERVIEW"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            font.letterSpacing: 0.7
                            color: Theme.muted
                            Layout.fillWidth: true
                        }

                        Rectangle {
                            implicitWidth: advRow.implicitWidth + Constants.sizeSm * 2 + 4
                            implicitHeight: 28
                            radius: Chrome.radiusSm
                            color: advHover.hovered ? Theme.bgTertiary : Theme.bg
                            border.width: Chrome.borderWidth
                            border.color: Chrome.borderColor

                            RowLayout {
                                id: advRow
                                anchors.centerIn: parent
                                spacing: 5
                                SvgIcon { icon: "tune"; iconSize: 13; flat: true; iconColor: Theme.muted }
                                ThemedText {
                                    text: "Advanced"
                                    customSize: Constants.sizeXs + 1
                                    color: Theme.fg
                                }
                            }

                            HoverHandler { id: advHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: nmEditorProc.running = true }
                        }

                        Rectangle {
                            visible: wifiList.showSavedProfiles || wifiCtrl.isActive
                            implicitWidth: scanRow.implicitWidth + Constants.sizeSm * 2 + 4
                            implicitHeight: 28
                            radius: Chrome.radiusSm
                            color: scanHover.hovered ? Chrome.accentTintStrong : Chrome.accentTint
                            border.width: Chrome.borderWidth
                            border.color: Chrome.accentTintStrong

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
                                    font.bold: true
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
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeSm

                        NetworkStatusItem {
                            icon: wifiCtrl.wifiConnected ? "wifi" : "wifi-off"
                            label: "Wi-Fi"
                            value: wifiCtrl.wifiConnected
                                ? (wifiCtrl.wifiConnection || "Connected")
                                : (wifiCtrl.isActive ? "On · not connected" : "Off")
                            active: wifiCtrl.wifiConnected
                        }

                        NetworkStatusItem {
                            icon: "ethernet"
                            label: "Ethernet"
                            value: wifiCtrl.ethernetConnected
                                ? (wifiCtrl.ethernetConnection || wifiCtrl.ethernetDevice || "Connected")
                                : "Disconnected"
                            active: wifiCtrl.ethernetConnected
                        }

                        NetworkStatusItem {
                            icon: wifiCtrl.vpnActive ? "vpn" : "shield-off"
                            label: "VPN"
                            value: wifiCtrl.vpnActive
                                ? ((wifiCtrl.vpnConnection && wifiCtrl.vpnConnection !== wifiCtrl.vpnDevice)
                                    ? wifiCtrl.vpnConnection : "Connected")
                                : "Disconnected"
                            active: wifiCtrl.vpnActive
                        }
                    }
                }
            }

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
