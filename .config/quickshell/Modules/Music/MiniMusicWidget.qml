import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Music.Components

Item {
    id: root

    property var widget: null
    property var cavaData: CavaService.cavaData
    readonly property real artSize: metadataColumn.implicitHeight
    readonly property real playerWidth: 436
    readonly property bool isVisibleOnScreen: widget !== null && widget.isOpen !== undefined ? widget.isOpen : true

    implicitWidth: playerWidth
    implicitHeight: mainRow.implicitHeight
    width: implicitWidth
    height: implicitHeight

    ColumnLayout {
        id: mainRow

        anchors.fill: parent
        spacing: Constants.sizeMd

        RowLayout {
            id: playerColumn

            Layout.preferredWidth: root.playerWidth
            Layout.fillWidth: false
            Layout.fillHeight: false
            spacing: Constants.sizeLg

            // COVER ART
            Item {
                id: artSection

                Layout.preferredWidth: root.artSize
                Layout.preferredHeight: root.artSize
                Layout.alignment: Qt.AlignHCenter

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Constants.sizeLg
                    color: "transparent"

                    Image {
                        id: artImage

                        anchors.fill: parent
                        source: MprisService.activePlayer ? (MprisService.activePlayer.trackArtUrl || "") : ""
                        fillMode: Image.PreserveAspectCrop
                        mipmap: true
                        asynchronous: true
                        visible: status === Image.Ready && MprisService.activePlayer !== null
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Constants.sizeLg
                    visible: artImage.status !== Image.Ready || MprisService.activePlayer === null
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.bgAccent }
                        GradientStop { position: 1.0; color: Theme.bgSecondary }
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "music"
                        iconSize: parent.width * 0.4
                        iconColor: Theme.accent
                        flat: true
                    }

                }

                // Soft cover-art glass frame + top sheen
                Rectangle {
                    anchors.fill: parent
                    radius: Constants.sizeLg
                    color: "transparent"
                    border.width: 1
                    border.color: MprisService.isPlaying ? Chrome.accentTintStrong : Chrome.borderColor

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 1
                        anchors.leftMargin: Constants.sizeMd
                        anchors.rightMargin: Constants.sizeMd
                        height: 1
                        color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.16 : 0.35)
                    }
                }

            }

            // METADATA
            ColumnLayout {
                id: metadataColumn

                Layout.fillWidth: true
                spacing: Constants.size2Xs

                RowLayout {
                    Rectangle {
                        id: playerBadge

                        readonly property bool needsSetup: !SettingsService.musicPlayer || SettingsService.musicPlayer === "" || SettingsService.musicPlayer === "none"

                        visible: true
                        color: playerBadge.needsSetup ? Theme.accent : Theme.bgSecondary
                        border.width: Chrome.borderWidth
                        border.color: playerBadge.needsSetup ? Theme.accent : (MprisService.isPlaying ? Chrome.accentTintStrong : Chrome.borderColor)
                        radius: Constants.sizeSm
                        Layout.preferredHeight: Constants.size2Xl
                        Layout.preferredWidth: badgeRow.implicitWidth + 20

                        Row {
                            id: badgeRow

                            anchors.centerIn: parent
                            spacing: 6

                            Rectangle {
                                visible: !playerBadge.needsSetup
                                width: 6
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: MprisService.isPlaying ? Theme.accent : Theme.muted
                            }

                            ThemedText {
                                id: badgeLbl

                                anchors.verticalCenter: parent.verticalCenter
                                text: playerBadge.needsSetup ? "Configure Player" : (MprisService.activePlayerName !== "" ? MprisService.activePlayerName : MprisService.getDisplayName(SettingsService.musicPlayer))
                                customSize: Constants.sizeXs + 2
                                font.bold: true
                                color: playerBadge.needsSetup ? Theme.bg : Theme.fg
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: (!SettingsService.musicPlayer || SettingsService.musicPlayer === "" || SettingsService.musicPlayer === "none")
                            onClicked: {
                                AppState.pendingSettingsTab = 4;
                                AppState.openWidget("veyra_settings");
                            }
                        }

                    }

                    Item {
                        Layout.fillWidth: true
                    }

                }

                TypewriterText {
                    text: MprisService.activePlayer ? (MprisService.activePlayer.trackTitle || "Not Playing") : "No Music"
                    customSize: Constants.sizeMd
                    font.weight: Font.Bold
                    color: Theme.fg
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                TypewriterText {
                    text: MprisService.activePlayer ? (MprisService.activePlayer.trackArtist || "Unknown Artist") : ((!SettingsService.musicPlayer || SettingsService.musicPlayer === "" || SettingsService.musicPlayer === "none") ? "Click below to configure" : (SettingsService.musicPlayer === "all" ? "Start playing in any music app" : "Open a music player to get started"))
                    customSize: Constants.sizeSm
                    color: Theme.accentComplementary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                MusicProgressBar {
                }

                // CONTROLS
                MusicPlayerControls {
                    currentLoopState: {
                        if (!MprisService.activePlayer || !MprisService.activePlayer.loopSupported)
                            return 0;

                        return MprisService.activePlayer.loopState;
                    }
                    isShuffleActive: {
                        if (!MprisService.activePlayer || !MprisService.activePlayer.shuffleSupported)
                            return false;

                        return MprisService.activePlayer.shuffle;
                    }
                }

                // CAVA VISUALIZER BOTTOM
                CavaBars {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18
                    Layout.topMargin: Tokens.space3Xs
                    cavaData: root.cavaData
                    barCount: 28
                    barWidth: 3
                    spacing: Tokens.space3Xs
                    maxBarHeight: 18
                    minBarHeight: Tokens.space3Xs
                    useGradient: true
                }

            }

        }

    }

}
