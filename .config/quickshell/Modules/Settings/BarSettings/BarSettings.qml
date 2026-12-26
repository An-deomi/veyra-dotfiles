import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils
import qs.Modules.Settings.Components

AppContainer {
    id: barSettingsRoot

    pageTitle: "Shell"
    pageDescription: "Configure Veyra itself: panel style, widget layout, transparency and shell behavior."
    pageIcon: "pixel-bar"
    activeSubTab: "style"

    // Widgets a bar slot can host. Order must match the defaults below.
    readonly property var widgetChoices: ["none", "workspaces", "media", "clock", "tray", "control_center", "recording"]
    readonly property var widgetNames: ({
        "none": "None",
        "workspaces": "Workspaces",
        "media": "Media",
        "clock": "Clock",
        "tray": "System Tray",
        "control_center": "Control Center",
        "recording": "Recording Badge"
    })

    function widgetIndex(value) {
        let idx = widgetChoices.indexOf(value);
        return idx === -1 ? 0 : idx;
    }

    function widgetAt(index) {
        return widgetChoices[index] || "none";
    }

    stickyHeader: SettingsSubTabBar {
        currentTab: barSettingsRoot.activeSubTab
        tabs: [
            { id: "style", label: "Style & Layout", icon: "pixel-bar" },
            { id: "appearance", label: "Appearance & Surface", icon: "pixel-palette" },
            { id: "clock", label: "Clock & Tray", icon: "pixel-timer" }
        ]
        onTabSelected: (tabId) => {
            barSettingsRoot.activeSubTab = tabId;
            barSettingsRoot.resetScroll();
        }
    }

    // ── Sub-Tab 1: Style & Layout ───────────────────────────────────────────────
    SettingsBentoGrid {
        id: styleGrid

        subTabKey: "style"
        visible: barSettingsRoot.activeSubTab === "style"

        // Top summary KPI strip
        GridLayout {
            Layout.columnSpan: styleGrid.columns
            Layout.fillWidth: true
            columns: width >= 660 ? 3 : 1
            columnSpacing: Tokens.spaceMd
            rowSpacing: Tokens.spaceMd

            BentoStatTile {
                icon: "pixel-bar"
                label: "BAR MODE"
                value: SettingsService.barStyle === "convex" ? "Convex Bar" : "Dynamic Island"
                detail: "Active top panel"
                active: true
            }

            BentoStatTile {
                icon: "pixel-palette"
                label: "SURFACE OPACITY"
                value: Math.round(SettingsService.shellBackgroundOpacity * 100) + "%"
                detail: SettingsService.uiSoundsEnabled ? "UI sounds on" : "UI sounds off"
                clickable: true
                onClicked: {
                    barSettingsRoot.activeSubTab = "appearance";
                    barSettingsRoot.resetScroll();
                }
            }

            BentoStatTile {
                icon: "pixel-timer"
                label: "CLOCK & TRAY"
                value: (SettingsService.clock24h ? "24-hour" : "12-hour") + (SettingsService.clockShowDate ? " · Date" : "")
                detail: "Tray: " + SettingsService.trayIconSize
                clickable: true
                onClicked: {
                    barSettingsRoot.activeSubTab = "clock";
                    barSettingsRoot.resetScroll();
                }
            }
        }

        AppGroup {
            Layout.columnSpan: styleGrid.columns
            title: "Bar Style"
            icon: "pixel-bar"
            summary: SettingsService.barStyle === "convex" ? "Convex" : "Island"
            collapsible: false

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceMd

                Repeater {
                    model: [
                        { id: "island", name: "Dynamic Island", subtitle: "Floating top capsules with gradient borders" },
                        { id: "convex", name: "Convex Bar", subtitle: "Connected notched bar and screen bezel frame" }
                    ]

                    delegate: Item {
                        id: styleCard

                        required property var modelData
                        readonly property bool selected: SettingsService.barStyle === modelData.id

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        implicitHeight: 152 + Tokens.buttonShadowOffset

                        Rectangle {
                            z: 0
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusLg
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            z: 1
                            x: 0
                            y: styleMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusLg
                            color: styleCard.selected
                                ? Tokens.surfaceAccentWarm
                                : (styleMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2)
                            border.width: Tokens.outlineWidth
                            border.color: styleCard.selected
                                ? Tokens.outlineActive
                                : (styleMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: Constants.sizeSm
                                spacing: Constants.sizeXs

                                // Mini desktop silhouette preview
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: Tokens.radiusSm
                                    color: Tokens.surface0
                                    border.width: Tokens.outlineWidth
                                    border.color: styleCard.selected ? Tokens.outlineActive : Tokens.outlineSubtle
                                    clip: true

                                    // Island silhouette: 3 floating or attached top pills
                                    Row {
                                        visible: modelData.id === "island"
                                        anchors.top: parent.top
                                        anchors.topMargin: SettingsService.islandAttachment === "attached" ? 0 : 8
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 6

                                        Rectangle {
                                            width: 28; height: 10; radius: 5
                                            color: Tokens.surface2
                                            border.width: 1
                                            border.color: styleCard.selected ? Tokens.accent : Tokens.textMuted
                                        }
                                        Rectangle {
                                            width: 56; height: 10; radius: 5
                                            color: Tokens.surface2
                                            border.width: 1
                                            border.color: styleCard.selected ? Tokens.accentComplementary : Tokens.textMuted
                                        }
                                        Rectangle {
                                            width: 34; height: 10; radius: 5
                                            color: Tokens.surface2
                                            border.width: 1
                                            border.color: styleCard.selected ? Tokens.accent : Tokens.textMuted
                                        }
                                    }

                                    // Convex silhouette: full-width top bar + centered notch
                                    Item {
                                        visible: modelData.id === "convex"
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 16

                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            height: 10
                                            color: Tokens.surface2
                                        }
                                        Rectangle {
                                            anchors.top: parent.top
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: 64
                                            height: 15
                                            radius: 6
                                            color: Tokens.surface2
                                            border.width: 1
                                            border.color: styleCard.selected ? Tokens.accent : Tokens.textMuted
                                        }
                                    }

                                    // Subtle wallpaper window hint inside mini preview
                                    Row {
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: 8
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        spacing: 6
                                        opacity: 0.55

                                        Rectangle {
                                            width: 54; height: 28; radius: 4
                                            color: Tokens.surface2
                                            border.width: 1
                                            border.color: styleCard.selected ? Tokens.outlineActive : Tokens.outlineSubtle
                                        }
                                        Rectangle {
                                            width: 38; height: 28; radius: 4
                                            color: Tokens.surface2
                                            border.width: 1
                                            border.color: Tokens.outlineSubtle
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Constants.sizeXs

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        ThemedText {
                                            text: modelData.name
                                            customSize: Constants.sizeSm
                                            font.weight: Font.Bold
                                            color: styleCard.selected ? Tokens.accent : Tokens.textPrimary
                                        }

                                        ThemedText {
                                            text: modelData.subtitle
                                            customSize: 10
                                            color: Tokens.textMuted
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    Rectangle {
                                        visible: styleCard.selected
                                        width: 22
                                        height: 22
                                        radius: Tokens.radiusSm
                                        color: Tokens.accent
                                        border.width: 2
                                        border.color: Tokens.outlineContrast

                                        SvgIcon {
                                            anchors.centerIn: parent
                                            icon: "pixel-check"
                                            crisp: true
                                            iconSize: 12
                                            iconColor: Tokens.surface0
                                            flat: true
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: styleMouse

                            z: 2
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: SettingsService.barStyle = styleCard.modelData.id
                        }
                    }
                }
            }
        }

        AppGroup {
            Layout.columnSpan: styleGrid.columns
            title: "Companion Pill & Floating Overlay"
            icon: "pixel-sparkles"
            summary: (SettingsService.companionType === "off"
                ? "Off"
                : (SettingsService.companionType === "shiero" ? "Shiero" : "Ren")
                  + " · " + (SettingsService.companionMode === "floating" ? "Floating" : "Island")
                  + " · " + SettingsService.companionScale + "x")
            collapsible: false

            SettingSegmented {
                label: "Companion"
                description: "Choose Pixel Ren (Antigravity companion), Pixel Shiero (tabby cat), or turn off."
                model: [
                    { "text": "Ren", "value": "ren" },
                    { "text": "Shiero", "value": "shiero" },
                    { "text": "Off", "value": "off" }
                ]
                currentValue: SettingsService.companionType
                defaultValue: "ren"
                onActivated: (value) => SettingsService.companionType = value
            }

            SettingSegmented {
                label: "Placement Mode"
                description: "Dock inside the top bar or float always-on-top over apps with click-through masking."
                enabled: SettingsService.companionType !== "off"
                model: [
                    { "text": "Island", "value": "island" },
                    { "text": "Floating Overlay", "value": "floating" }
                ]
                currentValue: SettingsService.companionMode
                defaultValue: "island"
                onActivated: (value) => SettingsService.companionMode = value
            }

            SettingSegmented {
                label: "Overlay Size"
                description: "Integer pixel scale for the Floating Overlay sprite."
                enabled: SettingsService.companionType !== "off"
                model: [
                    { "text": "Small · 1x", "value": 1 },
                    { "text": "Medium · 2x", "value": 2 },
                    { "text": "Large · 3x", "value": 3 }
                ]
                currentValue: SettingsService.companionScale
                defaultValue: 2
                onActivated: (value) => SettingsService.companionScale = Number(value)
            }

            SettingToggle {
                label: "Pill Backdrop"
                description: "Wrap the floating companion in a compact Veyra pill frame instead of a transparent sprite."
                enabled: SettingsService.companionType !== "off"
                checked: SettingsService.companionPillBackdrop
                defaultValue: true
                onToggled: (checked) => SettingsService.companionPillBackdrop = checked
            }

            SettingToggle {
                label: "Lock Position"
                description: "Prevent accidental clicks from dragging the Floating Overlay."
                enabled: SettingsService.companionType !== "off" && SettingsService.companionMode === "floating"
                checked: SettingsService.companionLocked
                defaultValue: false
                onToggled: (checked) => SettingsService.companionLocked = checked
            }

            RowLayout {
                Layout.fillWidth: true
                visible: SettingsService.companionType !== "off" && SettingsService.companionMode === "floating"

                ThemedText {
                    Layout.fillWidth: true
                    text: "Position: (" + SettingsService.companionX + ", " + SettingsService.companionY + ")"
                    customSize: Constants.sizeXs + 1
                    color: Tokens.textMuted
                }

                VeyraButton {
                    text: "Reset Position"
                    implicitHeight: 30
                    onClicked: {
                        SettingsService.companionX = 24;
                        SettingsService.companionY = 72;
                    }
                }
            }
        }

        // Island mode left column
        ColumnLayout {
            visible: SettingsService.barIslandMode
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spaceMd

            // These controls map directly to the three visible idle capsules.
            AppGroup {
                title: "Island Layout"
                showReset: true
                icon: "pixel-bar"
                badge: "LIVE"
                summary: (SettingsService.islandLeftWidget === "workspaces" ? "Workspaces" : "Sysmon") + " · " + SettingsService.islandCenterWidget
                collapsible: false

                SettingSegmented {
                    label: "Left Capsule"
                    description: "Choose the compact widget shown on the left side of the Island."
                    model: [{
                        "text": "System Monitor",
                        "value": "sysmon"
                    }, {
                        "text": "Workspaces",
                        "value": "workspaces"
                    }]
                    currentValue: SettingsService.islandLeftWidget
                    defaultValue: "sysmon"
                    onActivated: (value) => SettingsService.islandLeftWidget = value
                }

                SettingSegmented {
                    label: "Center Capsule"
                    description: "Choose what stays visible in the center capsule."
                    model: [{
                        "text": "Clock",
                        "value": "clock"
                    }, {
                        "text": "Workspaces",
                        "value": "workspaces"
                    }, {
                        "text": "Clock + Preview",
                        "value": "clock_workspaces"
                    }]
                    currentValue: SettingsService.islandCenterWidget
                    defaultValue: "clock_workspaces"
                    onActivated: (value) => SettingsService.islandCenterWidget = value
                }
            }
        }

        // Island mode right column
        ColumnLayout {
            visible: SettingsService.barIslandMode
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spaceMd

            AppGroup {
                title: "Island Spacing & Shape"
                showReset: true
                icon: "pixel-sliders"
                summary: (SettingsService.islandAttachment === "attached" ? "Attached · " : "Floating · ") + SettingsService.islandGap + "px · r" + SettingsService.islandCornerRadius
                collapsible: false

                SettingSegmented {
                    label: "Island Attachment"
                    description: "Float pills below the top edge or attach them flush with flat top corners."
                    model: [{
                        "text": "Floating",
                        "value": "floating"
                    }, {
                        "text": "Attached",
                        "value": "attached"
                    }]
                    currentValue: SettingsService.islandAttachment
                    defaultValue: "floating"
                    onActivated: (value) => SettingsService.islandAttachment = value
                }

                SettingSpinBox {
                    label: "Capsule Spacing"
                    description: "Horizontal gap between the left, center and right capsules."
                    from: 4
                    to: 24
                    stepSize: 2
                    value: SettingsService.islandGap
                    defaultValue: 10
                    suffix: "px"
                    onMoved: (value) => SettingsService.islandGap = Math.max(4, Math.min(24, Math.round(value)))
                }

                SettingSpinBox {
                    label: "Corner Radius"
                    description: "Round the idle capsules. The radius is capped to half of each capsule's height."
                    from: 8
                    to: 24
                    stepSize: 2
                    value: SettingsService.islandCornerRadius
                    defaultValue: 16
                    suffix: "px"
                    onMoved: (value) => SettingsService.islandCornerRadius = Math.max(8, Math.min(24, Math.round(value)))
                }
            }

            AppGroup {
                title: "Left Capsule Size"
                showReset: true
                icon: "pixel-monitor"
                badge: "INDEPENDENT"
                summary: SettingsService.islandLeftWidthScale + "% · " + SettingsService.islandLeftHeight + "px"
                expanded: false

                SettingSpinBox {
                    label: "Width"
                    description: "Scale the left capsule's natural content width."
                    from: 70
                    to: 160
                    stepSize: 5
                    value: SettingsService.islandLeftWidthScale
                    defaultValue: 100
                    suffix: "%"
                    onMoved: (value) => SettingsService.islandLeftWidthScale = Math.max(70, Math.min(160, Math.round(value)))
                }

                SettingSpinBox {
                    label: "Height"
                    description: "Set the left capsule's height independently."
                    from: 24
                    to: 56
                    stepSize: 2
                    value: SettingsService.islandLeftHeight
                    defaultValue: 32
                    suffix: "px"
                    onMoved: (value) => SettingsService.islandLeftHeight = Math.max(24, Math.min(56, Math.round(value)))
                }
            }

            AppGroup {
                title: "Center Capsule Size"
                showReset: true
                icon: "pixel-timer"
                badge: "INDEPENDENT"
                summary: SettingsService.islandCenterWidthScale + "% · " + SettingsService.islandCenterHeight + "px"
                expanded: false

                SettingSpinBox {
                    label: "Width"
                    description: "Scale the center capsule around its current clock or workspace content."
                    from: 70
                    to: 160
                    stepSize: 5
                    value: SettingsService.islandCenterWidthScale
                    defaultValue: 100
                    suffix: "%"
                    onMoved: (value) => SettingsService.islandCenterWidthScale = Math.max(70, Math.min(160, Math.round(value)))
                }

                SettingSpinBox {
                    label: "Height"
                    description: "Set the center capsule's height independently."
                    from: 24
                    to: 56
                    stepSize: 2
                    value: SettingsService.islandCenterHeight
                    defaultValue: 32
                    suffix: "px"
                    onMoved: (value) => SettingsService.islandCenterHeight = Math.max(24, Math.min(56, Math.round(value)))
                }
            }

            AppGroup {
                title: "Right Capsule Size"
                showReset: true
                icon: "pixel-music"
                badge: "INDEPENDENT"
                summary: SettingsService.islandRightWidthScale + "% · " + SettingsService.islandRightHeight + "px"
                expanded: false

                SettingSpinBox {
                    label: "Width"
                    description: "Scale the right capsule for the music or Control Center indicator."
                    from: 70
                    to: 160
                    stepSize: 5
                    value: SettingsService.islandRightWidthScale
                    defaultValue: 100
                    suffix: "%"
                    onMoved: (value) => SettingsService.islandRightWidthScale = Math.max(70, Math.min(160, Math.round(value)))
                }

                SettingSpinBox {
                    label: "Height"
                    description: "Set the right capsule's height independently."
                    from: 24
                    to: 56
                    stepSize: 2
                    value: SettingsService.islandRightHeight
                    defaultValue: 32
                    suffix: "px"
                    onMoved: (value) => SettingsService.islandRightHeight = Math.max(24, Math.min(56, Math.round(value)))
                }
            }
        }

        AppGroup {
            visible: SettingsService.barIslandMode
            Layout.columnSpan: styleGrid.columns
            title: "Right Capsule"
            showReset: true
            icon: "pixel-music"
            summary: SettingsService.islandRightMode === "auto"
                ? "Smart"
                : (SettingsService.islandRightMode === "music" ? "Music" : "Control Center")
            collapsible: false

            SettingSegmented {
                label: "Right Circular Island"
                description: "Smart shows album art when media is active and your active workspace (opening Overview) when idle."
                model: [{
                    "text": "Smart (Media / Workspace)",
                    "value": "auto"
                }, {
                    "text": "Music",
                    "value": "music"
                }, {
                    "text": "Control Center",
                    "value": "control_center"
                }]
                currentValue: SettingsService.islandRightMode
                defaultValue: "auto"
                onActivated: (value) => SettingsService.islandRightMode = value
            }
        }

        // Convex mode left & right columns
        AppGroup {
            visible: SettingsService.barConvexMode
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Convex Bar Shape"
            icon: "pixel-sliders"
            badge: "LIVE"
            summary: SettingsService.convexBarHeight + "px · r" + SettingsService.convexCornerRadius
            showReset: true
            collapsible: false

            SettingSpinBox {
                label: "Bar Height"
                description: "Height of the bar band. The center notch grows past it when opened."
                from: 28
                to: 56
                stepSize: 2
                value: SettingsService.convexBarHeight
                defaultValue: 40
                suffix: "px"
                onMoved: (value) => SettingsService.convexBarHeight = Math.max(28, Math.min(56, Math.round(value)))
            }

            SettingSpinBox {
                label: "Top Inset"
                description: "Gap between the screen's top edge and the bar. Keep at 0 for a bar that touches the edge; anything higher floats it and exposes the wallpaper above."
                from: 0
                to: 12
                stepSize: 1
                value: SettingsService.convexTopInset
                defaultValue: 0
                suffix: "px"
                onMoved: (value) => SettingsService.convexTopInset = Math.max(0, Math.min(12, Math.round(value)))
            }

            SettingSpinBox {
                label: "Notch Corner Radius"
                description: "Round the bottom corners of the left, center and right notches."
                from: 0
                to: 24
                stepSize: 2
                value: SettingsService.convexCornerRadius
                defaultValue: 16
                suffix: "px"
                onMoved: (value) => SettingsService.convexCornerRadius = Math.max(0, Math.min(24, Math.round(value)))
            }

            SettingSpinBox {
                label: "Notch Flare"
                description: "Width of the curved shoulders that blend each notch into the bar. 0 gives hard vertical edges."
                from: 0
                to: 32
                stepSize: 2
                value: SettingsService.convexNotchFlare
                defaultValue: 18
                suffix: "px"
                onMoved: (value) => SettingsService.convexNotchFlare = Math.max(0, Math.min(32, Math.round(value)))
            }
        }

        AppGroup {
            visible: SettingsService.barConvexMode
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Convex Screen Frame"
            icon: "pixel-monitor"
            summary: SettingsService.convexFrameEnabled ? SettingsService.convexFrameSize + "px bezel" : "Off"
            showReset: true
            collapsible: false

            SettingToggle {
                label: "Frame Bezel"
                description: "Draw the thin frame around the edge of the screen that the bar sits on."
                checked: SettingsService.convexFrameEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.convexFrameEnabled = checked
            }

            SettingSpinBox {
                label: "Frame Thickness"
                description: "How thick the frame is along the left, right and bottom edges."
                enabled: SettingsService.convexFrameEnabled
                from: 0
                to: 16
                stepSize: 1
                value: SettingsService.convexFrameSize
                defaultValue: 8
                suffix: "px"
                onMoved: (value) => SettingsService.convexFrameSize = Math.max(0, Math.min(16, Math.round(value)))
            }
        }

        AppGroup {
            Layout.columnSpan: styleGrid.columns
            title: "Bar Widgets"
            icon: "pixel-apps"
            summary: "Center: " + (barSettingsRoot.widgetNames[SettingsService.barSlotC1] || "Clock")
            showReset: true
            expanded: false
            columns: styleGrid.columns
            showDividers: false

            ThemedSelect {
                label: "Left Slot 1"
                description: "First widget in the left group. In Island mode the left slots only appear while the bar is expanded."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotL1)
                defaultIndex: 1
                onActivated: (index) => SettingsService.barSlotL1 = barSettingsRoot.widgetAt(index)
            }

            ThemedSelect {
                label: "Left Slot 2"
                description: "Second widget in the left group."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotL2)
                defaultIndex: 0
                onActivated: (index) => SettingsService.barSlotL2 = barSettingsRoot.widgetAt(index)
            }

            ThemedSelect {
                label: "Left Slot 3"
                description: "Third widget in the left group."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotL3)
                defaultIndex: 0
                onActivated: (index) => SettingsService.barSlotL3 = barSettingsRoot.widgetAt(index)
            }

            ThemedSelect {
                label: "Center Slot 1"
                description: "Primary center widget. In Convex mode this sits inside the notch."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotC1)
                defaultIndex: 3
                onActivated: (index) => SettingsService.barSlotC1 = barSettingsRoot.widgetAt(index)
            }

            ThemedSelect {
                label: "Center Slot 2"
                description: "Secondary center widget, separated by a divider when both are visible."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotC2)
                defaultIndex: 2
                onActivated: (index) => SettingsService.barSlotC2 = barSettingsRoot.widgetAt(index)
            }

            ThemedSelect {
                label: "Right Slot 1"
                description: "Widget shown before the right status capsule."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotR1)
                defaultIndex: 6
                onActivated: (index) => SettingsService.barSlotR1 = barSettingsRoot.widgetAt(index)
            }

            ThemedSelect {
                label: "Right Slot 2"
                description: "First widget inside the right status capsule. The notification bell always follows it."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotR2)
                defaultIndex: 5
                onActivated: (index) => SettingsService.barSlotR2 = barSettingsRoot.widgetAt(index)
            }

            ThemedSelect {
                label: "Right Slot 3"
                description: "Last widget inside the right status capsule."
                model: barSettingsRoot.widgetChoices
                textMap: barSettingsRoot.widgetNames
                currentIndex: barSettingsRoot.widgetIndex(SettingsService.barSlotR3)
                defaultIndex: 4
                onActivated: (index) => SettingsService.barSlotR3 = barSettingsRoot.widgetAt(index)
            }
        }
    }

    // ── Sub-Tab 2: Appearance & Surface ─────────────────────────────────────────
    SettingsBentoGrid {
        id: appearanceGrid

        subTabKey: "appearance"
        visible: barSettingsRoot.activeSubTab === "appearance"

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spaceMd

            AppGroup {
                title: "Shell Appearance"
                icon: "pixel-palette"
                badge: "VEYRA"
                summary: Math.round(SettingsService.shellBackgroundOpacity * 100) + "% opacity"
                collapsible: false

                SettingSpinBox {
                    label: "Shell Background Opacity"
                    description: "Adjust the transparency of Veyra panels, popups and shell surfaces. Lower values reveal more of your wallpaper."
                    from: 30
                    to: 100
                    stepSize: 5
                    value: Math.round(SettingsService.shellBackgroundOpacity * 100)
                    defaultValue: 85
                    suffix: "%"
                    onMoved: (value) => SettingsService.shellBackgroundOpacity = Math.max(0.3, Math.min(1, Math.round(value) / 100))
                }

                SettingToggle {
                    label: "UI Sound Effects"
                    description: "Play subtle audio cues on screenshot, recording, charger plug/unplug, lock/unlock, and focus timer completion."
                    onToggled: (value) => SettingsService.uiSoundsEnabled = value
                    Binding on checked { value: SettingsService.uiSoundsEnabled }
                }
            }

            AppGroup {
                title: "Bar Media Visualizer"
                icon: "pixel-music"
                summary: SettingsService.barMediaVisualizerEnabled ? "On" : "Off"
                collapsible: false
                advancedOnly: true

                SettingToggle {
                    label: "Enable Capsule Visualizer"
                    description: "Show compact audio bars inside the Island media capsule and Convex media button. Independent of the desktop visualizer overlay."
                    checked: SettingsService.barMediaVisualizerEnabled
                    onToggled: (checked) => {
                        SettingsService.barMediaVisualizerEnabled = checked;
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: Tokens.spaceMd

            AppGroup {
                visible: SettingsService.barIslandMode && SettingsService.settingsAdvancedMode
                title: "Island Appearance"
                showReset: true
                icon: "pixel-sparkles"
                badge: "LIVE"
                summary: SettingsService.islandBackdropBlur ? Math.round(SettingsService.islandBackgroundOpacity * 100) + "% blur" : "Opaque"
                collapsible: false

                SettingToggle {
                    label: "Backdrop Blur"
                    description: "Let Hyprland blur show through the Island's translucent surface. Turn off to use an opaque background."
                    checked: SettingsService.islandBackdropBlur
                    defaultValue: true
                    onToggled: (checked) => SettingsService.islandBackdropBlur = checked
                }

                SettingSpinBox {
                    label: "Background Opacity"
                    description: "Control how much of the wallpaper shows through the Island."
                    enabled: SettingsService.islandBackdropBlur
                    from: 30
                    to: 100
                    stepSize: 5
                    value: Math.round(SettingsService.islandBackgroundOpacity * 100)
                    defaultValue: 85
                    suffix: "%"
                    onMoved: (value) => SettingsService.islandBackgroundOpacity = Math.max(0.3, Math.min(1, Math.round(value) / 100))
                }

                SettingToggle {
                    label: "Accent Border"
                    description: "Draw a fine outline around the Island using your dynamic wallpaper accent."
                    checked: SettingsService.islandBorderEnabled
                    defaultValue: false
                    onToggled: (checked) => SettingsService.islandBorderEnabled = checked
                }

                SettingSpinBox {
                    label: "Border Width"
                    description: "Set the outline thickness."
                    enabled: SettingsService.islandBorderEnabled
                    from: 0.5
                    to: 3
                    stepSize: 0.5
                    decimals: 1
                    value: SettingsService.islandBorderWidth
                    defaultValue: 1
                    suffix: "px"
                    onMoved: (value) => SettingsService.islandBorderWidth = Math.max(0.5, Math.min(3, value))
                }

                SettingSegmented {
                    label: "Border Color"
                    description: "Use a rotating two-color accent gradient, a single accent, or a quieter theme border."
                    model: [{ "text": "Gradient", "value": "gradient" }, { "text": "Accent", "value": "accent" }, { "text": "Subtle", "value": "subtle" }]
                    currentValue: SettingsService.islandBorderColorMode
                    defaultValue: "gradient"
                    onActivated: (value) => SettingsService.islandBorderColorMode = value
                    enabled: SettingsService.islandBorderEnabled
                }

                SettingToggle {
                    label: "Island Shadow"
                    description: "Show a soft shadow below the capsules and expanded Island panel."
                    checked: SettingsService.islandShadowEnabled
                    defaultValue: true
                    onToggled: (checked) => SettingsService.islandShadowEnabled = checked
                }

                SettingSpinBox {
                    label: "Shadow Strength"
                    description: "Adjust the shadow opacity."
                    enabled: SettingsService.islandShadowEnabled
                    from: 0
                    to: 100
                    stepSize: 5
                    value: SettingsService.islandShadowStrength
                    defaultValue: 65
                    suffix: "%"
                    onMoved: (value) => SettingsService.islandShadowStrength = Math.max(0, Math.min(100, Math.round(value)))
                }
            }

            AppGroup {
                visible: SettingsService.barConvexMode && SettingsService.settingsAdvancedMode
                title: "Convex Bar Surface"
                icon: "pixel-sparkles"
                summary: SettingsService.convexBackdropBlur ? Math.round(SettingsService.convexBackgroundOpacity * 100) + "% blur" : "Opaque"
                showReset: true
                collapsible: false

                SettingToggle {
                    label: "Backdrop Blur"
                    description: "Let Hyprland blur show through the bar. Turn off to use a fully opaque surface."
                    checked: SettingsService.convexBackdropBlur
                    defaultValue: true
                    onToggled: (checked) => SettingsService.convexBackdropBlur = checked
                }

                SettingSpinBox {
                    label: "Background Opacity"
                    description: "How much of the wallpaper shows through the bar and its notches."
                    enabled: SettingsService.convexBackdropBlur
                    from: 30
                    to: 100
                    stepSize: 5
                    value: Math.round(SettingsService.convexBackgroundOpacity * 100)
                    defaultValue: 85
                    suffix: "%"
                    onMoved: (value) => SettingsService.convexBackgroundOpacity = Math.max(0.3, Math.min(1, Math.round(value) / 100))
                }

                SettingToggle {
                    label: "Accent Border"
                    description: "Outline the whole bar silhouette, including the notch shoulders."
                    checked: SettingsService.convexBorderEnabled
                    defaultValue: false
                    onToggled: (checked) => SettingsService.convexBorderEnabled = checked
                }

                SettingSpinBox {
                    label: "Border Width"
                    description: "Outline thickness."
                    enabled: SettingsService.convexBorderEnabled
                    from: 0.5
                    to: 3
                    stepSize: 0.5
                    decimals: 1
                    value: SettingsService.convexBorderWidth
                    defaultValue: 1
                    suffix: "px"
                    onMoved: (value) => SettingsService.convexBorderWidth = Math.max(0.5, Math.min(3, value))
                }

                SettingSegmented {
                    label: "Border Color"
                    description: "Use a rotating two-color accent gradient, a single accent, or a quieter border tone."
                    model: [{ "text": "Gradient", "value": "gradient" }, { "text": "Accent", "value": "accent" }, { "text": "Subtle", "value": "subtle" }]
                    currentValue: SettingsService.convexBorderColorMode
                    defaultValue: "gradient"
                    onActivated: (value) => SettingsService.convexBorderColorMode = value
                    enabled: SettingsService.convexBorderEnabled
                }

                SettingToggle {
                    label: "Bar Shadow"
                    description: "Draw the bar's drop shadow over the wallpaper."
                    checked: SettingsService.convexShadowEnabled
                    defaultValue: true
                    onToggled: (checked) => SettingsService.convexShadowEnabled = checked
                }
            }
        }
    }

    // ── Sub-Tab 3: Clock & Tray ─────────────────────────────────────────────────
    SettingsBentoGrid {
        id: clockGrid

        subTabKey: "clock"
        visible: barSettingsRoot.activeSubTab === "clock"

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Clock Format"
            showReset: true
            icon: "pixel-timer"
            summary: (SettingsService.clock24h ? "24h" : "12h") + (SettingsService.clockSeconds ? " · sec" : "") + (SettingsService.clockWeatherEnabled ? " · weather" : "")
            collapsible: false

            SettingToggle {
                label: "24-Hour Time"
                description: "Use 24-hour time format instead of 12-hour AM/PM"
                checked: SettingsService.clock24h
                defaultValue: true
                onToggled: (checked) => SettingsService.clock24h = checked
            }

            SettingToggle {
                label: "Show Seconds"
                description: "Display seconds on the main clock"
                checked: SettingsService.clockSeconds
                defaultValue: false
                onToggled: (checked) => SettingsService.clockSeconds = checked
            }

            SettingToggle {
                label: "Show Date"
                description: "Display the current date next to the clock"
                checked: SettingsService.clockShowDate
                defaultValue: true
                onToggled: (checked) => SettingsService.clockShowDate = checked
            }

            SettingToggle {
                label: "Show Weather in Calendar"
                description: "Display current weather and today's high and low"
                checked: SettingsService.clockWeatherEnabled
                defaultValue: false
                onToggled: (checked) => SettingsService.clockWeatherEnabled = checked
            }

            VeyraTextField {
                id: weatherLocationField

                visible: SettingsService.clockWeatherEnabled
                Layout.fillWidth: true
                label: "Weather location"
                placeholderText: "City, country"
                showSubmitHint: true

                function commitLocation() {
                    const value = text.trim();
                    if (value.length > 0)
                        SettingsService.clockWeatherLocation = value;
                    text = SettingsService.clockWeatherLocation;
                }

                Component.onCompleted: text = SettingsService.clockWeatherLocation
                onEditingFinished: commitLocation()

                Connections {
                    target: SettingsService
                    function onClockWeatherLocationChanged() {
                        if (weatherLocationField.text !== SettingsService.clockWeatherLocation)
                            weatherLocationField.text = SettingsService.clockWeatherLocation;
                    }
                }
            }

            ThemedText {
                visible: SettingsService.clockWeatherEnabled
                text: "Example: City, Country"
                customSize: Constants.sizeXs
                color: Tokens.textMuted
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "System Tray"
            icon: "pixel-apps"
            summary: SettingsService.trayIconSize
            collapsible: false
            advancedOnly: true

            SettingSegmented {
                label: "Icon Size"
                description: "Make the system tray icons smaller or larger"
                model: [{
                    "text": "Small",
                    "value": "small"
                }, {
                    "text": "Medium",
                    "value": "medium"
                }, {
                    "text": "Large",
                    "value": "large"
                }, {
                    "text": "Extra Large",
                    "value": "xlarge"
                }]
                currentValue: SettingsService.trayIconSize
                onActivated: (value) => {
                    SettingsService.trayIconSize = value;
                }
            }
        }
    }
}
