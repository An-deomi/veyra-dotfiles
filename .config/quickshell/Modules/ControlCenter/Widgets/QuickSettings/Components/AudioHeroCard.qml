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

    cardRadius: Tokens.radiusLg
    contentPadding: 10
    backgroundColor: root.activeUnmuted ? Tokens.surfaceAccentWarm : Tokens.surface1
    borderColor: root.activeUnmuted ? Tokens.outlineActive : Tokens.outlineSubtle

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeSm

        Rectangle {
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            radius: Tokens.radiusMd
            color: root.activeUnmuted ? Tokens.accent : Tokens.surface2
            border.width: Tokens.outlineWidth
            border.color: root.activeUnmuted ? Tokens.outlineContrast : Tokens.outlineSubtle

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: root.isOut
                    ? ((root.muted || root.volumePercent === 0) ? "pixel-volume-off" : "pixel-volume")
                    : (root.muted ? "pixel-mic-off" : "pixel-mic")
                crisp: true
                iconSize: 19
                flat: true
                iconColor: root.activeUnmuted ? Tokens.surface0 : Tokens.textMuted
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            spacing: 1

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
                    customSize: Constants.sizeSm + 2
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.deviceAvailable
                    readonly property bool boosted: root.isOut && !root.muted && root.volumePercent > 100
                    implicitWidth: volText.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: Tokens.radiusPill
                    color: boosted ? Tokens.dangerTint : Tokens.surfaceAccentStrong
                    border.width: Tokens.outlineWidth
                    border.color: boosted ? Tokens.danger : Tokens.outlineActive

                    ThemedText {
                        id: volText
                        anchors.centerIn: parent
                        text: root.muted ? "MUTED" : (root.volumePercent + "%")
                        customSize: Constants.sizeXs
                        font.bold: true
                        font.features: ({ "tnum": 1 })
                        color: parent.boosted ? Tokens.danger : Tokens.accent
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
                color: Tokens.textMuted
                customSize: Constants.sizeXs + 1
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        VeyraSwitch {
            compact: true
            checked: root.activeUnmuted
            enabled: root.deviceAvailable
            onToggled: root.muteToggled()
        }
    }
}
