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

    cardRadius: Tokens.radiusLg
    contentPadding: 10
    backgroundColor: root.powered ? Tokens.surfaceAccentWarm : Tokens.surface1
    borderColor: root.powered ? Tokens.outlineActive : Tokens.outlineSubtle

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeSm

        Rectangle {
            Layout.preferredWidth: 38
            Layout.preferredHeight: 38
            radius: Tokens.radiusMd
            color: root.powered ? Tokens.accent : Tokens.surface2
            border.width: Tokens.outlineWidth
            border.color: root.powered ? Tokens.outlineContrast : Tokens.outlineSubtle

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: !root.adapterAvailable || root.hardBlocked
                    ? "pixel-warning"
                    : (root.powered ? "pixel-bluetooth" : "pixel-bluetooth-off")
                iconSize: 19
                flat: true
                iconColor: root.powered
                    ? Tokens.surface0
                    : (!root.adapterAvailable || root.hardBlocked ? Tokens.danger : Tokens.textMuted)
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
                    customSize: Constants.sizeSm + 2
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.powered && root.scanning
                    implicitWidth: scanPillLbl.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: height / 2
                    color: Tokens.surfaceAccentStrong
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    ThemedText {
                        id: scanPillLbl
                        anchors.centerIn: parent
                        text: "SCANNING"
                        customSize: Constants.sizeXs
                        font.bold: true
                        color: Tokens.accent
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
                color: Tokens.textMuted
                customSize: Constants.sizeXs + 1
                font.features: ({ "tnum": 1 })
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        VeyraSwitch {
            visible: root.adapterAvailable && !root.hardBlocked
            compact: true
            checked: root.powered
            enabled: !root.powerBusy
            onToggled: root.powerRequested()
        }
    }
}
