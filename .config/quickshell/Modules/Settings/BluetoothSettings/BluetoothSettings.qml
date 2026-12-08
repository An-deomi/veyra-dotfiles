import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool windowOpen: true
    property int maxContentWidth: 920

    // Headless controller sharing the exact same bluetooth.py backend as Control Center.
    BluetoothControl {
        id: btCtrl
        visible: false
        width: 0
        height: 0
        isVisible: root.windowOpen
        expanded: root.windowOpen
    }

    Item {
        anchors.fill: parent
        anchors.margins: Constants.sizeLg

        ColumnLayout {
            width: Math.min(parent.width, root.maxContentWidth)
            height: parent.height
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Constants.sizeSm

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                ThemedText {
                    text: "ADAPTER & DEVICES"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Theme.muted
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: btCtrl.isActive && btCtrl.adapterAvailable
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
                                running: btCtrl.isScanning
                            }
                        }
                        ThemedText {
                            text: btCtrl.isScanning ? "Scanning…" : "Scan"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            color: Theme.accent
                        }
                    }

                    HoverHandler { id: scanHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: btCtrl.scan() }
                }
            }

            BluetoothList {
                Layout.fillWidth: true
                Layout.fillHeight: true
                isVisible: root.windowOpen
                expanded: true
                isActive: btCtrl.isActive
                powerBusy: btCtrl.powerBusy
                softBlocked: btCtrl.softBlocked
                hardBlocked: btCtrl.hardBlocked
                btList: btCtrl.btList
                isScanning: btCtrl.isScanning
                connectingMac: btCtrl.connectingMac
                statusMessage: btCtrl.statusMessage
                actionFailed: btCtrl.actionFailed
                adapterAvailable: btCtrl.adapterAvailable
                adapterName: btCtrl.adapterName
                onConnect: (mac) => btCtrl.connect(mac)
                onForgetDevice: (mac) => btCtrl.removeDevice(mac)
                onRefreshRequested: btCtrl.scan()
                onPowerRequested: btCtrl.toggle()
            }
        }
    }
}
