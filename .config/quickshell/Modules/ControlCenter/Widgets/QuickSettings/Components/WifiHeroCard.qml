import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Card {
    id: root

    property bool radioOn: false
    property bool connected: false
    property string ssid: ""
    property string ipAddress: ""
    property string bandLabel: ""
    property int signalStrength: 0
    property bool canShare: false
    property bool qrAvailable: false
    property bool qrOpen: false
    property bool qrLoading: false
    property string qrSource: ""
    property string qrError: ""
    property bool passwordCopied: false

    signal powerToggled()
    signal disconnectRequested()
    signal copyPasswordRequested()
    signal toggleQrRequested()

    function signalIcon() {
        if (!root.radioOn)
            return "pixel-wifi-off";
        return "pixel-wifi";
    }

    cardRadius: Tokens.radiusLg
    contentPadding: 10
    backgroundColor: root.radioOn && root.connected ? Tokens.surfaceAccentWarm : Tokens.surface1
    borderColor: root.radioOn && root.connected ? Tokens.outlineActive : Tokens.outlineSubtle

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            Rectangle {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                radius: Tokens.radiusMd
                color: root.radioOn && root.connected ? Tokens.accent : Tokens.surface2
                border.width: Tokens.outlineWidth
                border.color: root.radioOn && root.connected ? Tokens.outlineContrast : Tokens.outlineSubtle

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }
                }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.signalIcon()
                    iconSize: 19
                    flat: true
                    iconColor: root.radioOn && root.connected ? Tokens.surface0 : (root.radioOn ? Tokens.accent : Tokens.textMuted)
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
                        text: !root.radioOn
                            ? "Wi-Fi is off"
                            : (root.connected ? (root.ssid || "Connected") : "Not connected")
                        font.bold: true
                        customSize: Constants.sizeSm + 2
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        visible: root.radioOn && root.connected && root.bandLabel !== ""
                        implicitWidth: bandLbl.implicitWidth + Constants.sizeSm * 2
                        implicitHeight: 20
                        radius: height / 2
                        color: Tokens.surfaceAccentStrong
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        ThemedText {
                            id: bandLbl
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
                        if (!root.radioOn)
                            return "Turn Wi-Fi on to scan nearby networks";
                        if (!root.connected)
                            return "Select a network below to connect";
                        let parts = [];
                        if (root.ipAddress)
                            parts.push(root.ipAddress);
                        if (root.signalStrength > 0)
                            parts.push(root.signalStrength + "% signal");
                        return parts.length > 0 ? parts.join(" · ") : "Connected";
                    }
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    font.features: ({ "tnum": 1 })
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            VeyraSwitch {
                compact: true
                checked: root.radioOn
                onToggled: root.powerToggled()
            }
        }

        // Quick action pills when connected
        RowLayout {
            visible: root.radioOn && root.connected
            Layout.fillWidth: true
            spacing: 6

            Item {
                visible: root.canShare
                Layout.fillWidth: true
                implicitHeight: 30

                HoverHandler { id: copyHeroHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: copyHeroTap; onTapped: root.copyPasswordRequested() }

                Rectangle {
                    x: 0; y: 2
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0; y: copyHeroTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: root.passwordCopied ? Tokens.surfaceAccentWarm : (copyHeroHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2)
                    border.width: Tokens.outlineWidth
                    border.color: root.passwordCopied || copyHeroHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 5
                        SvgIcon {
                            icon: root.passwordCopied ? "pixel-check" : "pixel-copy"
                            iconSize: 13
                            flat: true
                            iconColor: root.passwordCopied || copyHeroHover.hovered ? Tokens.accent : Tokens.textPrimary
                        }
                        ThemedText {
                            text: root.passwordCopied ? "Copied" : "Copy pass"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            color: root.passwordCopied || copyHeroHover.hovered ? Tokens.accent : Tokens.textPrimary
                        }
                    }
                }
            }

            Item {
                visible: root.canShare && root.qrAvailable
                Layout.fillWidth: true
                implicitHeight: 30

                HoverHandler { id: qrHeroHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: qrHeroTap; onTapped: root.toggleQrRequested() }

                Rectangle {
                    x: 0; y: 2
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0; y: qrHeroTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: root.qrOpen || qrHeroHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: root.qrOpen || qrHeroHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 5
                        SvgIcon {
                            icon: "pixel-wifi"
                            iconSize: 13
                            flat: true
                            iconColor: root.qrOpen || qrHeroHover.hovered ? Tokens.accent : Tokens.textPrimary
                        }
                        ThemedText {
                            text: root.qrOpen ? "Hide QR" : "Share QR"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            color: root.qrOpen || qrHeroHover.hovered ? Tokens.accent : Tokens.textPrimary
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: !root.canShare
                implicitWidth: discLbl.implicitWidth + Constants.sizeMd * 2
                implicitHeight: 30

                HoverHandler { id: discHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { id: discTap; onTapped: root.disconnectRequested() }

                Rectangle {
                    x: 0; y: 2
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0; y: discTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusMd
                    color: discHover.hovered ? Tokens.surfaceDangerStrong : Tokens.dangerTint
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.danger

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                    ThemedText {
                        id: discLbl
                        anchors.centerIn: parent
                        text: "Disconnect"
                        customSize: Constants.sizeXs + 1
                        font.bold: true
                        color: Tokens.danger
                    }
                }
            }
        }

        // Expandable Wi-Fi QR frame
        Rectangle {
            visible: root.radioOn && root.connected && root.qrOpen
            Layout.fillWidth: true
            implicitHeight: wifiQrCol.implicitHeight + Constants.sizeMd * 2
            radius: Tokens.radiusMd
            color: Tokens.surface2
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineSubtle

            ColumnLayout {
                id: wifiQrCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Constants.sizeMd
                spacing: Constants.sizeXs

                Rectangle {
                    visible: root.qrSource !== "" && !root.qrLoading
                    Layout.alignment: Qt.AlignHCenter
                    width: 144
                    height: 144
                    radius: Tokens.radiusMd
                    color: Qt.rgba(0.98, 0.98, 0.98, 1)
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineStrong

                    Image {
                        anchors.fill: parent
                        anchors.margins: 8
                        source: root.qrSource
                        fillMode: Image.PreserveAspectFit
                        cache: false
                        smooth: false
                    }
                }

                ThemedText {
                    visible: root.qrLoading
                    text: "Generating QR code…"
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 2
                    Layout.alignment: Qt.AlignHCenter
                }

                ThemedText {
                    visible: root.qrError !== ""
                    text: root.qrError
                    color: Tokens.danger
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.qrSource !== "" && !root.qrLoading
                    text: "Scan with your phone camera to join " + root.ssid
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }
            }
        }
    }
}
