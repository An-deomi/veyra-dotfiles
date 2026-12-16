import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

ColumnLayout {
    id: root

    property bool hotspotActive: false
    property var clients: []

    function signalIconFor(dbm) {
        if (dbm === null || dbm === undefined)
            return "pixel-wifi";
        return "pixel-wifi";
    }

    function formatBytes(bytes) {
        const value = Number(bytes || 0);
        if (!Number.isFinite(value) || value <= 0)
            return "0 B";
        const units = ["B", "KB", "MB", "GB"];
        let v = value;
        let i = 0;
        while (v >= 1024 && i < units.length - 1) {
            v /= 1024;
            i += 1;
        }
        return (i === 0 ? Math.round(v) : v.toFixed(1)) + " " + units[i];
    }

    function formatDuration(sec) {
        const total = Math.max(0, Math.floor(Number(sec || 0)));
        if (total < 60)
            return total + "s";
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        return h > 0 ? (h + "h " + m + "m") : (m + "m");
    }

    spacing: Constants.sizeXs

    RowLayout {
        Layout.fillWidth: true
        ThemedText {
            text: "CONNECTED DEVICES"
            customSize: Constants.sizeXs + 1
            font.bold: true
            font.letterSpacing: 0.7
            color: Tokens.textMuted
            Layout.fillWidth: true
        }
        Rectangle {
            implicitWidth: Math.max(26, countLbl.implicitWidth + Constants.sizeSm * 2)
            implicitHeight: 20
            radius: height / 2
            color: root.clients.length > 0 ? Tokens.surfaceAccentWarm : Tokens.surface2
            border.width: Tokens.outlineWidth
            border.color: root.clients.length > 0 ? Tokens.outlineActive : Tokens.outlineSubtle
            ThemedText {
                id: countLbl
                anchors.centerIn: parent
                text: String(root.clients.length)
                customSize: Constants.sizeXs
                font.bold: true
                font.features: ({ "tnum": 1 })
                color: root.clients.length > 0 ? Tokens.accent : Tokens.textMuted
            }
        }
    }

    Card {
        visible: root.clients.length === 0
        Layout.fillWidth: true
        cardRadius: Tokens.radiusLg
        contentPadding: Constants.sizeMd
        backgroundColor: Tokens.surface1
        borderColor: Tokens.outlineSubtle

        GhostEmptyState {
            anchors.left: parent.left
            anchors.right: parent.right
            crisp: true
            icon: root.hotspotActive ? "pixel-hotspot" : "pixel-wifi-off"
            text: root.hotspotActive
                ? "Waiting for devices to join"
                : "Turn on the hotspot to see connected devices"
        }
    }

    GridLayout {
        visible: root.clients.length > 0
        Layout.fillWidth: true
        columns: width >= 480 ? 2 : 1
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
            model: root.clients
            delegate: Card {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                cardRadius: Tokens.radiusMd
                contentPadding: 10
                backgroundColor: Tokens.surface1
                borderColor: Tokens.outlineSubtle

                RowLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: Tokens.radiusSm
                        color: Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineSubtle

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: root.signalIconFor(modelData.signal)
                            crisp: true
                            iconSize: 16
                            flat: true
                            iconColor: Tokens.accent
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
                                text: modelData.name || "Unknown device"
                                font.bold: true
                                customSize: Constants.sizeSm
                                color: Tokens.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            ThemedText {
                                visible: Number(modelData.connectedSeconds || 0) > 0
                                text: root.formatDuration(modelData.connectedSeconds)
                                customSize: Constants.sizeXs + 1
                                color: Tokens.textMuted
                                font.features: ({ "tnum": 1 })
                            }
                        }

                        ThemedText {
                            text: (modelData.ip ? modelData.ip + " · " : "") + (modelData.mac || "MAC unavailable")
                            customSize: Constants.sizeXs + 1
                            color: Tokens.textMuted
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Constants.sizeXs
                            visible: (modelData.signal !== null && modelData.signal !== undefined)
                                || Number(modelData.txBytes || 0) > 0
                                || Number(modelData.rxBytes || 0) > 0

                            ThemedText {
                                visible: modelData.signal !== null && modelData.signal !== undefined
                                text: (modelData.signalQuality ? modelData.signalQuality + " · " : "") + modelData.signal + " dBm"
                                customSize: Constants.sizeXs
                                color: Tokens.textMuted
                                font.features: ({ "tnum": 1 })
                            }

                            Item { Layout.fillWidth: true }

                            ThemedText {
                                visible: Number(modelData.txBytes || 0) > 0 || Number(modelData.rxBytes || 0) > 0
                                text: "↓" + root.formatBytes(modelData.txBytes) + " ↑" + root.formatBytes(modelData.rxBytes)
                                customSize: Constants.sizeXs
                                color: Tokens.textMuted
                                font.features: ({ "tnum": 1 })
                            }
                        }
                    }
                }
            }
        }
    }
}
