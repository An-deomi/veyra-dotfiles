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
    property bool outputPickerOpen: false
    property var audioDevices: []
    property string defaultAudioDevice: ""
    readonly property real artSize: Math.max(120, metadataColumn.implicitHeight)
    readonly property real playerWidth: 452
    readonly property bool isVisibleOnScreen: widget !== null && widget.isOpen !== undefined ? widget.isOpen : true

    function refreshAudioOutputs() {
        audioStateProc.running = false;
        audioStateProc.running = true;
    }

    onOutputPickerOpenChanged: {
        if (outputPickerOpen)
            refreshAudioOutputs();
    }

    Process {
        id: audioStateProc

        command: ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/audio.py", "state", "out"]
        stdout: StdioCollector {
            id: audioStateOut
        }
        onExited: (code) => {
            if (code !== 0)
                return;
            try {
                const parsed = JSON.parse((audioStateOut.text || "").trim());
                if (parsed && Array.isArray(parsed.devices))
                    root.audioDevices = parsed.devices;
                if (parsed && typeof parsed.default === "string")
                    root.defaultAudioDevice = parsed.default;
            } catch (e) {
            }
        }
    }

    Process {
        id: audioSetProc

        onExited: (code) => {
            if (code === 0) {
                root.refreshAudioOutputs();
                root.outputPickerOpen = false;
            }
        }
    }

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
                            sourceSize: Qt.size(160, 160)
                            cache: false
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

                                // Tiny spinning pixel cassette reel in pixel mode; status dot otherwise
                                Rectangle {
                                    id: statusDot

                                    visible: !playerBadgeWrap.needsSetup && !Tokens.pixelMode
                                    width: 6
                                    height: 6
                                    radius: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: MprisService.isPlaying ? Tokens.accent : Tokens.textMuted
                                }

                                Item {
                                    id: cassetteReel

                                    visible: !playerBadgeWrap.needsSetup && Tokens.pixelMode
                                    width: 10
                                    height: 10
                                    anchors.verticalCenter: parent.verticalCenter

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 0
                                        color: "transparent"
                                        border.width: 1
                                        border.color: MprisService.isPlaying ? Tokens.accent : Tokens.textMuted
                                    }

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 6
                                        height: 2
                                        color: MprisService.isPlaying ? Tokens.accent : Tokens.textMuted
                                    }

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 2
                                        height: 6
                                        color: MprisService.isPlaying ? Tokens.accent : Tokens.textMuted
                                    }

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 2400
                                        loops: Animation.Infinite
                                        running: cassetteReel.visible && MprisService.isPlaying && root.isVisibleOnScreen
                                    }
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

                    // Lyrics toggle button
                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 24
                        radius: Tokens.radiusSm
                        color: SettingsService.lyricsEnabled ? Tokens.surfaceAccentWarm : Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: SettingsService.lyricsEnabled ? Tokens.outlineActive : Tokens.outlineSubtle

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "pixel-quote"
                            crisp: true
                            iconSize: 13
                            flat: true
                            iconColor: SettingsService.lyricsEnabled ? Tokens.accent : Tokens.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                SettingsService.lyricsEnabled = !SettingsService.lyricsEnabled;
                            }
                        }

                        ThemedTooltip {
                            visible: lyricsBtnHover.hovered
                            text: SettingsService.lyricsEnabled ? "Hide Synced Lyrics" : "Show Synced Lyrics"
                        }

                        HoverHandler {
                            id: lyricsBtnHover
                        }
                    }

                    // Audio output switcher toggle button
                    Rectangle {
                        Layout.preferredWidth: 26
                        Layout.preferredHeight: 24
                        radius: Tokens.radiusSm
                        color: root.outputPickerOpen ? Tokens.surfaceAccentWarm : Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: root.outputPickerOpen ? Tokens.outlineActive : Tokens.outlineSubtle

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "pixel-volume"
                            crisp: true
                            iconSize: 13
                            flat: true
                            iconColor: root.outputPickerOpen ? Tokens.accent : Tokens.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                root.outputPickerOpen = !root.outputPickerOpen;
                            }
                        }

                        ThemedTooltip {
                            visible: outputBtnHover.hovered
                            text: "Switch Audio Output"
                        }

                        HoverHandler {
                            id: outputBtnHover
                        }
                    }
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

                // Inline Audio Output Picker
                Rectangle {
                    visible: root.outputPickerOpen && root.audioDevices.length > 0
                    Layout.fillWidth: true
                    implicitHeight: outputListCol.implicitHeight + 8
                    radius: Tokens.radiusSm
                    color: Tokens.surface1
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ColumnLayout {
                        id: outputListCol

                        anchors.fill: parent
                        anchors.margins: 4
                        spacing: 2

                        Repeater {
                            model: root.audioDevices

                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool isActiveSink: String(modelData.name || "") === root.defaultAudioDevice

                                Layout.fillWidth: true
                                Layout.preferredHeight: 24
                                radius: Tokens.radiusXs
                                color: isActiveSink ? Tokens.surfaceAccentWarm : (sinkHover.hovered ? Tokens.surface2 : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 6
                                    anchors.rightMargin: 6
                                    spacing: 6

                                    Rectangle {
                                        width: 6
                                        height: 6
                                        radius: Tokens.pixelMode ? 0 : 3
                                        color: isActiveSink ? Tokens.accent : Tokens.outlineSubtle
                                    }

                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: String(modelData.desc || modelData.name || "")
                                        customSize: 10
                                        font.bold: isActiveSink
                                        color: isActiveSink ? Tokens.accent : Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }
                                }

                                HoverHandler {
                                    id: sinkHover
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        SettingsService.playUiSound("ui-tick");
                                        audioSetProc.running = false;
                                        audioSetProc.command = [
                                            "python3",
                                            Quickshell.shellDir + "/Modules/ControlCenter/scripts/audio.py",
                                            "set-default",
                                            "out",
                                            String(modelData.name || "")
                                        ];
                                        audioSetProc.running = true;
                                    }
                                }
                            }
                        }
                    }
                }

                // Synced Lyrics Strip (2 lines)
                ColumnLayout {
                    visible: SettingsService.lyricsEnabled && LyricsService.currentLine !== ""
                    Layout.fillWidth: true
                    spacing: 1

                    ThemedText {
                        Layout.fillWidth: true
                        text: LyricsService.currentLine
                        customSize: 11
                        font.bold: true
                        color: Tokens.accent
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        visible: LyricsService.nextLine !== ""
                        text: LyricsService.nextLine
                        customSize: 10
                        color: Tokens.textMuted
                        elide: Text.ElideRight
                        maximumLineCount: 1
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
