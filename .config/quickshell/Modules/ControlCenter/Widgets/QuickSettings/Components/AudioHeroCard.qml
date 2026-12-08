import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Card {
    id: root

    property bool isOut: true
    property bool deviceAvailable: false
    property string deviceName: ""
    property int volumePercent: 0
    property bool muted: false
    property int streamCount: 0
    readonly property bool activeUnmuted: deviceAvailable && !muted

    signal muteToggled()

    cardRadius: Chrome.radiusXl
    contentPadding: Constants.sizeMd
    backgroundColor: root.activeUnmuted ? Theme.bgAccent : Theme.bgSecondary
    borderColor: root.activeUnmuted ? Chrome.accentTintStrong : Chrome.borderColor

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeMd

        Rectangle {
            Layout.preferredWidth: 50
            Layout.preferredHeight: 50
            radius: Chrome.radiusLg
            color: root.activeUnmuted ? Theme.accent : Theme.bgTertiary
            border.width: root.activeUnmuted ? 0 : Chrome.borderWidth
            border.color: Chrome.borderColor

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: root.isOut
                    ? ((root.muted || root.volumePercent === 0) ? "volume-off" : "volume")
                    : (root.muted ? "microphone-off" : "microphone")
                iconSize: 22
                flat: true
                iconColor: root.activeUnmuted ? Theme.bg : Theme.muted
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
                    text: !root.deviceAvailable
                        ? (root.isOut ? "No output device" : "No microphone")
                        : (root.muted
                            ? (root.isOut ? "Output muted" : "Microphone muted")
                            : (root.isOut ? "Audio output" : "Microphone input"))
                    font.bold: true
                    customSize: Constants.sizeMd + 1
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.deviceAvailable
                    readonly property bool boosted: root.isOut && !root.muted && root.volumePercent > 100
                    implicitWidth: volText.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: height / 2
                    color: boosted ? Chrome.attentionTint : Chrome.accentTint

                    ThemedText {
                        id: volText
                        anchors.centerIn: parent
                        text: root.muted ? "MUTED" : (root.volumePercent + "%")
                        customSize: Constants.sizeXs
                        font.bold: true
                        font.features: ({ "tnum": 1 })
                        color: parent.boosted ? Chrome.attention : Theme.accent
                    }
                }
            }

            ThemedText {
                text: {
                    if (!root.deviceAvailable)
                        return root.isOut ? "Connect speakers or headphones" : "Connect an audio input device";
                    const name = root.deviceName || "Default device";
                    if (root.streamCount > 0)
                        return name + " · " + root.streamCount + (root.streamCount === 1 ? " active stream" : " active streams");
                    return name;
                }
                color: Theme.muted
                customSize: Constants.sizeXs + 1
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Rectangle {
            Layout.preferredWidth: 46
            Layout.preferredHeight: 26
            radius: height / 2
            color: root.activeUnmuted ? Theme.accent : Theme.bgTertiary
            border.width: root.activeUnmuted ? 0 : Chrome.borderWidth
            border.color: Chrome.borderColor
            opacity: root.deviceAvailable ? 1 : 0.45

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
                x: root.activeUnmuted ? parent.width - width - 3 : 3
                color: root.activeUnmuted ? Theme.bg : Theme.muted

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
                enabled: root.deviceAvailable
                onClicked: root.muteToggled()
            }
        }
    }
}
