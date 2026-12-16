import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

GridLayout {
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

    columns: width >= 480 ? 2 : 1
    columnSpacing: 8
    rowSpacing: 8

    // Left Bento card: 2x2 session metrics
    Card {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.fillHeight: root.columns > 1
        cardRadius: Tokens.radiusLg
        contentPadding: 10
        backgroundColor: Tokens.surface1
        borderColor: Tokens.outlineSubtle

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeXs

            RowLayout {
                Layout.fillWidth: true

                ThemedText {
                    text: "SESSION METRICS"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Tokens.textMuted
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.hotspotActive
                    text: root.totalDataLabel + " total"
                    customSize: Constants.sizeXs
                    color: Tokens.textMuted
                    font.features: ({ "tnum": 1 })
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 2
                rowSpacing: 6
                columnSpacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 48
                    radius: Tokens.radiusMd
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 1

                        ThemedText {
                            text: "DEVICES"
                            customSize: Constants.sizeXs
                            font.bold: true
                            font.letterSpacing: 0.5
                            color: Tokens.textMuted
                        }

                        ThemedText {
                            text: String(root.clientCount)
                            customSize: Constants.sizeMd + 1
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: root.hotspotActive && root.clientCount > 0 ? Tokens.accent : Tokens.textPrimary
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 48
                    radius: Tokens.radiusMd
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 1

                        ThemedText {
                            text: root.hotspotActive ? "UPTIME" : "STATUS"
                            customSize: Constants.sizeXs
                            font.bold: true
                            font.letterSpacing: 0.5
                            color: Tokens.textMuted
                        }

                        ThemedText {
                            text: root.hotspotActive ? root.uptimeLabel : (root.busy ? "Starting…" : "Idle")
                            customSize: Constants.sizeMd + 1
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 48
                    radius: Tokens.radiusMd
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 1

                        RowLayout {
                            spacing: 4

                            SvgIcon {
                                visible: root.hotspotActive
                                icon: "pixel-download"
                                crisp: true
                                iconSize: 11
                                flat: true
                                iconColor: Tokens.accent
                            }

                            ThemedText {
                                text: root.hotspotActive ? "DOWN" : "BAND"
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.letterSpacing: 0.5
                                color: Tokens.textMuted
                            }
                        }

                        ThemedText {
                            text: root.hotspotActive ? root.speedDownLabel : (root.bandLabel || "Auto")
                            customSize: Constants.sizeSm + 1
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 48
                    radius: Tokens.radiusMd
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 7
                        spacing: 1

                        RowLayout {
                            spacing: 4

                            SvgIcon {
                                visible: root.hotspotActive
                                icon: "pixel-upload"
                                crisp: true
                                iconSize: 11
                                flat: true
                                iconColor: Tokens.textMuted
                            }

                            ThemedText {
                                text: root.hotspotActive ? "UP" : "ADAPTER"
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.letterSpacing: 0.5
                                color: Tokens.textMuted
                            }
                        }

                        ThemedText {
                            text: root.hotspotActive ? root.speedUpLabel : (root.selectedWifiInterface || "Auto")
                            customSize: Constants.sizeSm + 1
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }
    }

    // Right Bento card: Network identity, quick share & device shortcut
    Card {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.fillHeight: root.columns > 1
        cardRadius: Tokens.radiusLg
        contentPadding: 10
        backgroundColor: Tokens.surface1
        borderColor: Tokens.outlineSubtle

        ColumnLayout {
            anchors.fill: parent
            spacing: 6

            RowLayout {
                Layout.fillWidth: true

                ThemedText {
                    text: "NETWORK"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Tokens.textMuted
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: livePillRow.implicitWidth + Constants.sizeSm * 2
                    implicitHeight: 20
                    radius: height / 2
                    color: root.hotspotActive ? Tokens.surfaceAccentWarm : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: root.hotspotActive ? Tokens.outlineActive : Tokens.outlineSubtle

                    RowLayout {
                        id: livePillRow

                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: root.hotspotActive ? Tokens.accent : Tokens.textMuted
                        }

                        ThemedText {
                            text: root.hotspotActive ? "LIVE" : "IDLE"
                            customSize: Constants.sizeXs
                            font.bold: true
                            color: root.hotspotActive ? Tokens.accent : Tokens.textMuted
                        }
                    }
                }
            }

            ThemedText {
                text: root.ssid || "No network name set"
                customSize: Constants.sizeMd + 1
                font.bold: true
                color: Tokens.textPrimary
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            ThemedText {
                text: root.interfaceSummary || (root.selectedWifiInterface ? "Adapter: " + root.selectedWifiInterface : "Choose adapter in Settings")
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                elide: Text.ElideRight
                maximumLineCount: 1
                Layout.fillWidth: true
            }

            Item {
                visible: root.columns > 1
                Layout.fillHeight: root.columns > 1
                Layout.minimumHeight: 0
            }

            // Quick share buttons
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: root.ssid !== "" && root.hasPassword

                Item {
                    Layout.fillWidth: true
                    implicitHeight: 32

                    HoverHandler {
                        id: hsCopyHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        id: hsCopyTap
                        onTapped: root.copyPasswordRequested()
                    }

                    Rectangle {
                        x: 0
                        y: 2
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: hsCopyTap.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: root.passwordCopied || hsCopyHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: root.passwordCopied || hsCopyHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                        Behavior on y {
                            NumberAnimation {
                                duration: Tokens.pressDuration
                                easing.type: Easing.OutCubic
                            }
                        }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            SvgIcon {
                                icon: root.passwordCopied ? "pixel-check" : "pixel-copy"
                                crisp: true
                                iconSize: 13
                                flat: true
                                iconColor: root.passwordCopied || hsCopyHover.hovered ? Tokens.accent : Tokens.textPrimary
                            }

                            ThemedText {
                                text: root.passwordCopied ? "Copied" : "Copy"
                                customSize: Constants.sizeXs + 1
                                font.bold: true
                                color: root.passwordCopied || hsCopyHover.hovered ? Tokens.accent : Tokens.textPrimary
                            }
                        }
                    }
                }

                Item {
                    visible: root.qrAvailable
                    Layout.fillWidth: true
                    implicitHeight: 32

                    HoverHandler {
                        id: hsQrHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    TapHandler {
                        id: hsQrTap
                        onTapped: root.toggleQrRequested()
                    }

                    Rectangle {
                        x: 0
                        y: 2
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: hsQrTap.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: root.qrOpen || hsQrHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: root.qrOpen || hsQrHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                        Behavior on y {
                            NumberAnimation {
                                duration: Tokens.pressDuration
                                easing.type: Easing.OutCubic
                            }
                        }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            SvgIcon {
                                icon: "pixel-hotspot"
                                crisp: true
                                iconSize: 13
                                flat: true
                                iconColor: root.qrOpen || hsQrHover.hovered ? Tokens.accent : Tokens.textPrimary
                            }

                            ThemedText {
                                text: root.qrOpen ? "Hide QR" : "Share QR"
                                customSize: Constants.sizeXs + 1
                                font.bold: true
                                color: root.qrOpen || hsQrHover.hovered ? Tokens.accent : Tokens.textPrimary
                            }
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                implicitHeight: 32

                HoverHandler {
                    id: viewDevHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    id: viewDevTap
                    onTapped: root.viewDevicesRequested()
                }

                Rectangle {
                    x: 0
                    y: 2
                    width: parent.width
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: viewDevTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width
                    height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: viewDevHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: viewDevHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on y {
                        NumberAnimation {
                            duration: Tokens.pressDuration
                            easing.type: Easing.OutCubic
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Constants.sizeSm
                        anchors.rightMargin: Constants.sizeXs

                        ThemedText {
                            text: "Devices (" + root.clientCount + ")"
                            color: viewDevHover.hovered ? Tokens.accent : Tokens.textPrimary
                            font.bold: true
                            customSize: Constants.sizeXs + 1
                            Layout.fillWidth: true
                        }

                        SvgIcon {
                            icon: "pixel-chevron-right"
                            crisp: true
                            iconSize: 14
                            flat: true
                            iconColor: viewDevHover.hovered ? Tokens.accent : Tokens.textMuted
                        }
                    }
                }
            }
        }
    }

    // Full-span expandable Wi-Fi QR frame
    Card {
        visible: root.qrOpen
        Layout.columnSpan: root.columns
        Layout.fillWidth: true
        cardRadius: Tokens.radiusLg
        contentPadding: 10
        backgroundColor: Tokens.surface1
        borderColor: Tokens.outlineActive

        ColumnLayout {
            id: qrCol

            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeXs

            // High-contrast light quiet-zone ensures phone cameras scan reliably on dark glass.
            Rectangle {
                visible: root.qrSource !== "" && !root.qrLoading
                Layout.alignment: Qt.AlignHCenter
                width: 148
                height: 148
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
                customSize: Constants.sizeXs + 2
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
