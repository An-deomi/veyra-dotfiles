import QtQuick
import QtQuick.Layouts

// Native Veyra v2 Desktop Widget: Retro Neo-Cartoon Split-Flap Pixel Clock.
// Pure QtQuick + QtQuick.Layouts; zero qs.Core imports, zero
// Qt5Compat.GraphicalEffects, zero background daemons.
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var colors: pluginApi ? pluginApi.colors : null
    readonly property var eco: pluginApi ? pluginApi.eco : null
    readonly property bool editMode: Boolean(pluginApi && pluginApi.editMode)
    readonly property bool ecoMax: Boolean(eco && eco.isMax)
    readonly property bool desktopCovered: Boolean(eco && eco.desktopCovered)
    readonly property var widgetData: (pluginApi && pluginApi.widgetData && typeof pluginApi.widgetData === "object")
        ? pluginApi.widgetData
        : ({})

    // Persisted preferences
    readonly property bool use24Hour: widgetData.use24Hour !== false
    readonly property bool showSeconds: Boolean(widgetData.showSeconds)
    readonly property string frameMode: String(widgetData.frameMode || "card") === "float" ? "float" : "card"
    readonly property bool isCard: frameMode === "card"

    // Live Matugen / Veyra palette with safe pre-injection defaults
    readonly property color colSurface0: tokens ? tokens.surface0 : (colors ? colors.opaqueBg : "#111018")
    readonly property color colSurface1: tokens ? tokens.surface1 : (colors ? colors.bgSecondary : "#1b1826")
    readonly property color colSurface2: tokens ? tokens.surface2 : (colors ? colors.bgTertiary : "#252136")
    readonly property color colSurfaceAccent: tokens ? tokens.surfaceAccentWarm : (colors ? colors.bgAccent : "#31244a")
    readonly property color colText: tokens ? tokens.textPrimary : (colors ? colors.fg : "#e8e3f5")
    readonly property color colMuted: tokens ? tokens.textMuted : (colors ? colors.muted : "#9c95b0")
    readonly property color colAccent: tokens ? tokens.accent : (colors ? colors.accent : "#a77ef5")
    readonly property color colOutline: tokens ? tokens.outlineStrong : (colors ? colors.border : "#5c5375")
    readonly property color colShadow: tokens ? tokens.hardShadowColor : "#b8000000"
    readonly property string fontDisplay: tokens ? tokens.displayFontFamily : "monospace"

    property string hourText: "00"
    property string minuteText: "00"
    property string secondText: "00"
    property string ampmText: "AM"
    property string dateText: "FRI · DEC 25"
    property bool colonVisible: true
    property int nextIntervalMs: 1000

    readonly property int shadowOffset: 4

    implicitWidth: 264
    implicitHeight: 136

    function twoDigit(n) {
        const v = Math.max(0, Math.floor(Number(n) || 0));
        return (v < 10 ? "0" : "") + v;
    }

    function updateClock() {
        const now = new Date();
        let h = now.getHours();
        const m = now.getMinutes();
        const s = now.getSeconds();

        if (!root.use24Hour) {
            root.ampmText = h >= 12 ? "PM" : "AM";
            h = h % 12;
            if (h === 0)
                h = 12;
        }
        root.hourText = root.twoDigit(h);
        root.minuteText = root.twoDigit(m);
        root.secondText = root.twoDigit(s);

        const days = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"];
        const months = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"];
        root.dateText = days[now.getDay()] + " · " + months[now.getMonth()] + " " + now.getDate();

        if (root.showSeconds || !root.ecoMax) {
            root.colonVisible = root.ecoMax ? true : ((s % 2) === 0);
            root.nextIntervalMs = 1000;
        } else {
            root.colonVisible = true;
            const msToNextMin = (60 - s) * 1000 - now.getMilliseconds() + 50;
            root.nextIntervalMs = Math.max(1000, msToNextMin);
        }
    }

    function persistData(patch) {
        if (pluginApi && typeof pluginApi.updateWidgetData === "function")
            pluginApi.updateWidgetData(patch);
    }

    function playSound(kind) {
        if (pluginApi && typeof pluginApi.playUiSound === "function")
            pluginApi.playUiSound(kind);
    }

    onUse24HourChanged: updateClock()
    onShowSecondsChanged: {
        updateClock();
        if (!root.desktopCovered)
            clockTimer.restart();
    }
    onEcoMaxChanged: {
        updateClock();
        if (!root.desktopCovered)
            clockTimer.restart();
    }
    onDesktopCoveredChanged: {
        if (!root.desktopCovered) {
            updateClock();
            clockTimer.restart();
        }
    }

    Component.onCompleted: updateClock()

    Timer {
        id: clockTimer

        interval: root.nextIntervalMs
        repeat: true
        running: !root.desktopCovered
        onTriggered: {
            root.updateClock();
            interval = root.nextIntervalMs;
        }
    }

    HoverHandler {
        id: cardHover
    }

    // Hard-offset shadow (strictly inside bounds)
    Rectangle {
        visible: root.isCard
        x: root.shadowOffset
        y: root.shadowOffset
        width: Math.max(0, root.width - root.shadowOffset)
        height: Math.max(0, root.height - root.shadowOffset)
        radius: 6
        color: root.colShadow
    }

    // Main Neo-Cartoon frame
    Rectangle {
        x: 0
        y: 0
        width: root.isCard ? Math.max(0, root.width - root.shadowOffset) : root.width
        height: root.isCard ? Math.max(0, root.height - root.shadowOffset) : root.height
        radius: 6
        color: root.isCard ? root.colSurface0 : "transparent"
        border.width: root.isCard ? 2 : 0
        border.color: root.colOutline

        // Pixel corner rivets in Card mode
        Rectangle { visible: root.isCard; x: 5; y: 5; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }
        Rectangle { visible: root.isCard; x: parent.width - 8; y: 5; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }
        Rectangle { visible: root.isCard; x: 5; y: parent.height - 8; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }
        Rectangle { visible: root.isCard; x: parent.width - 8; y: parent.height - 8; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 9
            anchors.bottomMargin: 9
            spacing: 7

            // Split-flap digits row
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                // Hour flap tile
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        x: 2
                        y: 3
                        width: Math.max(0, parent.width - 2)
                        height: Math.max(0, parent.height - 3)
                        radius: 5
                        color: root.colShadow
                    }

                    Rectangle {
                        x: 0
                        y: 0
                        width: Math.max(0, parent.width - 2)
                        height: Math.max(0, parent.height - 3)
                        radius: 5
                        color: root.colSurface1
                        border.width: 2
                        border.color: root.colOutline
                        clip: true

                        // Subtle upper-half highlight tint
                        Rectangle {
                            x: 0
                            y: 0
                            width: parent.width
                            height: Math.floor(parent.height / 2)
                            color: Qt.rgba(1, 1, 1, 0.04)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: root.hourText
                            font.family: root.fontDisplay
                            font.pixelSize: 44
                            font.bold: true
                            color: root.colText
                        }

                        // Horizontal split-flap seam
                        Rectangle {
                            x: 0
                            y: Math.floor(parent.height / 2) - 1
                            width: parent.width
                            height: 2
                            color: root.colSurface0
                            opacity: 0.9
                        }

                        // Side hinge pins
                        Rectangle { x: 0; y: Math.floor(parent.height / 2) - 4; width: 4; height: 8; color: root.colOutline }
                        Rectangle { x: parent.width - 4; y: Math.floor(parent.height / 2) - 4; width: 4; height: 8; color: root.colOutline }

                        // AM/PM chip inside hour tile in 12H mode
                        Rectangle {
                            visible: !root.use24Hour
                            x: 6
                            y: 5
                            implicitWidth: ampmLbl.implicitWidth + 6
                            implicitHeight: 13
                            radius: 2
                            color: root.colSurfaceAccent
                            border.width: 1
                            border.color: root.colAccent

                            Text {
                                id: ampmLbl
                                anchors.centerIn: parent
                                text: root.ampmText
                                font.family: root.fontDisplay
                                font.pixelSize: 7
                                font.bold: true
                                color: root.colAccent
                            }
                        }
                    }
                }

                // Blinking pixel colon (static in Eco Max)
                Column {
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 12

                    Rectangle {
                        width: 7
                        height: 7
                        color: root.colonVisible ? root.colAccent : root.colSurface2
                        border.width: 1
                        border.color: root.colOutline
                    }

                    Rectangle {
                        width: 7
                        height: 7
                        color: root.colonVisible ? root.colAccent : root.colSurface2
                        border.width: 1
                        border.color: root.colOutline
                    }
                }

                // Minute flap tile
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        x: 2
                        y: 3
                        width: Math.max(0, parent.width - 2)
                        height: Math.max(0, parent.height - 3)
                        radius: 5
                        color: root.colShadow
                    }

                    Rectangle {
                        x: 0
                        y: 0
                        width: Math.max(0, parent.width - 2)
                        height: Math.max(0, parent.height - 3)
                        radius: 5
                        color: root.colSurface1
                        border.width: 2
                        border.color: root.colOutline
                        clip: true

                        Rectangle {
                            x: 0
                            y: 0
                            width: parent.width
                            height: Math.floor(parent.height / 2)
                            color: Qt.rgba(1, 1, 1, 0.04)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: root.minuteText
                            font.family: root.fontDisplay
                            font.pixelSize: 44
                            font.bold: true
                            color: root.colText
                        }

                        Rectangle {
                            x: 0
                            y: Math.floor(parent.height / 2) - 1
                            width: parent.width
                            height: 2
                            color: root.colSurface0
                            opacity: 0.9
                        }

                        Rectangle { x: 0; y: Math.floor(parent.height / 2) - 4; width: 4; height: 8; color: root.colOutline }
                        Rectangle { x: parent.width - 4; y: Math.floor(parent.height / 2) - 4; width: 4; height: 8; color: root.colOutline }

                        // Optional seconds corner badge
                        Rectangle {
                            visible: root.showSeconds
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 5
                            implicitWidth: secLbl.implicitWidth + 6
                            implicitHeight: 14
                            radius: 2
                            color: root.colSurfaceAccent
                            border.width: 1
                            border.color: root.colAccent

                            Text {
                                id: secLbl
                                anchors.centerIn: parent
                                text: root.secondText
                                font.family: root.fontDisplay
                                font.pixelSize: 8
                                font.bold: true
                                color: root.colAccent
                            }
                        }
                    }
                }
            }

            // Bottom date bar + hover-only quick pills
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 18
                spacing: 6

                Text {
                    text: root.dateText
                    font.family: root.fontDisplay
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1.0
                    color: root.isCard ? root.colMuted : root.colText
                    style: root.isCard ? Text.Normal : Text.Outline
                    styleColor: root.colShadow
                    Layout.alignment: Qt.AlignVCenter
                }

                Item { Layout.fillWidth: true }

                Row {
                    visible: cardHover.hovered && !root.editMode
                    spacing: 4
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        implicitWidth: fmtTxt.implicitWidth + 8
                        implicitHeight: 17
                        radius: 3
                        color: root.colSurface1
                        border.width: 1
                        border.color: root.colOutline

                        Text {
                            id: fmtTxt
                            anchors.centerIn: parent
                            text: root.use24Hour ? "24H" : "12H"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.colText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playSound("ui-tick");
                                root.persistData({ "use24Hour": !root.use24Hour });
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: secPillTxt.implicitWidth + 8
                        implicitHeight: 17
                        radius: 3
                        color: root.showSeconds ? root.colSurfaceAccent : root.colSurface1
                        border.width: 1
                        border.color: root.showSeconds ? root.colAccent : root.colOutline

                        Text {
                            id: secPillTxt
                            anchors.centerIn: parent
                            text: "SEC"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.showSeconds ? root.colAccent : root.colMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playSound("ui-tick");
                                root.persistData({ "showSeconds": !root.showSeconds });
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: frameTxt.implicitWidth + 8
                        implicitHeight: 17
                        radius: 3
                        color: root.colSurface1
                        border.width: 1
                        border.color: root.colOutline

                        Text {
                            id: frameTxt
                            anchors.centerIn: parent
                            text: root.isCard ? "CARD" : "FLOAT"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.colText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playSound("ui-tick");
                                root.persistData({ "frameMode": root.isCard ? "float" : "card" });
                            }
                        }
                    }
                }

                Text {
                    visible: !(cardHover.hovered && !root.editMode)
                    text: root.use24Hour ? "24H" : root.ampmText
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: root.colAccent
                    style: root.isCard ? Text.Normal : Text.Outline
                    styleColor: root.colShadow
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }
}
