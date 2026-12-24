import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Desktop Widgets"
    pageDescription: "Place, scale, and manage drop-in desktop canvas widgets under ~/.local/share/veyra/plugins/desktop/."
    pageIcon: "pixel-layers"

    property string selectedScreen: DesktopWidgetRegistry.defaultScreenName()

    readonly property var screenNames: {
        const screens = Quickshell.screens || [];
        const names = [];
        for (let i = 0; i < screens.length; i++) {
            const name = screens[i] && screens[i].name ? String(screens[i].name) : "";
            if (name !== "")
                names.push(name);
        }
        return names.length > 0 ? names : ["default"];
    }

    readonly property var activeInstances: {
        const _rev = DesktopWidgetRegistry.revision;
        return DesktopWidgetRegistry.widgetsForScreen(root.selectedScreen).slice();
    }

    readonly property int totalInstances: {
        const _rev = DesktopWidgetRegistry.revision;
        return DesktopWidgetRegistry.totalWidgetCount + (_rev * 0);
    }

    function pluginLabel(pluginId) {
        const meta = PluginService.findDesktopWidget(pluginId);
        return (meta && meta.name) ? String(meta.name) : String(pluginId || "Unknown");
    }

    function openPluginsFolder() {
        openFolderProc.running = false;
        openFolderProc.running = true;
    }

    Component.onCompleted: {
        if (root.screenNames.indexOf(root.selectedScreen) === -1 && root.screenNames.length > 0)
            root.selectedScreen = root.screenNames[0];
    }

    Process {
        id: openFolderProc

        command: [
            "bash",
            "-c",
            "mkdir -p \"$1\" && xdg-open \"$1\" >/dev/null 2>&1 &",
            "veyra-open-desktop-plugins",
            XdgPaths.dataDir + "/plugins/desktop"
        ]
    }

    SettingsBentoGrid {
        id: grid

        // Top KPI Bento Strip
        GridLayout {
            Layout.columnSpan: grid.columns
            Layout.fillWidth: true
            columns: width >= 660 ? 3 : 1
            columnSpacing: Tokens.spaceMd
            rowSpacing: Tokens.spaceMd

            BentoStatTile {
                icon: "pixel-cursor"
                label: "EDIT MODE"
                value: DesktopWidgetRegistry.editMode ? "Active" : "Locked"
                detail: DesktopWidgetRegistry.editMode
                    ? "Drag & scale on wallpaper"
                    : "Click-through desktop canvas"
                active: DesktopWidgetRegistry.editMode
                clickable: true
                onClicked: DesktopWidgetRegistry.editMode = !DesktopWidgetRegistry.editMode
            }

            BentoStatTile {
                icon: "pixel-layers"
                label: "ACTIVE INSTANCES"
                value: String(root.totalInstances)
                detail: root.totalInstances === 0
                    ? "Zero idle RAM / GPU cost"
                    : (root.activeInstances.length + " on " + root.selectedScreen)
                active: root.totalInstances > 0
            }

            BentoStatTile {
                icon: "pixel-apps"
                label: "DISCOVERED PLUGINS"
                value: String(PluginService.desktopWidgets.length)
                detail: PluginService.scanning ? "Scanning plugins…" : "Click to rescan folder"
                clickable: true
                onClicked: PluginService.refresh()
            }
        }

        // Canvas & Edit Mode Card
        AppGroup {
            Layout.columnSpan: grid.columns
            title: "Canvas & Edit Mode"
            icon: "pixel-layers"
            summary: DesktopWidgetRegistry.editMode ? "Editing" : "Locked"
            collapsible: false

            SettingToggle {
                label: "Desktop Edit Mode"
                description: "Reveal dashed outlines, drag handles, corner scaling, and right-click menus on the desktop layer."
                checked: DesktopWidgetRegistry.editMode
                defaultValue: false
                onToggled: (checked) => {
                    DesktopWidgetRegistry.editMode = checked;
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                ThemedText {
                    text: "Target Monitor"
                    customSize: Tokens.fontCaption
                    font.weight: Font.Bold
                    color: Tokens.textMuted
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: root.screenNames

                        delegate: VeyraButton {
                            required property string modelData

                            implicitHeight: 30
                            variant: root.selectedScreen === modelData ? "primary" : "secondary"
                            text: modelData
                            onClicked: root.selectedScreen = modelData
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                ThemedText {
                    Layout.fillWidth: true
                    text: "~/.local/share/veyra/plugins/desktop/"
                    customSize: Tokens.fontCaption
                    font.family: Tokens.displayFontFamily
                    color: Tokens.textMuted
                    elide: Text.ElideMiddle
                }

                VeyraButton {
                    implicitHeight: 34
                    text: "Open Plugins Folder"
                    onClicked: root.openPluginsFolder()
                }

                VeyraButton {
                    variant: "ghost"
                    implicitHeight: 34
                    text: "Rescan"
                    enabled: !PluginService.scanning
                    onClicked: PluginService.refresh()
                }
            }
        }

        // Scan error banner (if any manifest failed validation)
        BentoCard {
            Layout.columnSpan: grid.columns
            visible: PluginService.scanErrors.length > 0
            attention: true
            eyebrow: "PLUGIN SCAN"
            title: "Some plugin manifests could not be loaded"
            icon: "pixel-warning"

            Repeater {
                model: PluginService.scanErrors

                delegate: ThemedText {
                    required property string modelData

                    Layout.fillWidth: true
                    text: "• " + modelData
                    customSize: Tokens.fontCaption
                    color: Tokens.danger
                    wrapMode: Text.WordWrap
                }
            }
        }

        // Discovered Desktop Widgets Card
        AppGroup {
            Layout.columnSpan: grid.columns
            title: "Discovered Desktop Widgets"
            icon: "pixel-apps"
            summary: PluginService.desktopWidgets.length + " available"
            collapsible: false
            showDividers: false

            Card {
                Layout.fillWidth: true
                visible: PluginService.desktopWidgets.length === 0
                backgroundColor: Tokens.surface2
                cardRadius: Tokens.radiusMd
                shadowOffset: Tokens.buttonShadowOffset
                contentPadding: Tokens.spaceMd

                ColumnLayout {
                    anchors.fill: parent
                    spacing: Tokens.spaceXs

                    ThemedText {
                        text: "No desktop widget plugins found"
                        customSize: Tokens.fontBody
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: "Drop a plugin folder containing manifest.json and DesktopWidget.qml into ~/.local/share/veyra/plugins/desktop/<id>/, then click Rescan."
                        customSize: Tokens.fontCaption
                        color: Tokens.textMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: PluginService.desktopWidgets.length > 0
                spacing: Tokens.spaceSm

                Repeater {
                    model: PluginService.desktopWidgets

                    delegate: Card {
                        id: pluginCard

                        required property var modelData
                        readonly property string pluginId: String(modelData.id || "")
                        readonly property int screenCount: {
                            const _rev = DesktopWidgetRegistry.revision;
                            return DesktopWidgetRegistry.countForPlugin(pluginCard.pluginId, root.selectedScreen) + (_rev * 0);
                        }
                        readonly property bool isActiveOnScreen: screenCount > 0

                        Layout.fillWidth: true
                        implicitHeight: pluginCol.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                        contentPadding: Tokens.spaceMd
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: pluginCard.isActiveOnScreen ? Tokens.outlineActive : Tokens.outlineSubtle

                        RowLayout {
                            id: pluginCol

                            anchors.fill: parent
                            spacing: Tokens.spaceMd

                            Rectangle {
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 40
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: pluginCard.isActiveOnScreen ? Tokens.surfaceAccentWarm : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: pluginCard.isActiveOnScreen ? Tokens.outlineActive : Tokens.outlineSubtle

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: pluginCard.modelData.icon || "pixel-layers"
                                    crisp: String(icon).startsWith("pixel-")
                                    iconSize: 18
                                    flat: true
                                    iconColor: pluginCard.isActiveOnScreen ? Tokens.accent : Tokens.textMuted
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        text: pluginCard.modelData.name || pluginCard.pluginId
                                        customSize: Tokens.fontBody
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: verLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ThemedText {
                                            id: verLbl

                                            anchors.centerIn: parent
                                            text: "v" + (pluginCard.modelData.version || "1.0.0")
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: sizeLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ThemedText {
                                            id: sizeLbl

                                            anchors.centerIn: parent
                                            text: (pluginCard.modelData.defaultWidth || 240) + "×" + (pluginCard.modelData.defaultHeight || 180)
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        visible: pluginCard.screenCount > 0
                                        implicitWidth: cntLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surfaceAccentWarm
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineActive

                                        ThemedText {
                                            id: cntLbl

                                            anchors.centerIn: parent
                                            text: pluginCard.screenCount + " active"
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.accent
                                        }
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    visible: String(pluginCard.modelData.description || "") !== ""
                                    text: String(pluginCard.modelData.description || "")
                                    customSize: Tokens.fontCaption
                                    color: Tokens.textMuted
                                    wrapMode: Text.WordWrap
                                }
                            }

                            VeyraButton {
                                implicitHeight: 32
                                text: "+ Add"
                                onClicked: DesktopWidgetRegistry.addWidget(pluginCard.pluginId, root.selectedScreen)
                            }

                            VeyraButton {
                                visible: pluginCard.screenCount > 0
                                variant: "danger"
                                implicitHeight: 32
                                text: "Remove All"
                                onClicked: DesktopWidgetRegistry.removeWidgetsByPlugin(pluginCard.pluginId, root.selectedScreen)
                            }

                            VeyraSwitch {
                                checked: pluginCard.isActiveOnScreen
                                onToggled: DesktopWidgetRegistry.togglePluginOnScreen(pluginCard.pluginId, root.selectedScreen, checked)
                            }
                        }
                    }
                }
            }
        }

        // Active Instances Card (per selected monitor)
        AppGroup {
            Layout.columnSpan: grid.columns
            visible: root.activeInstances.length > 0
            title: "Active Instances on " + root.selectedScreen
            icon: "pixel-monitor"
            summary: root.activeInstances.length + " placed"
            collapsible: false
            showDividers: false

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Repeater {
                    model: root.activeInstances.length

                    delegate: Card {
                        id: instCard

                        required property int index
                        readonly property var inst: root.activeInstances[index] || ({})

                        Layout.fillWidth: true
                        implicitHeight: instRow.implicitHeight + Tokens.spaceSm * 2 + Tokens.buttonShadowOffset
                        contentPadding: Tokens.spaceSm
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: Tokens.outlineSubtle

                        RowLayout {
                            id: instRow

                            anchors.fill: parent
                            spacing: Tokens.spaceSm

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 1

                                ThemedText {
                                    text: "#" + (instCard.index + 1) + " · " + root.pluginLabel(instCard.inst.pluginId)
                                    customSize: Tokens.fontCaption + 1
                                    font.weight: Font.Bold
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                }

                                ThemedText {
                                    text: "(" + (instCard.inst.x || 0) + ", " + (instCard.inst.y || 0) + ") · "
                                        + Math.round(((instCard.inst.scale !== undefined ? instCard.inst.scale : 1.0)) * 100) + "% · z"
                                        + (instCard.inst.zIndex || 0)
                                    customSize: Tokens.fontMicro + 1
                                    font.family: Tokens.displayFontFamily
                                    color: Tokens.textMuted
                                }
                            }

                            VeyraButton {
                                variant: "ghost"
                                implicitHeight: 28
                                text: "Reset"
                                onClicked: DesktopWidgetRegistry.resetWidget(root.selectedScreen, instCard.index)
                            }

                            VeyraButton {
                                variant: "ghost"
                                implicitHeight: 28
                                text: "Raise"
                                onClicked: DesktopWidgetRegistry.raiseWidget(root.selectedScreen, instCard.index)
                            }

                            VeyraButton {
                                variant: "ghost"
                                implicitHeight: 28
                                text: "Lower"
                                onClicked: DesktopWidgetRegistry.lowerWidget(root.selectedScreen, instCard.index)
                            }

                            VeyraButton {
                                variant: "danger"
                                implicitHeight: 28
                                text: "Remove"
                                onClicked: DesktopWidgetRegistry.removeWidget(root.selectedScreen, instCard.index)
                            }
                        }
                    }
                }
            }
        }

        // Built-in Desktop Audio Visualizer (Cava) Bento Card
        AppGroup {
            Layout.columnSpan: grid.columns
            title: "Desktop Audio Visualizer (Cava)"
            icon: "pixel-music"
            badge: "BUILT-IN"
            showBadge: true
            showReset: true
            summary: SettingsService.desktopCavaEnabled
                ? (SettingsService.desktopCavaStyle + " · " + SettingsService.desktopCavaBarCount + " bars")
                : "Off"
            collapsible: false

            SettingToggle {
                label: "Enable Desktop Visualizer (Cava)"
                description: "Show live audio bars along the bottom desktop layer via cava. Stays unloaded when disabled, in Gaming mode, power-saver, or Eco Visuals Max."
                checked: SettingsService.desktopCavaEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.desktopCavaEnabled = checked
            }

            SettingSegmented {
                label: "Visualizer Style"
                description: "Pick the desktop cava visualizer style, including Neo-Cartoon Pixel Bars matched to the Vinyl Player widget."
                enabled: SettingsService.desktopCavaEnabled
                model: [
                    { "text": "Pixel", "value": "pixel" },
                    { "text": "Wave", "value": "wave" },
                    { "text": "Bars", "value": "bars" },
                    { "text": "Mirror", "value": "mirror" },
                    { "text": "Radial", "value": "radial" }
                ]
                currentValue: SettingsService.desktopCavaStyle
                defaultValue: "wave"
                onActivated: (value) => SettingsService.desktopCavaStyle = value
            }

            SettingSegmented {
                label: "Color Mode"
                description: "Color the cava audio bars using live Matugen accent tokens or a rainbow spectrum."
                enabled: SettingsService.desktopCavaEnabled
                model: [
                    { "text": "Gradient", "value": "gradient" },
                    { "text": "Accent", "value": "accent" },
                    { "text": "Complement", "value": "complementary" },
                    { "text": "Rainbow", "value": "rainbow" }
                ]
                currentValue: SettingsService.desktopCavaColorMode
                defaultValue: "gradient"
                onActivated: (value) => SettingsService.desktopCavaColorMode = value
            }

            SettingSpinBox {
                label: "Audio Bar Count"
                description: "Number of cava audio bars or wave sample points."
                enabled: SettingsService.desktopCavaEnabled
                from: 12
                to: 72
                stepSize: 4
                value: SettingsService.desktopCavaBarCount
                defaultValue: 36
                onMoved: (value) => SettingsService.desktopCavaBarCount = Math.max(12, Math.min(72, Math.round(value)))
            }

            SettingSpinBox {
                label: "Visualizer Height"
                description: "Maximum height of the desktop cava visualizer canvas."
                enabled: SettingsService.desktopCavaEnabled
                from: 50
                to: 300
                stepSize: 10
                value: SettingsService.desktopCavaHeight
                defaultValue: 92
                suffix: "px"
                onMoved: (value) => SettingsService.desktopCavaHeight = Math.max(50, Math.min(300, Math.round(value)))
            }

            SettingSpinBox {
                label: "Visualizer Width"
                description: "Maximum horizontal span of the desktop cava audio bars."
                enabled: SettingsService.desktopCavaEnabled
                from: 300
                to: 1800
                stepSize: 40
                value: SettingsService.desktopCavaWidth
                defaultValue: 720
                suffix: "px"
                onMoved: (value) => SettingsService.desktopCavaWidth = Math.max(300, Math.min(1800, Math.round(value)))
            }

            SettingSpinBox {
                label: "Visualizer Opacity"
                description: "Opacity of the cava visualizer overlay over the wallpaper."
                enabled: SettingsService.desktopCavaEnabled
                from: 20
                to: 100
                stepSize: 5
                value: Math.round(SettingsService.desktopCavaOpacity * 100)
                defaultValue: 90
                suffix: "%"
                onMoved: (value) => SettingsService.desktopCavaOpacity = Math.max(0.2, Math.min(1.0, Math.round(value) / 100))
            }

            SettingSpinBox {
                label: "Bar Spacing"
                description: "Gap between adjacent cava audio bars."
                enabled: SettingsService.desktopCavaEnabled
                from: 0
                to: 12
                stepSize: 1
                value: SettingsService.desktopCavaSpacing
                defaultValue: 4
                suffix: "px"
                onMoved: (value) => SettingsService.desktopCavaSpacing = Math.max(0, Math.min(12, Math.round(value)))
            }

            SettingSpinBox {
                label: "Bottom Margin"
                description: "Distance from the bottom monitor edge for the desktop visualizer."
                enabled: SettingsService.desktopCavaEnabled
                from: 0
                to: 200
                stepSize: 4
                value: SettingsService.desktopCavaBottomMargin
                defaultValue: 16
                suffix: "px"
                onMoved: (value) => SettingsService.desktopCavaBottomMargin = Math.max(0, Math.min(200, Math.round(value)))
            }

            SettingToggle {
                label: "Mirror Spectrum"
                description: "Symmetrically mirror cava audio bars outward from the center."
                enabled: SettingsService.desktopCavaEnabled
                checked: SettingsService.desktopCavaMirror
                defaultValue: true
                onToggled: (checked) => SettingsService.desktopCavaMirror = checked
            }

            SettingToggle {
                label: "Peak Caps"
                description: "Display floating peak-hold markers above Bars and Pixel audio bars."
                enabled: SettingsService.desktopCavaEnabled
                checked: SettingsService.desktopCavaPeakCaps
                defaultValue: true
                onToggled: (checked) => SettingsService.desktopCavaPeakCaps = checked
            }

            SettingToggle {
                label: "Soft Glow"
                description: "Add layered glow around Wave, Bars, Mirror, and Radial visualizer styles."
                enabled: SettingsService.desktopCavaEnabled
                checked: SettingsService.desktopCavaGlow
                defaultValue: true
                onToggled: (checked) => SettingsService.desktopCavaGlow = checked
            }

            SettingToggle {
                label: "React to Any Audio"
                description: "Keep the desktop cava visualizer awake for system audio even when no MPRIS player is playing."
                enabled: SettingsService.desktopCavaEnabled
                checked: SettingsService.desktopCavaAnyAudio
                defaultValue: false
                onToggled: (checked) => SettingsService.desktopCavaAnyAudio = checked
            }
        }
    }
}
