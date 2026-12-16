import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool windowOpen: true
    property int maxContentWidth: 1000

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
            spacing: Constants.sizeMd

            BentoCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                fillBody: true
                showHeaderDivider: true
                eyebrow: "CONNECTIVITY"
                title: "Adapter & Devices"
                icon: "pixel-bluetooth"

                headerActions: [
                    Item {
                        visible: btCtrl.isActive && btCtrl.adapterAvailable
                        implicitWidth: scanRow.implicitWidth + Constants.sizeSm * 2 + 6
                        implicitHeight: 32

                        HoverHandler { id: scanHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: scanTap; onTapped: btCtrl.scan() }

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
                                        running: btCtrl.isScanning
                                    }
                                }
                                ThemedText {
                                    text: btCtrl.isScanning ? "Scanning…" : "Scan"
                                    customSize: Constants.sizeXs + 1
                                    font.weight: Font.Bold
                                    color: Tokens.accent
                                }
                            }
                        }
                    }
                ]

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
}
