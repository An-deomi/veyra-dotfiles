import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool windowOpen: true
    property int maxContentWidth: 1000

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
                    icon: audioPage.outMuted ? "pixel-volume-off" : "pixel-volume"
                    label: "OUTPUT VOLUME"
                    value: audioPage.outMuted ? "Muted" : audioPage.outVolume + "%"
                    detail: (audioPage.isOut && audioPage.currentDeviceDesc !== "") ? audioPage.currentDeviceDesc : "Default output sink"
                    active: !audioPage.outMuted
                    attention: audioPage.outMuted
                }

                BentoStatTile {
                    icon: (AudioService.micMuted || !AudioService.hasPhysicalMic) ? "pixel-mic-off" : "pixel-mic"
                    label: "MICROPHONE"
                    value: AudioService.hasPhysicalMic ? (AudioService.micMuted ? "Muted" : AudioService.micVolume + "%") : "Unavailable"
                    detail: AudioService.hasPhysicalMic ? "Default input source" : "No physical input"
                    active: AudioService.hasPhysicalMic && !AudioService.micMuted
                }

                BentoStatTile {
                    icon: "pixel-music"
                    label: "STREAMS & DEVICES"
                    value: audioPage.trackedPipewireStreams.length + (audioPage.trackedPipewireStreams.length === 1 ? " stream" : " streams")
                    detail: (audioPage.isOut ? "Outputs view" : "Inputs view") + " · " + audioPage.devices.length + " devices"
                }
            }

            BentoCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                fillBody: true
                showHeaderDivider: true
                eyebrow: "AUDIO ROUTING"
                title: "Outputs, Inputs & Streams"
                icon: "pixel-volume"

                headerActions: [
                    VeyraButton {
                        text: "Refresh"
                        implicitHeight: 30
                        onClicked: {
                            audioPage.refresh();
                            AudioService.updateMicStatus();
                        }
                    }
                ]

                AudioPage {
                    id: audioPage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    isOpen: root.windowOpen
                }
            }
        }
    }
}
