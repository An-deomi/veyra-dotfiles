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

    cardRadius: Tokens.radiusLg
    contentPadding: 10
    backgroundColor: root.hotspotActive ? Tokens.surfaceAccentWarm : Tokens.surface1
    borderColor: root.hotspotActive ? Tokens.outlineActive : Tokens.outlineSubtle

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeSm

        Rectangle {
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            radius: Tokens.radiusMd
            color: root.hotspotActive ? Tokens.accent : Tokens.surface2
            border.width: Tokens.outlineWidth
            border.color: root.hotspotActive ? Tokens.outlineContrast : Tokens.outlineSubtle

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: root.hotspotActive ? "pixel-hotspot" : (root.backendAvailable ? "pixel-wifi-off" : "pixel-warning")
                iconSize: 19
                flat: true
                iconColor: root.hotspotActive ? Tokens.surface0 : (root.backendAvailable ? Tokens.textMuted : Tokens.danger)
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
                    text: root.hotspotActive ? "Hotspot is on" : (root.busy ? "Working…" : "Hotspot is off")
                    font.bold: true
                    customSize: Constants.sizeSm + 2
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.hotspotActive && root.bandLabel !== ""
                    implicitWidth: bandText.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: height / 2
                    color: Tokens.surfaceAccentStrong
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    ThemedText {
                        id: bandText
                        anchors.centerIn: parent
                        text: root.bandLabel
                        customSize: Constants.sizeXs
                        font.bold: true
                        color: Tokens.accent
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
                color: Tokens.textMuted
                customSize: Constants.sizeXs + 1
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        VeyraSwitch {
            compact: true
            checked: root.hotspotActive
            enabled: !root.busy && (root.hotspotActive || root.backendAvailable)
            onToggled: root.toggleRequested()
        }
    }
}
