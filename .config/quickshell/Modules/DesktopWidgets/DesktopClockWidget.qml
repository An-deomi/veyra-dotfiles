import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils

Item {
    id: root

    property real surfaceWidth: 1920
    property real surfaceHeight: 1080
    property bool dragging: false
    property date now: new Date()
    property var weatherResult: null

    readonly property bool canDrag: DesktopWidgetsService.editMode || !SettingsService.desktopWidgetsLocked
    readonly property string styleName: SettingsService.desktopClockStyle
    readonly property real clockScale: SettingsService.desktopClockScale
    readonly property bool useShadows: !DisplayProfileService.gameModeActive

    readonly property color glassFill: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, SettingsService.desktopWidgetsOpacity)
    readonly property color pillFill: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, Math.max(0.55, SettingsService.desktopWidgetsOpacity * 0.88))
    readonly property color glassRim: Theme.isDark ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(1, 1, 1, 0.50)
    readonly property color glassBorder: Theme.isDark ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14) : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.18)
    readonly property color safeAccent: ColorUtils.ensureContrast(Theme.accent, Theme.opaqueBg, 3.6)

    readonly property string hoursStr: {
        const h = now.getHours();
        const displayH = SettingsService.clock24h ? h : ((h % 12) || 12);
        return displayH < 10 ? ("0" + displayH) : String(displayH);
    }
    readonly property string minsStr: {
        const m = now.getMinutes();
        return m < 10 ? ("0" + m) : String(m);
    }
    readonly property string secsStr: {
        const s = now.getSeconds();
        return s < 10 ? ("0" + s) : String(s);
    }
    readonly property string amPmStr: SettingsService.clock24h ? "" : (now.getHours() >= 12 ? "PM" : "AM")
    readonly property string weekdayStr: Qt.formatDate(now, "dddd").toUpperCase()
    readonly property string shortDateStr: Qt.formatDate(now, "MMM d")
    readonly property string dateStr: Qt.formatDate(now, "ddd, MMM d")
    readonly property string fullDateStr: Qt.formatDate(now, "MMMM d, yyyy")
    readonly property string weatherTempStr: {
        if (!SettingsService.desktopClockShowWeather || !weatherResult || weatherResult.temperature === undefined)
            return "";
        const emoji = weatherResult.emoji ? (weatherResult.emoji + " ") : "";
        return (emoji + Math.round(Number(weatherResult.temperature)) + "°C").trim();
    }
    readonly property string weatherStr: {
        if (!SettingsService.desktopClockShowWeather || !weatherResult)
            return "";
        const temp = weatherTempStr;
        const desc = weatherResult.description ? (" · " + weatherResult.description) : "";
        return (temp + desc).trim();
    }
    readonly property bool hasMeta: SettingsService.desktopClockShowDate || weatherStr !== ""

    x: dragging ? x : Math.max(0, Math.min(Math.max(0, surfaceWidth - width), SettingsService.desktopClockX))
    y: dragging ? y : Math.max(0, Math.min(Math.max(0, surfaceHeight - height), SettingsService.desktopClockY))

    readonly property real padX: styleName === "card" ? 24 : 18
    readonly property real padY: styleName === "card" ? 20 : 14
    implicitWidth: Math.max(styleName === "card" ? 260 : 200, contentBox.implicitWidth + padX * 2)
    implicitHeight: Math.max(88, contentBox.implicitHeight + padY * 2)

    Timer {
        interval: SettingsService.desktopClockShowSeconds ? 1000 : 10000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    FileView {
        id: weatherCacheView

        path: XdgPaths.cacheDir + "/weather-cache.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const parsed = JSON.parse(text());
                if (parsed && parsed.result)
                    root.weatherResult = parsed.result;
                else if (parsed && parsed.temperature !== undefined)
                    root.weatherResult = parsed;
            } catch (e) {
            }
        }
    }

    // Soft native Qt6 outer shadow (never clips at card bounds)
    RectangularShadow {
        anchors.fill: cardFrame
        visible: root.useShadows && root.styleName === "card"
        radius: cardFrame.radius
        blur: 24
        spread: 0.08
        offset: Qt.vector2d(0, 6)
        color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.50 : 0.22)
    }

    // Card frame (or subtle selection bounds in Edit Mode)
    Rectangle {
        id: cardFrame

        anchors.fill: parent
        radius: Chrome.radiusXl
        color: root.styleName === "card"
            ? root.glassFill
            : (DesktopWidgetsService.editMode ? Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, 0.30) : "transparent")
        border.width: DesktopWidgetsService.editMode ? 1.5 : (root.styleName === "card" ? 1 : 0)
        border.color: DesktopWidgetsService.editMode ? Theme.accent : root.glassBorder

        // Subtle glass vertical sheen on card style
        Rectangle {
            visible: root.styleName === "card"
            anchors.fill: parent
            anchors.margins: 1
            radius: parent.radius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.isDark ? 0.09 : 0.11) }
                GradientStop { position: 0.42; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.14 : 0.03) }
            }
        }

        // Top specular rim highlight
        Rectangle {
            visible: root.styleName === "card"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: parent.radius * 0.7
            anchors.rightMargin: parent.radius * 0.7
            height: 1
            color: root.glassRim
        }
    }

    Item {
        id: contentBox

        anchors.centerIn: parent
        implicitWidth: styleName === "stacked" ? stackedRow.implicitWidth : (styleName === "card" ? cardLayout.implicitWidth : minimalLayout.implicitWidth)
        implicitHeight: styleName === "stacked" ? stackedRow.implicitHeight : (styleName === "card" ? cardLayout.implicitHeight : minimalLayout.implicitHeight)

        // ── STYLE 1: MINIMAL (Editorial Hero Typography) ──────────────────────
        ColumnLayout {
            id: minimalLayout

            visible: root.styleName === "minimal"
            anchors.centerIn: parent
            spacing: Math.round(8 * root.clockScale)

            Item {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: minTimeRow.implicitWidth
                implicitHeight: minTimeRow.implicitHeight

                RowLayout {
                    id: minTimeRow

                    spacing: Math.round(3 * root.clockScale)
                    layer.enabled: root.useShadows
                    layer.effect: MultiEffect {
                        shadowEnabled: true
                        shadowBlur: 0.65
                        shadowHorizontalOffset: 0
                        shadowVerticalOffset: 3
                        shadowColor: Qt.rgba(0, 0, 0, 0.58)
                        autoPaddingEnabled: true
                    }

                    Text {
                        text: root.hoursStr
                        font.family: Constants.fontFamily
                        font.pixelSize: Math.round(68 * root.clockScale)
                        font.weight: Font.Bold
                        font.letterSpacing: -2.0 * root.clockScale
                        font.features: ({ "tnum": 1 })
                        color: Theme.fg
                    }

                    Text {
                        text: ":"
                        font.family: Constants.fontFamily
                        font.pixelSize: Math.round(62 * root.clockScale)
                        font.weight: Font.Bold
                        color: root.safeAccent
                        Layout.alignment: Qt.AlignVCenter
                        Layout.bottomMargin: Math.round(5 * root.clockScale)
                    }

                    Text {
                        text: root.minsStr
                        font.family: Constants.fontFamily
                        font.pixelSize: Math.round(68 * root.clockScale)
                        font.weight: Font.Bold
                        font.letterSpacing: -2.0 * root.clockScale
                        font.features: ({ "tnum": 1 })
                        color: Theme.fg
                    }

                    ColumnLayout {
                        visible: SettingsService.desktopClockShowSeconds || root.amPmStr !== ""
                        Layout.alignment: Qt.AlignVCenter
                        Layout.leftMargin: Math.round(6 * root.clockScale)
                        spacing: 3

                        Rectangle {
                            visible: root.amPmStr !== ""
                            implicitWidth: minAmPmText.implicitWidth + 10
                            implicitHeight: minAmPmText.implicitHeight + 4
                            radius: 6
                            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                            border.width: 1
                            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45)

                            ThemedText {
                                id: minAmPmText
                                anchors.centerIn: parent
                                text: root.amPmStr
                                customSize: Math.round(10 * root.clockScale)
                                font.weight: Font.Bold
                                color: root.safeAccent
                            }
                        }

                        Text {
                            visible: SettingsService.desktopClockShowSeconds
                            text: ":" + root.secsStr
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(18 * root.clockScale)
                            font.weight: Font.DemiBold
                            font.features: ({ "tnum": 1 })
                            color: Theme.fg
                            opacity: 0.85
                        }
                    }
                }
            }

            // Frosted metadata pill beneath minimal time
            Item {
                visible: root.hasMeta
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: minMetaPill.implicitWidth
                implicitHeight: minMetaPill.implicitHeight

                RectangularShadow {
                    anchors.fill: minMetaPill
                    visible: root.useShadows
                    radius: minMetaPill.radius
                    blur: 16
                    spread: 0.04
                    offset: Qt.vector2d(0, 4)
                    color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.42 : 0.20)
                }

                Rectangle {
                    id: minMetaPill

                    implicitWidth: minMetaRow.implicitWidth + 24
                    implicitHeight: minMetaRow.implicitHeight + 12
                    radius: height / 2
                    color: root.pillFill
                    border.width: 1
                    border.color: root.glassBorder

                    RowLayout {
                        id: minMetaRow

                        anchors.centerIn: parent
                        spacing: 8

                        SvgIcon {
                            visible: SettingsService.desktopClockShowDate
                            icon: "calendar"
                            iconSize: Math.round(12 * root.clockScale)
                            flat: true
                            iconColor: root.safeAccent
                        }

                        ThemedText {
                            visible: SettingsService.desktopClockShowDate
                            text: root.dateStr
                            customSize: Math.round(12 * root.clockScale)
                            font.weight: Font.DemiBold
                            color: Theme.fg
                        }

                        Rectangle {
                            visible: SettingsService.desktopClockShowDate && root.weatherStr !== ""
                            width: 4
                            height: 4
                            radius: 2
                            color: root.safeAccent
                        }

                        ThemedText {
                            visible: root.weatherStr !== ""
                            text: root.weatherStr
                            customSize: Math.round(12 * root.clockScale)
                            font.weight: Font.Medium
                            color: Theme.fg
                            opacity: 0.88
                        }
                    }
                }
            }
        }

        // ── STYLE 2: STACKED (Poster Typography + Frosted Meta Badge) ─────────
        RowLayout {
            id: stackedRow

            visible: root.styleName === "stacked"
            anchors.centerIn: parent
            spacing: Math.round(16 * root.clockScale)

            Column {
                spacing: Math.round(-14 * root.clockScale)
                Layout.alignment: Qt.AlignVCenter
                layer.enabled: root.useShadows
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowBlur: 0.70
                    shadowHorizontalOffset: 0
                    shadowVerticalOffset: 4
                    shadowColor: Qt.rgba(0, 0, 0, 0.60)
                    autoPaddingEnabled: true
                }

                Text {
                    text: root.hoursStr
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(70 * root.clockScale)
                    font.weight: Font.Bold
                    font.letterSpacing: -2.4 * root.clockScale
                    font.features: ({ "tnum": 1 })
                    lineHeight: 0.88
                    color: Theme.fg
                }

                Text {
                    text: root.minsStr
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(70 * root.clockScale)
                    font.weight: Font.Bold
                    font.letterSpacing: -2.4 * root.clockScale
                    font.features: ({ "tnum": 1 })
                    lineHeight: 0.88
                    color: root.safeAccent
                }
            }

            // Frosted vertical metadata card so date/weather stay crisp on any wallpaper
            Item {
                visible: root.hasMeta || SettingsService.desktopClockShowSeconds || root.amPmStr !== ""
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: stackedMetaCard.implicitWidth
                implicitHeight: stackedMetaCard.implicitHeight

                RectangularShadow {
                    anchors.fill: stackedMetaCard
                    visible: root.useShadows
                    radius: stackedMetaCard.radius
                    blur: 18
                    spread: 0.05
                    offset: Qt.vector2d(0, 5)
                    color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.44 : 0.20)
                }

                Rectangle {
                    id: stackedMetaCard

                    implicitWidth: Math.max(122, stackedMetaCol.implicitWidth + 28)
                    implicitHeight: Math.max(Math.round(86 * root.clockScale), stackedMetaCol.implicitHeight + 20)
                    radius: Chrome.radiusLg
                    color: root.pillFill
                    border.width: 1
                    border.color: root.glassBorder

                    // Subtle left accent bar inside the badge
                    Rectangle {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 7
                        width: 3
                        height: Math.max(28, parent.height - 24)
                        radius: 1.5
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: root.safeAccent }
                            GradientStop { position: 1.0; color: Qt.rgba(root.safeAccent.r, root.safeAccent.g, root.safeAccent.b, 0.25) }
                        }
                    }

                    ColumnLayout {
                        id: stackedMetaCol

                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 18
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        spacing: 5

                        RowLayout {
                            spacing: 6

                            ThemedText {
                                visible: SettingsService.desktopClockShowDate
                                text: root.weekdayStr
                                customSize: Math.round(10 * root.clockScale)
                                font.weight: Font.Bold
                                font.letterSpacing: 1.1
                                color: root.safeAccent
                            }

                            Rectangle {
                                visible: root.amPmStr !== ""
                                implicitWidth: stAmPm.implicitWidth + 8
                                implicitHeight: stAmPm.implicitHeight + 3
                                radius: 5
                                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)

                                ThemedText {
                                    id: stAmPm
                                    anchors.centerIn: parent
                                    text: root.amPmStr
                                    customSize: Math.round(9 * root.clockScale)
                                    font.weight: Font.Bold
                                    color: root.safeAccent
                                }
                            }

                            ThemedText {
                                visible: SettingsService.desktopClockShowSeconds
                                text: ":" + root.secsStr
                                customSize: Math.round(11 * root.clockScale)
                                font.weight: Font.Bold
                                font.features: ({ "tnum": 1 })
                                color: Theme.fg
                                opacity: 0.85
                            }
                        }

                        ThemedText {
                            visible: SettingsService.desktopClockShowDate
                            text: root.shortDateStr
                            customSize: Math.round(17 * root.clockScale)
                            font.weight: Font.Bold
                            color: Theme.fg
                        }

                        ThemedText {
                            visible: root.weatherStr !== ""
                            text: root.weatherStr
                            customSize: Math.round(11 * root.clockScale)
                            font.weight: Font.Medium
                            color: Theme.fg
                            opacity: 0.82
                        }
                    }
                }
            }
        }

        // ── STYLE 3: CARD (Frosted Glass Editorial Card) ──────────────────────
        ColumnLayout {
            id: cardLayout

            visible: root.styleName === "card"
            anchors.centerIn: parent
            spacing: Math.round(10 * root.clockScale)

            RowLayout {
                Layout.fillWidth: true
                spacing: 12

                RowLayout {
                    spacing: 6

                    Rectangle {
                        width: 7
                        height: 7
                        radius: 3.5
                        color: root.safeAccent
                    }

                    ThemedText {
                        text: root.weekdayStr
                        customSize: Math.round(10 * root.clockScale)
                        font.weight: Font.Bold
                        font.letterSpacing: 1.2
                        color: root.safeAccent
                    }
                }

                Item { Layout.fillWidth: true; implicitWidth: 10 }

                Rectangle {
                    visible: root.weatherTempStr !== ""
                    implicitWidth: cardWeatherText.implicitWidth + 14
                    implicitHeight: cardWeatherText.implicitHeight + 6
                    radius: height / 2
                    color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.08 : 0.07)

                    ThemedText {
                        id: cardWeatherText
                        anchors.centerIn: parent
                        text: root.weatherTempStr
                        customSize: Math.round(11 * root.clockScale)
                        font.weight: Font.DemiBold
                        color: Theme.fg
                    }
                }
            }

            RowLayout {
                spacing: Math.round(2 * root.clockScale)

                Text {
                    text: root.hoursStr
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(48 * root.clockScale)
                    font.weight: Font.Bold
                    font.letterSpacing: -1.4 * root.clockScale
                    font.features: ({ "tnum": 1 })
                    color: Theme.fg
                }

                Text {
                    text: ":"
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(44 * root.clockScale)
                    font.weight: Font.Bold
                    color: root.safeAccent
                    Layout.alignment: Qt.AlignVCenter
                    Layout.bottomMargin: Math.round(4 * root.clockScale)
                }

                Text {
                    text: root.minsStr
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(48 * root.clockScale)
                    font.weight: Font.Bold
                    font.letterSpacing: -1.4 * root.clockScale
                    font.features: ({ "tnum": 1 })
                    color: Theme.fg
                }

                Text {
                    visible: SettingsService.desktopClockShowSeconds
                    text: ":" + root.secsStr
                    font.family: Constants.fontFamily
                    font.pixelSize: Math.round(20 * root.clockScale)
                    font.weight: Font.DemiBold
                    font.features: ({ "tnum": 1 })
                    color: Theme.fg
                    opacity: 0.65
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: Math.round(7 * root.clockScale)
                    Layout.leftMargin: 3
                }

                Rectangle {
                    visible: root.amPmStr !== ""
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: Math.round(8 * root.clockScale)
                    Layout.leftMargin: 6
                    implicitWidth: cardAmPmText.implicitWidth + 10
                    implicitHeight: cardAmPmText.implicitHeight + 4
                    radius: 6
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)

                    ThemedText {
                        id: cardAmPmText
                        anchors.centerIn: parent
                        text: root.amPmStr
                        customSize: Math.round(10 * root.clockScale)
                        font.weight: Font.Bold
                        color: root.safeAccent
                    }
                }
            }

            Rectangle {
                visible: root.hasMeta
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: root.glassBorder
            }

            RowLayout {
                visible: root.hasMeta
                Layout.fillWidth: true
                spacing: 8

                SvgIcon {
                    visible: SettingsService.desktopClockShowDate
                    icon: "calendar"
                    iconSize: Math.round(12 * root.clockScale)
                    flat: true
                    iconColor: root.safeAccent
                }

                ThemedText {
                    visible: SettingsService.desktopClockShowDate
                    text: root.fullDateStr
                    customSize: Math.round(12 * root.clockScale)
                    font.weight: Font.DemiBold
                    color: Theme.fg
                    opacity: 0.90
                }

                Item { Layout.fillWidth: true; implicitWidth: 6 }

                ThemedText {
                    visible: root.weatherResult && root.weatherResult.description && SettingsService.desktopClockShowWeather
                    text: root.weatherResult && root.weatherResult.description ? String(root.weatherResult.description) : ""
                    customSize: Math.round(11 * root.clockScale)
                    color: Theme.fg
                    opacity: 0.68
                }
            }
        }
    }

    Rectangle {
        visible: DesktopWidgetsService.editMode
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 8
        width: 24
        height: 24
        radius: 12
        color: Theme.accent

        SvgIcon {
            anchors.centerIn: parent
            icon: "move"
            iconSize: 12
            flat: true
            iconColor: Theme.isDark ? Theme.opaqueBg : "#ffffff"
        }
    }

    MouseArea {
        id: dragArea

        property real startGlobalX: 0
        property real startGlobalY: 0
        property real originX: 0
        property real originY: 0

        anchors.fill: parent
        enabled: root.canDrag
        cursorShape: root.dragging ? Qt.ClosedHandCursor : (root.canDrag ? Qt.OpenHandCursor : Qt.ArrowCursor)
        onPressed: (mouse) => {
            const pt = mapToItem(root.parent, mouse.x, mouse.y);
            startGlobalX = pt.x;
            startGlobalY = pt.y;
            originX = root.x;
            originY = root.y;
            root.dragging = true;
            DesktopWidgetsService.activeDragCount += 1;
        }
        onPositionChanged: (mouse) => {
            if (!root.dragging)
                return;
            const pt = mapToItem(root.parent, mouse.x, mouse.y);
            const nextX = originX + (pt.x - startGlobalX);
            const nextY = originY + (pt.y - startGlobalY);
            root.x = Math.max(0, Math.min(Math.max(0, root.surfaceWidth - root.width), nextX));
            root.y = Math.max(0, Math.min(Math.max(0, root.surfaceHeight - root.height), nextY));
        }
        onReleased: {
            if (!root.dragging)
                return;
            const snappedX = Math.max(0, Math.min(Math.max(0, root.surfaceWidth - root.width), DesktopWidgetsService.snap(root.x)));
            const snappedY = Math.max(0, Math.min(Math.max(0, root.surfaceHeight - root.height), DesktopWidgetsService.snap(root.y)));
            root.x = snappedX;
            root.y = snappedY;
            SettingsService.desktopClockX = snappedX;
            SettingsService.desktopClockY = snappedY;
            root.dragging = false;
            DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
        }
        onCanceled: {
            if (root.dragging) {
                root.dragging = false;
                DesktopWidgetsService.activeDragCount = Math.max(0, DesktopWidgetsService.activeDragCount - 1);
            }
        }
    }
}
