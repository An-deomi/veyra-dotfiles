import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

ColumnLayout {
    id: root

    property bool hotspotActive: false
    property bool busy: false
    property string ssid: ""
    property bool hasPassword: false
    property string interfaceSummary: ""
    property string selectedWifiInterface: ""
    property int clientCount: 0
    property string uptimeLabel: "—"
    property string bandLabel: "—"
    property string speedDownLabel: "0 B/s"
    property string speedUpLabel: "0 B/s"
    property string totalDataLabel: "0 B"
    property bool qrAvailable: false
    property bool qrOpen: false
    property bool qrLoading: false
    property string qrSource: ""
    property string qrError: ""
    property bool passwordCopied: false

    signal copyPasswordRequested()
    signal toggleQrRequested()
    signal viewDevicesRequested()

    spacing: Constants.sizeSm

    // Live metrics grid (2x2 when active, compact 1x2 when idle)
    Card {
        Layout.fillWidth: true
        cardRadius: Chrome.radiusLg
        contentPadding: Constants.sizeMd
        backgroundColor: Theme.bgSecondary
        borderColor: Chrome.borderColor

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeSm

            RowLayout {
                Layout.fillWidth: true
                ThemedText {
                    text: "SESSION METRICS"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Theme.muted
                    Layout.fillWidth: true
                }
                ThemedText {
                    visible: root.hotspotActive
                    text: root.totalDataLabel + " total"
                    customSize: Constants.sizeXs + 1
                    color: Theme.muted
                    font.features: ({ "tnum": 1 })
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: Constants.sizeXs
                columnSpacing: Constants.sizeXs

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Chrome.radiusMd
                    color: Theme.bgTertiary

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Constants.sizeSm
                        spacing: 1
                        ThemedText {
                            text: "DEVICES"
                            customSize: Constants.sizeXs
                            font.bold: true
                            font.letterSpacing: 0.6
                            color: Theme.muted
                        }
                        ThemedText {
                            text: String(root.clientCount)
                            customSize: Constants.sizeLg
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: root.hotspotActive && root.clientCount > 0 ? Theme.accent : Theme.fg
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Chrome.radiusMd
                    color: Theme.bgTertiary

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Constants.sizeSm
                        spacing: 1
                        ThemedText {
                            text: root.hotspotActive ? "UPTIME" : "STATUS"
                            customSize: Constants.sizeXs
                            font.bold: true
                            font.letterSpacing: 0.6
                            color: Theme.muted
                        }
                        ThemedText {
                            text: root.hotspotActive ? root.uptimeLabel : (root.busy ? "Starting…" : "Idle")
                            customSize: Constants.sizeLg
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: Theme.fg
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                Rectangle {
                    visible: root.hotspotActive
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Chrome.radiusMd
                    color: Theme.bgTertiary

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Constants.sizeSm
                        spacing: 1
                        RowLayout {
                            spacing: 4
                            SvgIcon { icon: "download"; iconSize: 12; flat: true; iconColor: Theme.accent }
                            ThemedText {
                                text: "CLIENT DOWN"
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.letterSpacing: 0.5
                                color: Theme.muted
                            }
                        }
                        ThemedText {
                            text: root.speedDownLabel
                            customSize: Constants.sizeMd
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: Theme.fg
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                Rectangle {
                    visible: root.hotspotActive
                    Layout.fillWidth: true
                    Layout.preferredHeight: 58
                    radius: Chrome.radiusMd
                    color: Theme.bgTertiary

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Constants.sizeSm
                        spacing: 1
                        RowLayout {
                            spacing: 4
                            SvgIcon { icon: "upload"; iconSize: 12; flat: true; iconColor: Theme.muted }
                            ThemedText {
                                text: "CLIENT UP"
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.letterSpacing: 0.5
                                color: Theme.muted
                            }
                        }
                        ThemedText {
                            text: root.speedUpLabel
                            customSize: Constants.sizeMd
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: Theme.fg
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }

    // Network identity, quick share (QR + Copy Password), and device shortcut
    Card {
        Layout.fillWidth: true
        cardRadius: Chrome.radiusLg
        contentPadding: Constants.sizeMd
        backgroundColor: Theme.bgSecondary
        borderColor: Chrome.borderColor

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeSm

            RowLayout {
                Layout.fillWidth: true
                ThemedText {
                    text: "NETWORK"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Theme.muted
                    Layout.fillWidth: true
                }
                Rectangle {
                    implicitWidth: livePillRow.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: height / 2
                    color: root.hotspotActive ? Chrome.accentTint : Theme.bgTertiary

                    RowLayout {
                        id: livePillRow
                        anchors.centerIn: parent
                        spacing: 5
                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: root.hotspotActive ? Theme.accent : Theme.muted
                        }
                        ThemedText {
                            text: root.hotspotActive ? "LIVE" : "IDLE"
                            customSize: Constants.sizeXs
                            font.bold: true
                            color: root.hotspotActive ? Theme.accent : Theme.muted
                        }
                    }
                }
            }

            ThemedText {
                text: root.ssid || "No network name set"
                customSize: Constants.sizeLg
                font.bold: true
                color: Theme.fg
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            ThemedText {
                text: root.interfaceSummary || (root.selectedWifiInterface ? "Broadcast adapter: " + root.selectedWifiInterface : "Choose a Wi-Fi adapter in Settings")
                customSize: Constants.sizeXs + 2
                color: Theme.muted
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            // Quick share buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs
                visible: root.ssid !== "" && root.hasPassword

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: Chrome.radiusMd
                    color: root.passwordCopied ? Chrome.accentTint : Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: root.passwordCopied ? Theme.accent : Chrome.borderColor

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        SvgIcon {
                            icon: root.passwordCopied ? "check" : "clipboard"
                            iconSize: 14
                            flat: true
                            iconColor: root.passwordCopied ? Theme.accent : Theme.fg
                        }
                        ThemedText {
                            text: root.passwordCopied ? "Copied" : "Copy password"
                            customSize: Constants.sizeXs + 2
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
                    visible: root.qrAvailable
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: Chrome.radiusMd
                    color: root.qrOpen ? Chrome.accentTint : Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: root.qrOpen ? Theme.accent : Chrome.borderColor

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        SvgIcon {
                            icon: "wifi"
                            iconSize: 14
                            flat: true
                            iconColor: root.qrOpen ? Theme.accent : Theme.fg
                        }
                        ThemedText {
                            text: root.qrOpen ? "Hide QR" : "Share QR"
                            customSize: Constants.sizeXs + 2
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
            }

            // Expandable scannable Wi-Fi QR frame
            Rectangle {
                visible: root.qrOpen
                Layout.fillWidth: true
                implicitHeight: qrCol.implicitHeight + Constants.sizeMd * 2
                radius: Chrome.radiusMd
                color: Theme.bgTertiary
                border.width: Chrome.borderWidth
                border.color: Chrome.borderColor

                ColumnLayout {
                    id: qrCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Constants.sizeMd
                    spacing: Constants.sizeXs

                    // High-contrast light quiet-zone ensures phone cameras scan reliably on dark glass.
                    Rectangle {
                        visible: root.qrSource !== "" && !root.qrLoading
                        Layout.alignment: Qt.AlignHCenter
                        width: 172
                        height: 172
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
                        customSize: Constants.sizeXs + 2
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

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 36
                radius: Chrome.radiusMd
                color: Theme.bgTertiary
                border.width: Chrome.borderWidth
                border.color: Chrome.borderColor

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Constants.sizeMd
                    anchors.rightMargin: Constants.sizeSm
                    ThemedText {
                        text: "View connected devices"
                        color: Theme.fg
                        customSize: Constants.sizeXs + 2
                        Layout.fillWidth: true
                    }
                    SvgIcon {
                        icon: "chevron-right"
                        iconSize: 16
                        flat: true
                        iconColor: Theme.muted
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.viewDevicesRequested()
                }
            }
        }
    }
}
