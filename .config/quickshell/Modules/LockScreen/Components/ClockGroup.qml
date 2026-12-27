import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services

ColumnLayout {
    id: root

    readonly property var activePlayer: MprisService.activePlayer
    readonly property bool hasMedia: activePlayer !== null && (((activePlayer.trackTitle || "").trim() !== "") || ((activePlayer.trackArtist || "").trim() !== ""))
    readonly property string clockStyle: SettingsService.lockScreenClockStyle
    readonly property bool isStackedClock: SettingsService.lockScreenClockLayout === "stacked"
    readonly property int clockFontWeight: SettingsService.lockScreenClockWeight === "thin" ? Font.Light : (SettingsService.lockScreenClockWeight === "regular" ? Font.Normal : Font.DemiBold)
    readonly property int mainClockSize: clockStyle === "compact" ? 64 : (clockStyle === "minimal" ? 48 : 84)
    readonly property int secondsClockSize: clockStyle === "compact" ? 32 : (clockStyle === "minimal" ? 24 : 42)
    readonly property color contrastText: SettingsService.lockScreenAdaptiveContrast
        ? (Theme.wallpaperIsDark ? "#F7F8FC" : "#171923") : Theme.fg
    readonly property color contrastMuted: SettingsService.lockScreenAdaptiveContrast
        ? (Theme.wallpaperIsDark ? "#CED2DA" : "#454955") : Theme.muted

    property date lockNow: new Date()
    readonly property date displayTime: SettingsService.lockScreenShowSeconds ? lockNow : SystemInfoService.currentTime

    spacing: clockStyle === "minimal" ? Constants.sizeSm : Constants.sizeMd

    Timer {
        id: lockSecondsTimer

        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: root.visible && SettingsService.lockScreenShowSeconds
        onTriggered: root.lockNow = new Date()
    }

    component GradientClockText: Item {
        id: gRoot

        property string text: ""
        property int customSize: 48
        property int fontWeight: Font.DemiBold
        property color startColor: Theme.fg
        property color endColor: Theme.accent

        implicitWidth: gText.implicitWidth
        implicitHeight: gText.implicitHeight
        baselineOffset: gText.baselineOffset

        ThemedText {
            id: gText

            text: gRoot.text
            customSize: gRoot.customSize
            font.weight: gRoot.fontWeight
            color: "#ffffff"
            visible: false
            layer.enabled: gRoot.visible
        }

        Shape {
            id: gFill

            anchors.fill: parent
            visible: false
            layer.enabled: gRoot.visible

            ShapePath {
                strokeWidth: -1

                fillGradient: LinearGradient {
                    x1: 0
                    y1: 0
                    x2: gRoot.width
                    y2: gRoot.height

                    GradientStop {
                        position: 0.0
                        color: gRoot.startColor
                    }

                    GradientStop {
                        position: 1.0
                        color: gRoot.endColor
                    }
                }

                PathMove { x: 0; y: 0 }
                PathLine { x: gRoot.width; y: 0 }
                PathLine { x: gRoot.width; y: gRoot.height }
                PathLine { x: 0; y: gRoot.height }
                PathLine { x: 0; y: 0 }
            }
        }

        MultiEffect {
            anchors.fill: parent
            source: gFill
            maskEnabled: true
            maskSource: gText
        }
    }

    // Main Clock Display with contrast styling and settings respect
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: SettingsService.lockScreenShowClock && !root.isStackedClock
        spacing: Constants.sizeXs

        GradientClockText {
            id: hoursText

            text: {
                let t = root.displayTime;
                if (SettingsService.lockScreen24h)
                    return Qt.formatTime(t, "HH");

                let h = t.getHours() % 12 || 12;
                return h.toString().padStart(2, "0");
            }
            customSize: root.mainClockSize
            fontWeight: root.clockFontWeight
            startColor: root.contrastText
            endColor: Theme.accent
        }

        ThemedText {
            id: colonText

            text: ":"
            customSize: root.mainClockSize
            font.weight: Font.Light
            color: Theme.accent
            opacity: colonTimer.colonVisible ? 1 : 0.25

            Timer {
                id: colonTimer

                property bool colonVisible: true

                interval: 1000
                running: root.visible && SettingsService.lockScreenShowClock && !root.isStackedClock
                repeat: true
                onTriggered: colonVisible = !colonVisible
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animNormal
                }

            }

        }

        GradientClockText {
            id: minutesText

            text: Qt.formatTime(root.displayTime, "mm")
            customSize: root.mainClockSize
            fontWeight: root.clockFontWeight
            startColor: Theme.accent
            endColor: Theme.accentComplementary
        }

        ThemedText {
            visible: SettingsService.lockScreenShowSeconds
            text: Qt.formatTime(root.displayTime, ":ss")
            customSize: root.secondsClockSize
            font.weight: Font.Light
            color: root.contrastMuted
            Layout.alignment: Qt.AlignBaseline
        }

        ThemedText {
            visible: !SettingsService.lockScreen24h
            text: root.displayTime.getHours() >= 12 ? "PM" : "AM"
            customSize: clockStyle === "minimal" ? 14 : (clockStyle === "compact" ? 18 : 22)
            font.weight: Font.Bold
            color: Theme.accent
            Layout.alignment: Qt.AlignBaseline
            Layout.leftMargin: Constants.sizeXs
        }

    }

    // Stacked vertical clock layout preset
    ColumnLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: SettingsService.lockScreenShowClock && root.isStackedClock
        spacing: -Constants.sizeSm

        GradientClockText {
            id: stackedHoursText

            Layout.alignment: Qt.AlignHCenter
            text: {
                let t = root.displayTime;
                if (SettingsService.lockScreen24h)
                    return Qt.formatTime(t, "HH");

                let h = t.getHours() % 12 || 12;
                return h.toString().padStart(2, "0");
            }
            customSize: root.mainClockSize
            fontWeight: root.clockFontWeight
            startColor: root.contrastText
            endColor: Theme.accent
        }

        GradientClockText {
            id: stackedMinutesText

            Layout.alignment: Qt.AlignHCenter
            text: Qt.formatTime(root.displayTime, "mm")
            customSize: root.mainClockSize
            fontWeight: root.clockFontWeight
            startColor: Theme.accent
            endColor: Theme.accentComplementary
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Constants.sizeXs
            visible: SettingsService.lockScreenShowSeconds || !SettingsService.lockScreen24h
            spacing: Constants.sizeXs

            ThemedText {
                visible: SettingsService.lockScreenShowSeconds
                text: Qt.formatTime(root.displayTime, "ss") + "s"
                customSize: 13
                font.weight: Font.DemiBold
                color: root.contrastMuted
            }

            ThemedText {
                visible: !SettingsService.lockScreen24h
                text: root.displayTime.getHours() >= 12 ? "PM" : "AM"
                customSize: 13
                font.weight: Font.Bold
                color: Theme.accent
            }
        }
    }

    // Formatted Date (respects SettingsService.clockShowDate)
    ThemedText {
        Layout.alignment: Qt.AlignHCenter
        visible: SettingsService.lockScreenShowDate
        text: (Qt.formatDate(root.displayTime, "ddd") + " ✿ " + Qt.formatDate(root.displayTime, "dd MMM yyyy")).toUpperCase()
        customSize: Constants.sizeSm
        font.letterSpacing: 3
        font.bold: true
        color: root.contrastMuted
    }

    // Battery Status Pill (uses Veyra's existing battery monitor)
    Item {
        Layout.alignment: Qt.AlignHCenter
        visible: SettingsService.lockScreenShowBattery && SystemInfoService.hasBattery
        implicitWidth: batteryLayout.implicitWidth + Constants.sizeXl
        implicitHeight: Constants.size3Xl + 3

        Rectangle {
            x: 0
            y: 3
            width: parent.width
            height: Constants.size3Xl
            radius: Tokens.radiusPill
            color: Tokens.hardShadowColor
        }

        Rectangle {
            id: batteryPillBg
            x: 0
            y: 0
            width: parent.width
            height: Constants.size3Xl
            radius: Tokens.radiusPill
            color: Tokens.surface0
            border.color: Tokens.outlineStrong
            border.width: Tokens.outlineWidth

            RowLayout {
                id: batteryLayout
                anchors.centerIn: parent
                spacing: Constants.sizeXs

                SvgIcon {
                    icon: SystemInfoService.batteryStatus === "Charging" ? "pixel-battery-charging" : "pixel-battery"
                    iconSize: 14
                    iconColor: SystemInfoService.batteryLevel <= 15 ? Tokens.danger : Tokens.accent
                    flat: true
                }

                ThemedText {
                    text: SystemInfoService.batteryLevel + "%"
                    customSize: 11
                    font.bold: true
                    color: Tokens.textPrimary
                }

                ThemedText {
                    visible: SystemInfoService.batteryStatus === "Charging"
                    text: "CHARGING"
                    customSize: 9
                    font.bold: true
                    color: Tokens.accent
                }
            }
        }
    }

    // Now Playing Pill (if music is playing or available)
    Item {
        Layout.alignment: Qt.AlignHCenter
        visible: root.hasMedia && SettingsService.lockScreenShowMedia
        implicitWidth: musicLayout.implicitWidth + Constants.sizeXl
        implicitHeight: Constants.size3Xl + 3

        Rectangle {
            x: 0
            y: 3
            width: parent.width
            height: Constants.size3Xl
            radius: Tokens.radiusPill
            color: Tokens.hardShadowColor
        }

        Rectangle {
            id: musicPillBg

            x: 0
            y: 0
            width: parent.width
            height: Constants.size3Xl
            radius: Tokens.radiusPill
            color: Tokens.surface0
            border.color: Tokens.outlineStrong
            border.width: Tokens.outlineWidth

            RowLayout {
                id: musicLayout

                anchors.centerIn: parent
                spacing: Constants.sizeSm

                Item {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    Layout.alignment: Qt.AlignVCenter
                    visible: lockArtImg.status === Image.Ready && (lockArtImg.source + "").trim() !== ""

                    ClippingRectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: width / 2
                        color: "transparent"

                        Image {
                            id: lockArtImg

                            anchors.fill: parent
                            source: root.activePlayer ? (root.activePlayer.trackArtUrl || "") : ""
                            sourceSize: Qt.size(128, 128)
                            cache: false
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            mipmap: true
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive
                    }
                }

                CavaBars {
                    Layout.alignment: Qt.AlignVCenter
                    barColor: Tokens.accent
                    maxBarHeight: Constants.sizeSm
                    minBarHeight: 3
                    barWidth: Constants.size3Xs
                    isPlaying: MprisService.isPlaying
                }

                ThemedText {
                    visible: SettingsService.lockScreenShowMediaState
                    text: MprisService.isPlaying ? "PLAYING" : "PAUSED"
                    customSize: 8
                    font.bold: true
                    color: MprisService.isPlaying ? Tokens.accent : Tokens.textMuted
                }

                ThemedText {
                    text: {
                        let p = root.activePlayer;
                        if (!p)
                            return "";

                        let artist = (p.trackArtist || "").trim();
                        let title = (p.trackTitle || "").trim();
                        return artist ? (artist + " — " + title) : title;
                    }
                    customSize: 11
                    font.weight: Font.DemiBold
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.maximumWidth: 340
                }

            }

        }

    }

    // Quote (when music is not playing)
    ColumnLayout {
        Layout.alignment: Qt.AlignHCenter
        visible: !root.hasMedia || !SettingsService.lockScreenShowMedia
        spacing: Constants.size3Xs

        ThemedText {
            Layout.alignment: Qt.AlignHCenter
            text: QuoteService.currentQuote.text ? ("“" + QuoteService.currentQuote.text + "”") : ""
            customSize: 11
            font.italic: true
            color: root.contrastMuted
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            Layout.maximumWidth: 440
        }

        ThemedText {
            Layout.alignment: Qt.AlignHCenter
            visible: QuoteService.currentQuote.author !== ""
            text: QuoteService.currentQuote.author ? ("— " + QuoteService.currentQuote.author.toUpperCase()) : ""
            customSize: 9
            font.letterSpacing: 1.5
            color: root.contrastMuted
            opacity: 0.7
        }

    }

}
