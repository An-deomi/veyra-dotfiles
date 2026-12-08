import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Card {
    id: root

    property bool hotspotActive: false
    property bool busy: false
    property bool backendAvailable: false
    property string ssid: ""
    property int clientCount: 0
    property string bandLabel: ""
    property string uptimeLabel: ""

    signal toggleRequested()

    cardRadius: Chrome.radiusXl
    contentPadding: Constants.sizeMd
    backgroundColor: root.hotspotActive ? Theme.bgAccent : Theme.bgSecondary
    borderColor: root.hotspotActive ? Chrome.accentTintStrong : Chrome.borderColor

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeMd

        Rectangle {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 50
            radius: Chrome.radiusLg
            color: root.hotspotActive ? Theme.accent : Theme.bgTertiary
            border.width: root.hotspotActive ? 0 : Chrome.borderWidth
            border.color: Chrome.borderColor

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: root.hotspotActive ? "wifi" : (root.backendAvailable ? "wifi-off" : "warning")
                iconSize: 22
                flat: true
                iconColor: root.hotspotActive ? Theme.bg : (root.backendAvailable ? Theme.muted : Chrome.attention)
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
                    text: root.hotspotActive ? "Hotspot is on" : (root.busy ? "Working…" : "Hotspot is off")
                    font.bold: true
                    customSize: Constants.sizeMd + 1
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.hotspotActive && root.bandLabel !== ""
                    implicitWidth: bandText.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: height / 2
                    color: Chrome.accentTint

                    ThemedText {
                        id: bandText
                        anchors.centerIn: parent
                        text: root.bandLabel
                        customSize: Constants.sizeXs
                        font.bold: true
                        color: Theme.accent
                    }
                }
            }

            ThemedText {
                text: {
                    if (root.hotspotActive) {
                        const devs = root.clientCount === 1 ? "1 device" : root.clientCount + " devices";
                        return root.uptimeLabel ? (devs + " · " + root.uptimeLabel) : devs;
                    }
                    if (!root.backendAvailable)
                        return "Hotspot service unavailable";
                    return root.ssid ? ("Ready · " + root.ssid) : "Ready when you are";
                }
                color: Theme.muted
                customSize: Constants.sizeXs + 2
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Rectangle {
            Layout.preferredWidth: 46
            Layout.preferredHeight: 26
            radius: height / 2
            color: root.hotspotActive ? Theme.accent : Theme.bgTertiary
            border.width: root.hotspotActive ? 0 : Chrome.borderWidth
            border.color: Chrome.borderColor
            opacity: root.busy || (!root.hotspotActive && !root.backendAvailable) ? 0.5 : 1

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
                x: root.hotspotActive ? parent.width - width - 3 : 3
                color: root.hotspotActive ? Theme.bg : Theme.muted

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
                enabled: !root.busy && (root.hotspotActive || root.backendAvailable)
                onClicked: root.toggleRequested()
            }
        }
    }
}
