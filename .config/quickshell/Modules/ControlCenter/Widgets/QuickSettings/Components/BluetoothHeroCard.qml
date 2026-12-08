import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Card {
    id: root

    property bool adapterAvailable: true
    property bool powered: false
    property bool powerBusy: false
    property bool scanning: false
    property bool softBlocked: false
    property bool hardBlocked: false
    property string adapterName: ""
    property int connectedCount: 0
    property int pairedCount: 0

    signal powerRequested()

    cardRadius: Chrome.radiusXl
    contentPadding: Constants.sizeMd
    backgroundColor: root.powered ? Theme.bgAccent : Theme.bgSecondary
    borderColor: root.powered ? Chrome.accentTintStrong : Chrome.borderColor

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeMd

        Rectangle {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 50
            radius: Chrome.radiusLg
            color: root.powered ? Theme.accent : Theme.bgTertiary
            border.width: root.powered ? 0 : Chrome.borderWidth
            border.color: Chrome.borderColor

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: !root.adapterAvailable || root.hardBlocked
                    ? "warning"
                    : (root.powered ? "bluetooth" : "bluetooth-off")
                iconSize: 22
                flat: true
                iconColor: root.powered
                    ? Theme.bg
                    : (!root.adapterAvailable || root.hardBlocked ? Chrome.attention : Theme.muted)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                ThemedText {
                    text: {
                        if (root.hardBlocked)
                            return "Hardware switch off";
                        if (!root.adapterAvailable)
                            return "Bluetooth unavailable";
                        if (root.powerBusy)
                            return root.powered ? "Turning off…" : "Turning on…";
                        return root.powered ? "Bluetooth is on" : "Bluetooth is off";
                    }
                    font.bold: true
                    customSize: Constants.sizeMd + 1
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.powered && root.scanning
                    implicitWidth: scanPillLbl.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: height / 2
                    color: Chrome.accentTint

                    ThemedText {
                        id: scanPillLbl
                        anchors.centerIn: parent
                        text: "SCANNING"
                        customSize: Constants.sizeXs
                        font.bold: true
                        color: Theme.accent
                    }
                }
            }

            ThemedText {
                text: {
                    if (root.hardBlocked)
                        return "Enable the physical Bluetooth switch to use it";
                    if (!root.adapterAvailable)
                        return "Check BlueZ and the Bluetooth adapter";
                    if (root.powered) {
                        const prefix = root.adapterName !== "" ? (root.adapterName + " · ") : "";
                        return prefix + root.connectedCount + " connected · " + root.pairedCount + " paired";
                    }
                    return "Turn Bluetooth on to connect or discover devices";
                }
                color: Theme.muted
                customSize: Constants.sizeXs + 2
                font.features: ({ "tnum": 1 })
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        // Animated Bluetooth power toggle matching Wi-Fi & Hotspot
        Rectangle {
            visible: root.adapterAvailable && !root.hardBlocked
            Layout.preferredWidth: 46
            Layout.preferredHeight: 26
            radius: height / 2
            color: root.powered ? Theme.accent : Theme.bgTertiary
            border.width: root.powered ? 0 : Chrome.borderWidth
            border.color: Chrome.borderColor
            opacity: root.powerBusy ? 0.5 : 1

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            Rectangle {
                width: 20
                height: 20
                radius: 10
                anchors.verticalCenter: parent.verticalCenter
                x: root.powered ? parent.width - width - 3 : 3
                color: root.powered ? Theme.bg : Theme.muted

                Behavior on x {
                    NumberAnimation {
                        duration: Constants.animFast
                        easing.type: Easing.OutCubic
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: !root.powerBusy
                onClicked: root.powerRequested()
            }
        }
    }
}
