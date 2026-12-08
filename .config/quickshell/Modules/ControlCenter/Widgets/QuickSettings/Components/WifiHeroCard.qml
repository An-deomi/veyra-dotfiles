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
            return "wifi-off";
        if (!root.connected)
            return "wifi";
        if (root.signalStrength <= 25)
            return "wifi-0";
        if (root.signalStrength <= 50)
            return "wifi-1";
        if (root.signalStrength <= 75)
            return "wifi-2";
        return "wifi";
    }

    cardRadius: Chrome.radiusXl
    contentPadding: Constants.sizeMd
    backgroundColor: root.radioOn && root.connected ? Theme.bgAccent : Theme.bgSecondary
    borderColor: root.radioOn && root.connected ? Chrome.accentTintStrong : Chrome.borderColor

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeSm

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeMd

            Rectangle {
                Layout.preferredWidth: 50
                Layout.preferredHeight: 50
                radius: Chrome.radiusLg
                color: root.radioOn && root.connected ? Theme.accent : Theme.bgTertiary
                border.width: root.radioOn && root.connected ? 0 : Chrome.borderWidth
                border.color: Chrome.borderColor

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }
                }

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.signalIcon()
                    iconSize: 22
                    flat: true
                    iconColor: root.radioOn && root.connected ? Theme.bg : (root.radioOn ? Theme.accent : Theme.muted)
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
                        text: !root.radioOn
                            ? "Wi-Fi is off"
                            : (root.connected ? (root.ssid || "Connected") : "Not connected")
                        font.bold: true
                        customSize: Constants.sizeMd + 1
                        color: Theme.fg
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        visible: root.radioOn && root.connected && root.bandLabel !== ""
                        implicitWidth: bandLbl.implicitWidth + Constants.sizeSm * 2
                        implicitHeight: 20
                        radius: height / 2
                        color: Chrome.accentTint

                        ThemedText {
                            id: bandLbl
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
                    color: Theme.muted
                    customSize: Constants.sizeXs + 2
                    font.features: ({ "tnum": 1 })
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            // Animated Wi-Fi radio switch
            Rectangle {
                Layout.preferredWidth: 46
                Layout.preferredHeight: 26
                radius: height / 2
                color: root.radioOn ? Theme.accent : Theme.bgTertiary
                border.width: root.radioOn ? 0 : Chrome.borderWidth
                border.color: Chrome.borderColor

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
                    x: root.radioOn ? parent.width - width - 3 : 3
                    color: root.radioOn ? Theme.bg : Theme.muted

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
                    onClicked: root.powerToggled()
                }
            }
        }

        // Quick action pills when connected
        RowLayout {
            visible: root.radioOn && root.connected
            Layout.fillWidth: true
            spacing: Constants.sizeXs

            Rectangle {
                visible: root.canShare
                Layout.fillWidth: true
                implicitHeight: 32
                radius: Chrome.radiusMd
                color: root.passwordCopied ? Chrome.accentTint : Theme.bgSecondary
                border.width: Chrome.borderWidth
                border.color: root.passwordCopied ? Theme.accent : Chrome.borderColor

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 5
                    SvgIcon {
                        icon: root.passwordCopied ? "check" : "clipboard"
                        iconSize: 13
                        flat: true
                        iconColor: root.passwordCopied ? Theme.accent : Theme.fg
                    }
                    ThemedText {
                        text: root.passwordCopied ? "Copied" : "Copy pass"
                        customSize: Constants.sizeXs + 1
                        font.bold: root.passwordCopied
                        color: root.passwordCopied ? Theme.accent : Theme.fg
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.copyPasswordRequested()
                }
            }

            Rectangle {
                visible: root.canShare && root.qrAvailable
                Layout.fillWidth: true
                implicitHeight: 32
                radius: Chrome.radiusMd
                color: root.qrOpen ? Chrome.accentTint : Theme.bgSecondary
                border.width: Chrome.borderWidth
                border.color: root.qrOpen ? Theme.accent : Chrome.borderColor

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 5
                    SvgIcon {
                        icon: "wifi"
                        iconSize: 13
                        flat: true
                        iconColor: root.qrOpen ? Theme.accent : Theme.fg
                    }
                    ThemedText {
                        text: root.qrOpen ? "Hide QR" : "Share QR"
                        customSize: Constants.sizeXs + 1
                        font.bold: root.qrOpen
                        color: root.qrOpen ? Theme.accent : Theme.fg
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleQrRequested()
                }
            }

            Rectangle {
                Layout.fillWidth: !root.canShare
                implicitWidth: discLbl.implicitWidth + Constants.sizeMd * 2
                implicitHeight: 32
                radius: Chrome.radiusMd
                color: discHover.hovered ? Chrome.attentionTint : Theme.bgSecondary
                border.width: Chrome.borderWidth
                border.color: discHover.hovered ? Chrome.attention : Chrome.borderColor

                ThemedText {
                    id: discLbl
                    anchors.centerIn: parent
                    text: "Disconnect"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    color: Chrome.attention
                }

                HoverHandler {
                    id: discHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: root.disconnectRequested()
                }
            }
        }

        // Expandable Wi-Fi QR frame
        Rectangle {
            visible: root.radioOn && root.connected && root.qrOpen
            Layout.fillWidth: true
            implicitHeight: wifiQrCol.implicitHeight + Constants.sizeMd * 2
            radius: Chrome.radiusMd
            color: Theme.bgSecondary
            border.width: Chrome.borderWidth
            border.color: Chrome.borderColor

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
                    width: 164
                    height: 164
                    radius: Chrome.radiusMd
                    color: Qt.rgba(0.98, 0.98, 0.98, 1)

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
                    color: Theme.muted
                    customSize: Constants.sizeXs + 2
                    Layout.alignment: Qt.AlignHCenter
                }

                ThemedText {
                    visible: root.qrError !== ""
                    text: root.qrError
                    color: Chrome.attention
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.qrSource !== "" && !root.qrLoading
                    text: "Scan with your phone camera to join " + root.ssid
                    color: Theme.muted
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }
            }
        }
    }
}
