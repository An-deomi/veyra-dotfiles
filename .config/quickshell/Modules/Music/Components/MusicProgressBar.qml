import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.Core
import qs.Core.Components
import qs.Core.Services

ColumnLayout {
    id: progressRoot

    property bool isVisibleOnScreen: true
    property real seekProgress: 0
    readonly property real rawProgress: (MprisService.activePlayer && MprisService.activePlayer.length > 0)
        ? Math.max(0, Math.min(1, MprisService.activePlayer.position / MprisService.activePlayer.length))
        : 0

    Layout.fillWidth: true
    spacing: 2
    Layout.topMargin: 2

    ThemedSlider {
        id: progressSlider

        Layout.fillWidth: true
        label: ""
        showValue: false
        from: 0
        to: 1000
        stepSize: 1
        enabled: MprisService.activePlayer !== null && MprisService.activePlayer.canSeek
        value: Math.round((pressed ? progressRoot.seekProgress : progressRoot.rawProgress) * 1000)
        onMoved: (val) => {
            if (!MprisService.activePlayer || !MprisService.activePlayer.canSeek || MprisService.activePlayer.length <= 0)
                return;
            progressRoot.seekProgress = Math.max(0, Math.min(1, val / 1000));
            MprisService.activePlayer.position = progressRoot.seekProgress * MprisService.activePlayer.length;
        }
    }

    RowLayout {
        Layout.fillWidth: true

        ThemedText {
            text: {
                if (progressSlider.pressed && MprisService.activePlayer && MprisService.activePlayer.length > 0)
                    return MprisService.formatTime(progressRoot.seekProgress * MprisService.activePlayer.length);
                return MprisService.formatTime(MprisService.activePlayer ? MprisService.activePlayer.position : 0);
            }
            customSize: Constants.sizeXs
            font.bold: true
            font.features: ({ "tnum": 1 })
            color: Tokens.textMuted
        }

        Item { Layout.fillWidth: true }

        ThemedText {
            text: MprisService.formatTime(MprisService.activePlayer ? MprisService.activePlayer.length : 0)
            customSize: Constants.sizeXs
            font.bold: true
            font.features: ({ "tnum": 1 })
            color: Tokens.textMuted
        }
    }
}
