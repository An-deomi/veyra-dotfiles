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
    readonly property real artSize: Math.max(120, metadataColumn.implicitHeight)
    readonly property real playerWidth: 452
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

            // COVER ART (1:1 square face + chunky 2px accent frame + 4px hard-offset shadow)
            Item {
                id: artSection

                Layout.preferredWidth: Math.max(116, root.artSize - Tokens.cardShadowOffset)
                Layout.preferredHeight: root.artSize
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    x: 0
                    y: Tokens.cardShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusLg
                    color: Tokens.hardShadowColor
                }

                Item {
                    x: 0
                    y: 0
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)

                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: Tokens.outlineWidth
                        radius: Math.max(0, Tokens.radiusLg - Tokens.outlineWidth)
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
                        anchors.margins: Tokens.outlineWidth
                        radius: Math.max(0, Tokens.radiusLg - Tokens.outlineWidth)
                        visible: artImage.status !== Image.Ready || MprisService.activePlayer === null
                        color: Tokens.surface1

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 6

                            SvgIcon {
                                Layout.alignment: Qt.AlignHCenter
                                icon: MprisService.activePlayer === null ? "pixel-cassette" : "pixel-music"
                                crisp: true
                                iconSize: MprisService.activePlayer === null ? 48 : 44
                                iconColor: Tokens.accent
                                flat: true
                            }

                            Rectangle {
                                visible: MprisService.activePlayer === null
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: noTapeLabel.implicitWidth + 12
                                implicitHeight: 18
                                radius: Tokens.radiusSm
                                color: Tokens.surfaceAccentWarm
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineActive

                                ThemedText {
                                    id: noTapeLabel

                                    anchors.centerIn: parent
                                    text: "NO TAPE"
                                    customSize: 9
                                    font.bold: true
                                    font.letterSpacing: 0.6
                                    color: Tokens.accent
                                }
                            }
                        }
                    }

                    // Chunky 2px Neo-Cartoon accent cover-art outline
                    Rectangle {
                        anchors.fill: parent
                        radius: Tokens.radiusLg
                        color: "transparent"
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive
                    }
                }
            }

            // METADATA
            ColumnLayout {
                id: metadataColumn

                Layout.fillWidth: true
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false

                    Item {
                        id: playerBadgeWrap

                        readonly property bool needsSetup: !SettingsService.musicPlayer || SettingsService.musicPlayer === "" || SettingsService.musicPlayer === "none"

                        Layout.preferredHeight: 26
                        Layout.preferredWidth: badgeRow.implicitWidth + 18

                        Rectangle {
                            x: 0
                            y: 2
                            width: parent.width
                            height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            id: playerBadge

                            x: 0
                            y: (badgeMouse.pressed && playerBadgeWrap.needsSetup) ? 2 : 0
                            width: parent.width
                            height: Math.max(0, parent.height - 2)
                            color: playerBadgeWrap.needsSetup ? Tokens.accent : Tokens.surface1
                            border.width: Tokens.outlineWidth
                            border.color: playerBadgeWrap.needsSetup
                                ? Tokens.outlineContrast
                                : (MprisService.isPlaying ? Tokens.outlineActive : Tokens.outlineSubtle)
                            radius: Tokens.radiusMd

                            Behavior on y {
                                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                            }

                            Row {
                                id: badgeRow

                                anchors.centerIn: parent
                                spacing: 6

                                Rectangle {
                                    visible: !playerBadgeWrap.needsSetup
                                    width: 6
                                    height: 6
                                    radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: MprisService.isPlaying ? Tokens.accent : Tokens.textMuted
                                }

                                ThemedText {
                                    id: badgeLbl

                                    anchors.verticalCenter: parent.verticalCenter
                                    text: playerBadgeWrap.needsSetup
                                        ? "Configure Player"
                                        : (MprisService.activePlayerName !== "" ? MprisService.activePlayerName : MprisService.getDisplayName(SettingsService.musicPlayer))
                                    customSize: Constants.sizeXs + 2
                                    font.bold: true
                                    color: playerBadgeWrap.needsSetup ? Tokens.surface0 : Tokens.textPrimary
                                }
                            }
                        }

                        MouseArea {
                            id: badgeMouse

                            anchors.fill: parent
                            cursorShape: playerBadgeWrap.needsSetup ? Qt.PointingHandCursor : Qt.ArrowCursor
                            enabled: playerBadgeWrap.needsSetup
                            onClicked: {
                                AppState.pendingSettingsTab = 4;
                                AppState.openWidget("veyra_settings");
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                TypewriterText {
                    visible: MprisService.activePlayer !== null
                    text: MprisService.activePlayer ? (MprisService.activePlayer.trackTitle || "Not Playing") : ""
                    customSize: Constants.sizeMd
                    font.weight: Font.Bold
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                RowLayout {
                    visible: MprisService.activePlayer === null
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    spacing: 8

                    Item {
                        Layout.preferredWidth: idleBadgeRow.implicitWidth + 14
                        Layout.preferredHeight: 24

                        Rectangle {
                            x: 0
                            y: 2
                            width: parent.width
                            height: 22
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: 0
                            width: parent.width
                            height: 22
                            radius: Tokens.radiusSm
                            color: Tokens.surfaceAccentWarm
                            border.width: Tokens.outlineWidth
                            border.color: Tokens.outlineActive

                            RowLayout {
                                id: idleBadgeRow

                                anchors.centerIn: parent
                                spacing: 4

                                SvgIcon {
                                    icon: "pixel-music"
                                    crisp: true
                                    iconSize: 12
                                    iconColor: Tokens.accent
                                    flat: true
                                }

                                ThemedText {
                                    text: "IDLE DECK"
                                    customSize: 10
                                    font.bold: true
                                    font.letterSpacing: 0.5
                                    color: Tokens.accent
                                }
                            }
                        }
                    }

                    ThemedText {
                        text: "No Music"
                        customSize: Constants.sizeMd
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                TypewriterText {
                    text: MprisService.activePlayer
                        ? (MprisService.activePlayer.trackArtist || "Unknown Artist")
                        : ((!SettingsService.musicPlayer || SettingsService.musicPlayer === "" || SettingsService.musicPlayer === "none")
                            ? "Click above to configure"
                            : (SettingsService.musicPlayer === "all" ? "Start playing in any music app" : "Open a music player to get started"))
                    customSize: Constants.sizeSm
                    color: Tokens.accentComplementary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                MusicProgressBar {
                    isVisibleOnScreen: root.isVisibleOnScreen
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
