import QtQuick
import qs.Core
import qs.Core.Services

// Compact download-only readout. IslandLeftPill supplies the shared
// capsule background, border and shadow used by the other Island capsules.
Item {
    id: root

    readonly property real downloadBps: NetSpeedService.downloadBps
    property bool _netSubscribed: false

    function _syncNetSub() {
        const want = root.visible;
        if (want === root._netSubscribed)
            return;
        root._netSubscribed = want;
        if (want)
            NetSpeedService.addConsumer();
        else
            NetSpeedService.removeConsumer();
    }

    Component.onCompleted: root._syncNetSub()
    onVisibleChanged: root._syncNetSub()
    Component.onDestruction: {
        if (root._netSubscribed) {
            root._netSubscribed = false;
            NetSpeedService.removeConsumer();
        }
    }

    // Fixed width from worst-case metrics prevents IslandLeftPill + PixelBorderFrame
    // FBO resize jitter across per-second network rate ticks.
    TextMetrics {
        id: rateMetrics

        font: rateText.font
        text: "99.9 MB/s"
    }

    implicitWidth: Math.max(52, Math.ceil(rateMetrics.width) + Constants.sizeXs)
    implicitHeight: 32
    width: implicitWidth
    height: implicitHeight

    function formatRate(bytesPerSecond) {
        const value = Math.max(0, Number(bytesPerSecond) || 0);
        if (value >= 1048576)
            return (value / 1048576).toFixed(value >= 10 * 1048576 ? 0 : 1) + " MB/s";
        if (value >= 1024)
            return (value / 1024).toFixed(value >= 100 * 1024 ? 0 : 1) + " KB/s";
        return Math.round(value) + " B/s";
    }

    Text {
        id: rateText

        anchors.centerIn: parent
        text: root.formatRate(root.downloadBps)
        color: Theme.fg
        font.family: Constants.fontFamily
        font.pixelSize: 8
        font.bold: true
        font.features: ({ "tnum": 1 })
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: AppState.toggleWidget("sysmon")
    }
}
