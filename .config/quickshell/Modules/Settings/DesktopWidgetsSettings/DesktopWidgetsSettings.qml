import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Desktop & Widgets"
    pageDescription: "Design your desktop canvas with live clock styles, calendar, sticky notes, and the 60 FPS audio visualizer."
    pageIcon: "widgets"

    property date previewNow: new Date()
    readonly property string previewHour: {
        const h = previewNow.getHours();
        const d = SettingsService.clock24h ? h : ((h % 12) || 12);
        return d < 10 ? ("0" + d) : String(d);
    }
    readonly property string previewMin: {
        const m = previewNow.getMinutes();
        return m < 10 ? ("0" + m) : String(m);
    }
    readonly property string previewSec: {
        const s = previewNow.getSeconds();
        return s < 10 ? ("0" + s) : String(s);
    }
    readonly property string previewAmPm: SettingsService.clock24h ? "" : (previewNow.getHours() >= 12 ? "PM" : "AM")
    readonly property string previewDate: Qt.formatDate(previewNow, "ddd, MMM d")
    readonly property string previewMonth: Qt.formatDate(previewNow, "MMMM yyyy")
    readonly property color safeAccent: ColorUtils.ensureContrast(Theme.accent, Theme.opaqueBg, 3.6)

    Timer {
        interval: 1000
        repeat: true
        running: root.visible
        triggeredOnStart: true
        onTriggered: root.previewNow = new Date()
    }

    // ── LIVE WIDGET STUDIO PREVIEW & QUICK DECK ──────────────────────────────
    AppGroup {
        title: "Widget Studio"
        icon: "sparkles"

        // Miniature desktop wallpaper preview reflecting live widget settings
        Rectangle {
            id: studioPreview

            Layout.fillWidth: true
            Layout.preferredHeight: 212
            radius: Chrome.radiusXl
            color: Theme.opaqueBg
            border.width: Chrome.borderWidth
            border.color: Chrome.borderColor
            clip: true

            Image {
                anchors.fill: parent
                source: WallpaperManager.currentWallpaperPath !== "" ? ("file://" + WallpaperManager.currentWallpaperPath) : ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
                visible: status === Image.Ready
            }

            // Subtle vignette so preview widgets read cleanly on any wallpaper
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.34) }
                    GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.16) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.48) }
                }
            }

            // Top mini bar hint
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.topMargin: 8
                width: 94
                height: 10
                radius: 5
                color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, 0.85)
                border.width: 1
                border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.16)
            }

            // Mini Clock preview (left)
            Item {
                visible: SettingsService.desktopWidgetsEnabled && SettingsService.desktopClockEnabled
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.leftMargin: 18
                anchors.topMargin: 28
                width: SettingsService.desktopClockStyle === "card" ? 154 : 148
                height: 82

                Rectangle {
                    visible: SettingsService.desktopClockStyle === "card"
                    anchors.fill: parent
                    radius: 12
                    color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, SettingsService.desktopWidgetsOpacity)
                    border.width: 1
                    border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.16)
                }

                // Minimal mini preview
                Column {
                    visible: SettingsService.desktopClockStyle === "minimal"
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Row {
                        spacing: 1
                        Text {
                            text: root.previewHour
                            font.family: Constants.fontFamily
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            color: Theme.fg
                        }
                        Text {
                            text: ":"
                            font.family: Constants.fontFamily
                            font.pixelSize: 26
                            font.weight: Font.Bold
                            color: root.safeAccent
                        }
                        Text {
                            text: root.previewMin
                            font.family: Constants.fontFamily
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            color: Theme.fg
                        }
                    }

                    Rectangle {
                        visible: SettingsService.desktopClockShowDate
                        width: minPrevDate.implicitWidth + 14
                        height: 18
                        radius: 9
                        color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, Math.max(0.55, SettingsService.desktopWidgetsOpacity * 0.88))
                        border.width: 1
                        border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14)

                        ThemedText {
                            id: minPrevDate
                            anchors.centerIn: parent
                            text: root.previewDate
                            customSize: 8
                            font.weight: Font.DemiBold
                            color: Theme.fg
                        }
                    }
                }

                // Stacked mini preview
                Row {
                    visible: SettingsService.desktopClockStyle === "stacked"
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Column {
                        spacing: -7
                        Text {
                            text: root.previewHour
                            font.family: Constants.fontFamily
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            lineHeight: 0.88
                            color: Theme.fg
                        }
                        Text {
                            text: root.previewMin
                            font.family: Constants.fontFamily
                            font.pixelSize: 28
                            font.weight: Font.Bold
                            lineHeight: 0.88
                            color: root.safeAccent
                        }
                    }

                    Rectangle {
                        visible: SettingsService.desktopClockShowDate || root.previewAmPm !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: 72
                        height: 44
                        radius: 8
                        color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, Math.max(0.55, SettingsService.desktopWidgetsOpacity * 0.88))
                        border.width: 1
                        border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14)

                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: 4
                            width: 2
                            height: 26
                            radius: 1
                            color: root.safeAccent
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            spacing: 2

                            ThemedText {
                                text: root.previewAmPm !== "" ? root.previewAmPm : "LIVE"
                                customSize: 7
                                font.weight: Font.Bold
                                color: root.safeAccent
                            }
                            ThemedText {
                                text: root.previewDate
                                customSize: 8
                                font.weight: Font.Bold
                                color: Theme.fg
                            }
                        }
                    }
                }

                // Card mini preview
                Column {
                    visible: SettingsService.desktopClockStyle === "card"
                    anchors.fill: parent
                    anchors.margins: 10
                    spacing: 3

                    Row {
                        spacing: 4
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 5
                            height: 5
                            radius: 2.5
                            color: root.safeAccent
                        }
                        ThemedText {
                            text: Qt.formatDate(root.previewNow, "dddd").toUpperCase()
                            customSize: 7
                            font.weight: Font.Bold
                            color: root.safeAccent
                        }
                    }

                    Row {
                        spacing: 1
                        Text {
                            text: root.previewHour
                            font.family: Constants.fontFamily
                            font.pixelSize: 22
                            font.weight: Font.Bold
                            color: Theme.fg
                        }
                        Text {
                            text: ":"
                            font.family: Constants.fontFamily
                            font.pixelSize: 20
                            font.weight: Font.Bold
                            color: root.safeAccent
                        }
                        Text {
                            text: root.previewMin
                            font.family: Constants.fontFamily
                            font.pixelSize: 22
                            font.weight: Font.Bold
                            color: Theme.fg
                        }
                    }

                    ThemedText {
                        visible: SettingsService.desktopClockShowDate
                        text: root.previewDate
                        customSize: 8
                        color: Theme.fg
                        opacity: 0.78
                    }
                }
            }

            // Mini Sticky Note preview (bottom-left)
            Rectangle {
                visible: SettingsService.desktopWidgetsEnabled && SettingsService.desktopStickyNotesEnabled
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.leftMargin: 18
                anchors.bottomMargin: 28
                width: 118
                height: 62
                radius: 10
                color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, SettingsService.desktopWidgetsOpacity)
                border.width: 1
                border.color: Qt.rgba(root.safeAccent.r, root.safeAccent.g, root.safeAccent.b, 0.35)

                Column {
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 4

                    Row {
                        spacing: 5
                        Rectangle { width: 2.5; height: 9; radius: 1.25; color: root.safeAccent; anchors.verticalCenter: parent.verticalCenter }
                        ThemedText { text: "Quick Tasks"; customSize: 8; font.weight: Font.Bold; color: Theme.fg }
                    }

                    Rectangle { width: parent.width; height: 1; color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.12) }
                    Rectangle { width: parent.width * 0.78; height: 4; radius: 2; color: Theme.fg; opacity: 0.32 }
                    Rectangle { width: parent.width * 0.56; height: 4; radius: 2; color: Theme.fg; opacity: 0.22 }
                }
            }

            // Mini Calendar preview (right)
            Rectangle {
                visible: SettingsService.desktopWidgetsEnabled && SettingsService.desktopCalendarEnabled
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.rightMargin: 18
                anchors.topMargin: 28
                width: 122
                height: 116
                radius: 12
                color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, SettingsService.desktopWidgetsOpacity)
                border.width: 1
                border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.16)

                Column {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 6

                    ThemedText {
                        text: root.previewMonth
                        customSize: 8
                        font.weight: Font.Bold
                        color: Theme.fg
                    }

                    Grid {
                        columns: 7
                        spacing: 4
                        Repeater {
                            model: 28
                            Rectangle {
                                required property int index
                                width: 10
                                height: 10
                                radius: 5
                                color: index === 12 ? Theme.accent : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.14)
                            }
                        }
                    }
                }
            }

            // Mini Audio Visualizer bars (bottom-center)
            Row {
                visible: SettingsService.desktopCavaEnabled
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                spacing: 3
                opacity: SettingsService.desktopCavaOpacity

                Repeater {
                    model: [6, 12, 18, 10, 22, 28, 16, 26, 32, 24, 18, 28, 22, 12, 16, 10, 6]
                    Rectangle {
                        required property int modelData
                        required property int index
                        anchors.bottom: parent.bottom
                        width: 4
                        height: modelData
                        radius: 2
                        color: index % 2 === 0 ? Theme.accent : root.safeAccent
                    }
                }
            }

            // Empty-canvas overlay if all desktop widgets are turned off
            ThemedText {
                visible: !SettingsService.desktopWidgetsEnabled && !SettingsService.desktopCavaEnabled
                anchors.centerIn: parent
                text: "Desktop widgets hidden — enable any card below to preview"
                customSize: 11
                color: Theme.fg
                opacity: 0.75
            }
        }

        // 4-card Quick Toggle Deck
        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: Constants.sizeXs
            rowSpacing: Constants.sizeXs

            Repeater {
                model: [
                    { key: "clock", label: "Clock", icon: "clock", active: SettingsService.desktopWidgetsEnabled && SettingsService.desktopClockEnabled, sub: SettingsService.desktopClockStyle },
                    { key: "calendar", label: "Calendar", icon: "calendar", active: SettingsService.desktopWidgetsEnabled && SettingsService.desktopCalendarEnabled, sub: SettingsService.desktopCalendarShowNotes ? "Reminders" : "Monthly" },
                    { key: "notes", label: "Sticky Notes", icon: "clipboard", active: SettingsService.desktopWidgetsEnabled && SettingsService.desktopStickyNotesEnabled, sub: DesktopWidgetsService.noteCount + " note" + (DesktopWidgetsService.noteCount === 1 ? "" : "s") },
                    { key: "cava", label: "Visualizer", icon: "music", active: SettingsService.desktopCavaEnabled, sub: SettingsService.desktopCavaStyle }
                ]

                delegate: Rectangle {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.preferredHeight: 62
                    radius: Chrome.radiusMd
                    color: modelData.active ? Chrome.accentTint : (cardHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                    border.width: modelData.active ? 1.5 : Chrome.borderWidth
                    border.color: modelData.active ? Theme.accent : (cardHover.hovered ? Theme.border : Chrome.borderColor)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Rectangle {
                            width: 30
                            height: 30
                            radius: Chrome.radiusSm
                            color: modelData.active ? Theme.accent : Theme.bgSecondary

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: modelData.icon
                                iconSize: 14
                                flat: true
                                iconColor: modelData.active
                                    ? (ColorUtils.isDark(Theme.accent) ? "#ffffff" : Theme.opaqueBg)
                                    : Theme.muted
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1

                            ThemedText {
                                text: modelData.label
                                customSize: 11
                                font.weight: Font.Bold
                                color: Theme.fg
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            ThemedText {
                                text: modelData.active ? modelData.sub : "Off"
                                customSize: 10
                                color: modelData.active ? root.safeAccent : Theme.muted
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }

                    HoverHandler { id: cardHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            if (modelData.key === "clock") {
                                if (!SettingsService.desktopWidgetsEnabled) {
                                    SettingsService.desktopWidgetsEnabled = true;
                                    SettingsService.desktopClockEnabled = true;
                                } else {
                                    SettingsService.desktopClockEnabled = !SettingsService.desktopClockEnabled;
                                }
                            } else if (modelData.key === "calendar") {
                                if (!SettingsService.desktopWidgetsEnabled) {
                                    SettingsService.desktopWidgetsEnabled = true;
                                    SettingsService.desktopCalendarEnabled = true;
                                } else {
                                    SettingsService.desktopCalendarEnabled = !SettingsService.desktopCalendarEnabled;
                                }
                            } else if (modelData.key === "notes") {
                                if (!SettingsService.desktopWidgetsEnabled) {
                                    SettingsService.desktopWidgetsEnabled = true;
                                    SettingsService.desktopStickyNotesEnabled = true;
                                } else {
                                    SettingsService.desktopStickyNotesEnabled = !SettingsService.desktopStickyNotesEnabled;
                                }
                                if (SettingsService.desktopStickyNotesEnabled && DesktopWidgetsService.noteCount === 0)
                                    DesktopWidgetsService.addStickyNote();
                            } else if (modelData.key === "cava") {
                                SettingsService.desktopCavaEnabled = !SettingsService.desktopCavaEnabled;
                                SettingsService.saveSettings();
                            }
                        }
                    }
                }
            }
        }

        // Studio Action Bar
        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeXs

            ThemeButton {
                text: DesktopWidgetsService.editMode ? "Finish Editing" : "Edit Desktop Layout"
                primary: true
                onClicked: DesktopWidgetsService.editMode = !DesktopWidgetsService.editMode
            }

            ThemeButton {
                text: "+ New Sticky Note"
                enabled: DesktopWidgetsService.noteCount < DesktopWidgetsService.maxStickyNotes
                onClicked: {
                    SettingsService.desktopWidgetsEnabled = true;
                    SettingsService.desktopStickyNotesEnabled = true;
                    DesktopWidgetsService.addStickyNote();
                }
            }

            Item { Layout.fillWidth: true }

            ThemeButton {
                text: "Reset Positions"
                onClicked: DesktopWidgetsService.resetLayout(1920, 1080)
            }
        }
    }

    AppGroup {
        title: "Desktop Layer & Layout"
        icon: "widgets"

        SettingToggle {
            label: "Enable Desktop Widgets"
            description: "Show widgets on the wallpaper layer behind all windows (auto-hidden in Game Mode)."
            checked: SettingsService.desktopWidgetsEnabled
            onToggled: (checked) => {
                SettingsService.desktopWidgetsEnabled = checked;
            }
        }

        SettingToggle {
            label: "Lock Widget Positions"
            description: "Prevent accidental dragging unless Edit Desktop Layout is active."
            checked: SettingsService.desktopWidgetsLocked
            onToggled: (checked) => {
                SettingsService.desktopWidgetsLocked = checked;
            }
        }

        SettingToggle {
            label: "Snap to 16px Grid"
            description: "Align dragged desktop widgets cleanly to a 16-pixel grid."
            checked: SettingsService.desktopWidgetsSnapGrid
            onToggled: (checked) => {
                SettingsService.desktopWidgetsSnapGrid = checked;
            }
        }

        SettingSpinBox {
            label: "Widget Surface Opacity"
            description: "Background translucency of desktop cards and sticky notes."
            from: 0.2
            to: 1.0
            stepSize: 0.05
            decimals: 2
            value: SettingsService.desktopWidgetsOpacity
            defaultValue: 0.82
            onMoved: (val) => {
                SettingsService.desktopWidgetsOpacity = Math.round(val * 100) / 100;
            }
        }
    }

    AppGroup {
        title: "Desktop Clock"
        icon: "clock"

        SettingToggle {
            label: "Show Desktop Clock"
            description: "Display a live clock widget on your desktop wallpaper."
            checked: SettingsService.desktopClockEnabled
            onToggled: (checked) => {
                SettingsService.desktopClockEnabled = checked;
            }
        }

        // Visual Clock Style Picker Cards
        GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: Constants.sizeSm
            rowSpacing: Constants.sizeSm

            Repeater {
                model: [
                    { value: "minimal", title: "Minimal", subtitle: "Hero display + glass pill" },
                    { value: "stacked", title: "Stacked", subtitle: "Poster digits + meta badge" },
                    { value: "card", title: "Card", subtitle: "Frosted glass editorial card" }
                ]

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool selected: SettingsService.desktopClockStyle === modelData.value

                    Layout.fillWidth: true
                    Layout.preferredHeight: 112
                    radius: Chrome.radiusLg
                    color: selected ? Chrome.accentTint : (styleHover.hovered ? Theme.bgSecondary : Theme.bgTertiary)
                    border.width: selected ? 1.5 : Chrome.borderWidth
                    border.color: selected ? Theme.accent : Chrome.borderColor

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6

                        // Miniature visual sample
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: Chrome.radiusSm
                            color: Qt.rgba(Theme._rawBg.r, Theme._rawBg.g, Theme._rawBg.b, 0.72)
                            border.width: 1
                            border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10)

                            Row {
                                visible: modelData.value === "minimal"
                                anchors.centerIn: parent
                                spacing: 1
                                Text { text: root.previewHour; font.family: Constants.fontFamily; font.pixelSize: 22; font.weight: Font.Bold; color: Theme.fg }
                                Text { text: ":"; font.family: Constants.fontFamily; font.pixelSize: 20; font.weight: Font.Bold; color: root.safeAccent }
                                Text { text: root.previewMin; font.family: Constants.fontFamily; font.pixelSize: 22; font.weight: Font.Bold; color: Theme.fg }
                            }

                            Row {
                                visible: modelData.value === "stacked"
                                anchors.centerIn: parent
                                spacing: 6
                                Column {
                                    spacing: -5
                                    Text { text: root.previewHour; font.family: Constants.fontFamily; font.pixelSize: 18; font.weight: Font.Bold; lineHeight: 0.88; color: Theme.fg }
                                    Text { text: root.previewMin; font.family: Constants.fontFamily; font.pixelSize: 18; font.weight: Font.Bold; lineHeight: 0.88; color: root.safeAccent }
                                }
                                Rectangle { width: 2; height: 26; radius: 1; color: root.safeAccent; anchors.verticalCenter: parent.verticalCenter }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Rectangle { width: 26; height: 4; radius: 2; color: Theme.fg; opacity: 0.7 }
                                    Rectangle { width: 20; height: 3; radius: 1.5; color: Theme.fg; opacity: 0.4 }
                                }
                            }

                            Rectangle {
                                visible: modelData.value === "card"
                                anchors.centerIn: parent
                                width: 88
                                height: 44
                                radius: 8
                                color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.08)
                                border.width: 1
                                border.color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.16)

                                Column {
                                    anchors.centerIn: parent
                                    spacing: 2
                                    Row {
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 1
                                        Text { text: root.previewHour; font.family: Constants.fontFamily; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.fg }
                                        Text { text: ":"; font.family: Constants.fontFamily; font.pixelSize: 14; font.weight: Font.Bold; color: root.safeAccent }
                                        Text { text: root.previewMin; font.family: Constants.fontFamily; font.pixelSize: 15; font.weight: Font.Bold; color: Theme.fg }
                                    }
                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 42; height: 3; radius: 1.5; color: Theme.fg; opacity: 0.35 }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                ThemedText {
                                    text: modelData.title
                                    customSize: 11
                                    font.weight: Font.Bold
                                    color: selected ? root.safeAccent : Theme.fg
                                }
                                ThemedText {
                                    text: modelData.subtitle
                                    customSize: 9
                                    color: Theme.muted
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                visible: selected
                                width: 18
                                height: 18
                                radius: 9
                                color: Theme.accent
                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: "check"
                                    iconSize: 10
                                    flat: true
                                    iconColor: ColorUtils.isDark(Theme.accent) ? "#ffffff" : Theme.opaqueBg
                                }
                            }
                        }
                    }

                    HoverHandler { id: styleHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: SettingsService.desktopClockStyle = modelData.value }
                }
            }
        }

        SettingToggle {
            label: "Show Seconds"
            description: "Include ticking seconds on the desktop clock."
            checked: SettingsService.desktopClockShowSeconds
            onToggled: (checked) => {
                SettingsService.desktopClockShowSeconds = checked;
            }
        }

        SettingToggle {
            label: "Show Date"
            description: "Show day and date alongside the desktop clock."
            checked: SettingsService.desktopClockShowDate
            onToggled: (checked) => {
                SettingsService.desktopClockShowDate = checked;
            }
        }

        SettingToggle {
            label: "Show Weather"
            description: "Display cached local weather from Integrations & Apps under the clock."
            checked: SettingsService.desktopClockShowWeather
            onToggled: (checked) => {
                SettingsService.desktopClockShowWeather = checked;
            }
        }

        SettingSpinBox {
            label: "Clock Scale"
            description: "Scale factor for the desktop clock typography."
            from: 0.7
            to: 1.5
            stepSize: 0.05
            decimals: 2
            value: SettingsService.desktopClockScale
            defaultValue: 1.0
            suffix: "x"
            onMoved: (val) => {
                SettingsService.desktopClockScale = Math.round(val * 100) / 100;
            }
        }
    }

    AppGroup {
        title: "Desktop Calendar"
        icon: "calendar"

        SettingToggle {
            label: "Show Desktop Calendar"
            description: "Display an interactive monthly calendar card on your desktop."
            checked: SettingsService.desktopCalendarEnabled
            onToggled: (checked) => {
                SettingsService.desktopCalendarEnabled = checked;
            }
        }

        SettingToggle {
            label: "Start Week on Monday"
            description: "Order calendar columns starting Monday instead of Sunday."
            checked: SettingsService.desktopCalendarMondayFirst
            onToggled: (checked) => {
                SettingsService.desktopCalendarMondayFirst = checked;
            }
        }

        SettingToggle {
            label: "Show Day Reminders"
            description: "Allow clicking any date to view or save a quick reminder on that day."
            checked: SettingsService.desktopCalendarShowNotes
            onToggled: (checked) => {
                SettingsService.desktopCalendarShowNotes = checked;
            }
        }
    }

    AppGroup {
        title: "Sticky Notes"
        icon: "clipboard"

        SettingToggle {
            label: "Show Sticky Notes"
            description: "Display draggable, resizable note and checklist cards on your desktop."
            checked: SettingsService.desktopStickyNotesEnabled
            onToggled: (checked) => {
                SettingsService.desktopStickyNotesEnabled = checked;
            }
        }

        SettingRowTemplate {
            label: "Manage Sticky Notes"
            description: DesktopWidgetsService.noteCount + " of " + DesktopWidgetsService.maxStickyNotes + " active — create sticky notes or clean up blank ones."

            RowLayout {
                spacing: Constants.sizeXs

                ThemeButton {
                    text: "+ Add Sticky Note"
                    enabled: DesktopWidgetsService.noteCount < DesktopWidgetsService.maxStickyNotes
                    onClicked: {
                        SettingsService.desktopWidgetsEnabled = true;
                        SettingsService.desktopStickyNotesEnabled = true;
                        DesktopWidgetsService.addStickyNote();
                    }
                }

                ThemeButton {
                    text: "Clear Empty Notes"
                    onClicked: DesktopWidgetsService.clearEmptyNotes()
                }
            }
        }
    }

    AppGroup {
        title: "Desktop Audio Visualizer"
        icon: "music"

        SettingToggle {
            label: "Enable Desktop Visualizer"
            description: "Show the 60 FPS audio visualizer over the desktop wallpaper."
            checked: SettingsService.desktopCavaEnabled
            onToggled: (checked) => {
                SettingsService.desktopCavaEnabled = checked;
                SettingsService.saveSettings();
            }
        }

        SettingSegmented {
            label: "Visualizer Style"
            description: "Switch between Liquid Wave, Bars + Peak Caps, Symmetric Horizon, or Radial Halo."
            model: [
                { "text": "Wave", "value": "wave" },
                { "text": "Bars", "value": "bars" },
                { "text": "Mirror", "value": "mirror" },
                { "text": "Radial", "value": "radial" }
            ]
            currentValue: SettingsService.desktopCavaStyle
            onActivated: (val) => {
                SettingsService.desktopCavaStyle = val;
            }
        }

        SettingSegmented {
            label: "Color Mode"
            description: "Match your dynamic wallpaper colors or use a vibrant spectrum."
            model: [
                { "text": "Gradient", "value": "gradient" },
                { "text": "Accent", "value": "accent" },
                { "text": "Complement", "value": "complementary" },
                { "text": "Rainbow", "value": "rainbow" }
            ]
            currentValue: SettingsService.desktopCavaColorMode
            onActivated: (val) => {
                SettingsService.desktopCavaColorMode = val;
                SettingsService.saveSettings();
            }
        }

        SettingToggle {
            label: "Center-Out Bass Mirror"
            description: "Place bass frequencies in the center and spread higher frequencies symmetrically outward."
            checked: SettingsService.desktopCavaMirror
            onToggled: (checked) => {
                SettingsService.desktopCavaMirror = checked;
            }
        }

        SettingToggle {
            label: "Soft Glow"
            description: "Render a bass-reactive glow halo behind waves, bars, and rings."
            checked: SettingsService.desktopCavaGlow
            onToggled: (checked) => {
                SettingsService.desktopCavaGlow = checked;
            }
        }

        SettingToggle {
            label: "Falling Peak Caps"
            description: "Show slowly falling peak indicators above bars in Bars style."
            checked: SettingsService.desktopCavaPeakCaps
            onToggled: (checked) => {
                SettingsService.desktopCavaPeakCaps = checked;
            }
        }

        SettingToggle {
            label: "React to Any System Audio"
            description: "Animate for browser videos, games, or voice chat even when no MPRIS music player is active."
            checked: SettingsService.desktopCavaAnyAudio
            onToggled: (checked) => {
                SettingsService.desktopCavaAnyAudio = checked;
            }
        }

        SettingSpinBox {
            label: "Visualizer Height"
            description: "Height of the desktop visualizer area."
            from: 50
            to: 300
            stepSize: 10
            value: SettingsService.desktopCavaHeight
            defaultValue: 92
            suffix: " px"
            onMoved: (val) => {
                SettingsService.desktopCavaHeight = Math.round(val);
                SettingsService.saveSettings();
            }
        }

        SettingSpinBox {
            label: "Visualizer Width"
            description: "Maximum width of the waveform, centered on the desktop."
            from: 300
            to: 1800
            stepSize: 50
            value: SettingsService.desktopCavaWidth
            defaultValue: 720
            suffix: " px"
            onMoved: (val) => {
                SettingsService.desktopCavaWidth = Math.round(val);
                SettingsService.saveSettings();
            }
        }

        SettingSpinBox {
            label: "Sample / Bar Count"
            description: "Controls frequency detail across waves, bars, and rings."
            from: 12
            to: 72
            stepSize: 6
            value: SettingsService.desktopCavaBarCount
            defaultValue: 36
            onMoved: (val) => {
                SettingsService.desktopCavaBarCount = Math.round(val);
                SettingsService.saveSettings();
            }
        }

        SettingSpinBox {
            label: "Bar Spacing"
            description: "Space between bars in Bars and Mirror styles."
            from: 0
            to: 12
            stepSize: 1
            value: SettingsService.desktopCavaSpacing
            defaultValue: 4
            suffix: " px"
            onMoved: (val) => {
                SettingsService.desktopCavaSpacing = Math.round(val);
                SettingsService.saveSettings();
            }
        }

        SettingSpinBox {
            label: "Bottom Margin"
            description: "Distance from the bottom edge of the screen."
            from: 0
            to: 200
            stepSize: 4
            value: SettingsService.desktopCavaBottomMargin
            defaultValue: 16
            suffix: " px"
            onMoved: (val) => {
                SettingsService.desktopCavaBottomMargin = Math.round(val);
            }
        }

        SettingSpinBox {
            label: "Visualizer Opacity"
            description: "Overall opacity of the desktop audio visualizer."
            from: 0.2
            to: 1.0
            stepSize: 0.05
            decimals: 2
            value: SettingsService.desktopCavaOpacity
            defaultValue: 0.9
            onMoved: (val) => {
                SettingsService.desktopCavaOpacity = Math.round(val * 100) / 100;
            }
        }
    }
}
