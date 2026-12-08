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
            return "wifi";
        if (dbm >= -50)
            return "wifi";
        if (dbm >= -65)
            return "wifi-2";
        if (dbm >= -75)
            return "wifi-1";
        return "wifi-0";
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

    spacing: Constants.sizeSm

    RowLayout {
        Layout.fillWidth: true
        ThemedText {
            text: "CONNECTED DEVICES"
            customSize: Constants.sizeXs + 1
            font.bold: true
            font.letterSpacing: 0.7
            color: Theme.muted
            Layout.fillWidth: true
        }
        Rectangle {
            implicitWidth: Math.max(28, countLbl.implicitWidth + Constants.sizeSm * 2)
            implicitHeight: 22
            radius: height / 2
            color: root.clients.length > 0 ? Chrome.accentTint : Theme.bgSecondary
            ThemedText {
                id: countLbl
                anchors.centerIn: parent
                text: String(root.clients.length)
                customSize: Constants.sizeXs + 1
                font.bold: true
                font.features: ({ "tnum": 1 })
                color: root.clients.length > 0 ? Theme.accent : Theme.muted
            }
        }
    }

    Card {
        visible: root.clients.length === 0
        Layout.fillWidth: true
        cardRadius: Chrome.radiusLg
        contentPadding: Constants.sizeLg
        backgroundColor: Theme.bgSecondary
        borderColor: Chrome.borderColor

        GhostEmptyState {
            anchors.left: parent.left
            anchors.right: parent.right
            icon: root.hotspotActive ? "wifi" : "wifi-off"
            text: root.hotspotActive
                ? "Waiting for devices to join"
                : "Turn on the hotspot to see connected devices"
        }
    }

    Repeater {
        model: root.clients
        delegate: Card {
            required property var modelData
            Layout.fillWidth: true
            cardRadius: Chrome.radiusLg
            contentPadding: Constants.sizeMd
            backgroundColor: Theme.bgSecondary
            borderColor: Chrome.borderColor

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeMd

                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 42
                    radius: Chrome.radiusMd
                    color: Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.signalIconFor(modelData.signal)
                        iconSize: 18
                        flat: true
                        iconColor: Theme.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeXs

                        ThemedText {
                            text: modelData.name || "Unknown device"
                            font.bold: true
                            customSize: Constants.sizeSm + 1
                            color: Theme.fg
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        ThemedText {
                            visible: Number(modelData.connectedSeconds || 0) > 0
                            text: root.formatDuration(modelData.connectedSeconds)
                            customSize: Constants.sizeXs + 1
                            color: Theme.muted
                            font.features: ({ "tnum": 1 })
                        }
                    }

                    ThemedText {
                        text: (modelData.ip ? modelData.ip + "  ·  " : "") + (modelData.mac || "MAC unavailable")
                        customSize: Constants.sizeXs + 1
                        color: Theme.muted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeSm
                        visible: (modelData.signal !== null && modelData.signal !== undefined)
                            || Number(modelData.txBytes || 0) > 0
                            || Number(modelData.rxBytes || 0) > 0

                        ThemedText {
                            visible: modelData.signal !== null && modelData.signal !== undefined
                            text: (modelData.signalQuality ? modelData.signalQuality + " · " : "") + modelData.signal + " dBm"
                            customSize: Constants.sizeXs + 1
                            color: Theme.muted
                            font.features: ({ "tnum": 1 })
                        }

                        Item { Layout.fillWidth: true }

                        ThemedText {
                            visible: Number(modelData.txBytes || 0) > 0 || Number(modelData.rxBytes || 0) > 0
                            text: "↓ " + root.formatBytes(modelData.txBytes) + "  ↑ " + root.formatBytes(modelData.rxBytes)
                            customSize: Constants.sizeXs + 1
                            color: Theme.muted
                            font.features: ({ "tnum": 1 })
                        }
                    }
                }
            }
        }
    }
}
