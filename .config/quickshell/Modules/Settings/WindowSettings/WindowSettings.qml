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

    pageTitle: "Hyprland"
    pageDescription: "One place for borders, gaps, per-app opacity, blur, shadows, shaders, animations, and layout."
    pageIcon: "pixel-monitor"
    activeSubTab: "layout"

    function borderStyleLabel(style) {
        const labels = {
            "gradient": "Gradient",
            "accent": "Primary",
            "complementary": "Secondary",
            "subtle": "Subtle"
        };
        return labels[style] || "Gradient";
    }

    function vrrLabel(mode) {
        const labels = ["Off", "On", "Fullscreen", "Video & Game"];
        return labels[mode] || "Off";
    }

    stickyHeader: SettingsSubTabBar {
        currentTab: root.activeSubTab
        tabs: [
            { id: "layout", label: "Layout", icon: "pixel-layers" },
            { id: "borders", label: "Borders & Gaps", icon: "pixel-window" },
            { id: "effects", label: "Effects", icon: "pixel-sparkles" },
            { id: "motion", label: "Motion & Gaming", icon: "pixel-monitor" }
        ]
        onTabSelected: (tabId) => {
            root.activeSubTab = tabId;
            root.resetScroll();
        }
    }

    Rectangle {
        visible: (HyprlandService.hyprConfigErrors || []).length > 0
        Layout.fillWidth: true
        implicitHeight: errCol.implicitHeight + Constants.sizeMd * 2
        radius: Tokens.radiusMd
        color: Tokens.dangerTint
        border.width: Tokens.outlineWidth
        border.color: Tokens.danger

        ColumnLayout {
            id: errCol

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Constants.sizeMd
            spacing: Constants.size2Xs

            ThemedText {
                text: "Hyprland Config Diagnostics (hyprctl configerrors)"
                customSize: Constants.sizeXs + 1
                font.weight: Font.Bold
                color: Tokens.danger
            }

            ThemedText {
                Layout.fillWidth: true
                text: (HyprlandService.hyprConfigErrors || []).slice(0, 5).join("\n")
                customSize: Constants.sizeXs
                color: Tokens.textPrimary
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Sub-Tab 1: Layout ───────────────────────────────────────────────────────
    SettingsBentoGrid {
        id: layoutGrid

        subTabKey: "layout"
        visible: root.activeSubTab === "layout"

        BentoCard {
            Layout.columnSpan: layoutGrid.columns
            eyebrow: "COMPOSITOR STATUS"
            icon: "pixel-monitor"
            attention: (HyprlandService.hyprConfigErrors || []).length > 0
            title: {
                if (!HyprlandService.hyprPrefsLoaded)
                    return "Reading compositor settings…";
                const errCount = (HyprlandService.hyprConfigErrors || []).length;
                return errCount > 0
                    ? "Hyprland config reported " + errCount + " error" + (errCount === 1 ? "" : "s")
                    : "Compositor healthy · 0 config errors";
            }
            subtitle: "Layout: " + (HyprlandService.hyprLayout === "master" ? "Master" : "Dwindle")
                + "  ·  VRR: " + root.vrrLabel(HyprlandService.hyprVrr)
                + "  ·  " + (HyprlandService.enableAnimations ? "Animations on" : "Animations off")

            headerActions: [
                VeyraButton {
                    text: "Reload Hyprland"
                    enabled: HyprlandService.hyprPrefsLoaded
                    onClicked: HyprlandService.reloadCompositor()
                },
                VeyraButton {
                    text: "Refresh"
                    enabled: HyprlandService.hyprPrefsLoaded
                    onClicked: HyprlandService.reloadHyprPrefs()
                }
            ]
        }

        GridLayout {
            Layout.columnSpan: layoutGrid.columns
            Layout.fillWidth: true
            columns: width >= 720 ? 4 : 2
            columnSpacing: Tokens.spaceMd
            rowSpacing: Tokens.spaceMd

            BentoStatTile {
                icon: "pixel-layers"
                label: "LAYOUT"
                value: HyprlandService.hyprLayout === "master" ? "Master" : "Dwindle"
                detail: "Tiling engine"
                active: root.activeSubTab === "layout"
                clickable: true
                onClicked: layoutBehaviorGroup.expanded = true
            }

            BentoStatTile {
                icon: "pixel-window"
                label: "BORDERS & GAPS"
                value: HyprlandService.hyprBorderSize + "px · r" + HyprlandService.hyprRounding
                detail: "Gaps " + HyprlandService.hyprGapsIn + " / " + HyprlandService.hyprGapsOut
                clickable: true
                onClicked: {
                    root.activeSubTab = "borders";
                    root.resetScroll();
                }
            }

            BentoStatTile {
                icon: "pixel-sparkles"
                label: "EFFECTS"
                value: HyprlandService.hyprBlur ? ("Blur " + HyprlandService.hyprBlurSize + "×" + HyprlandService.hyprBlurPasses) : "Blur off"
                detail: HyprlandService.hyprShadow ? "Shadows on" : "Shadows off"
                clickable: true
                onClicked: {
                    root.activeSubTab = "effects";
                    root.resetScroll();
                }
            }

            BentoStatTile {
                icon: "pixel-monitor"
                label: "MOTION & VRR"
                value: HyprlandService.enableAnimations ? (HyprlandService.animationSpeedFactor.toFixed(1) + "× speed") : "Off"
                detail: "VRR: " + root.vrrLabel(HyprlandService.hyprVrr)
                clickable: true
                onClicked: {
                    root.activeSubTab = "motion";
                    root.resetScroll();
                }
            }
        }

        AppGroup {
            id: layoutBehaviorGroup

            Layout.columnSpan: layoutGrid.columns
            title: "Layout & Workspace Behavior"
            icon: "pixel-layers"
            badge: "LIVE"
            summary: HyprlandService.hyprLayout === "master" ? "Master" : "Dwindle"
            collapsible: false
            columns: layoutGrid.columns
            showDividers: false

            SettingSegmented {
                label: "Tiling Layout"
                description: "Choose how new tiled windows are arranged."
                model: [
                    { "text": "Dwindle", "value": "dwindle" },
                    { "text": "Master", "value": "master" }
                ]
                currentValue: HyprlandService.hyprLayout
                onActivated: (value) => HyprlandService.hyprLayout = value
            }

            SettingToggle {
                id: preserveSplitToggle

                label: "Preserve Split Direction"
                description: "Keep split orientation stable. Smart Split enables this behavior automatically."
                enabled: HyprlandService.hyprLayout === "dwindle" && !HyprlandService.dwindleSmartSplit
                onToggled: (value) => HyprlandService.hyprPreserveSplit = value
                Binding on checked { value: HyprlandService.hyprPreserveSplit }
            }
        }

        AppGroup {
            Layout.columnSpan: layoutGrid.columns
            title: "Advanced Dwindle Options"
            icon: "pixel-sliders"
            badge: "DWINDLE"
            summary: "Smart split " + (HyprlandService.dwindleSmartSplit ? "on" : "off") + " · ratio " + HyprlandService.dwindleDefaultSplitRatio.toFixed(1)
            collapsible: true
            expanded: false
            columns: layoutGrid.columns
            showDividers: false
            visible: HyprlandService.hyprLayout === "dwindle" && SettingsService.settingsAdvancedMode

            SettingToggle {
                label: "Smart Split"
                description: "Choose split direction using the position of the pointer when opening a window."
                onToggled: (value) => {
                    HyprlandService.dwindleSmartSplit = value;
                    if (value)
                        HyprlandService.hyprPreserveSplit = true;
                }
                Binding on checked { value: HyprlandService.dwindleSmartSplit }
            }

            SettingToggle {
                label: "Smart Resizing"
                description: "Use the smart resize behavior when adjusting tiled windows."
                onToggled: (value) => HyprlandService.dwindleSmartResizing = value
                Binding on checked { value: HyprlandService.dwindleSmartResizing }
            }

            SettingSegmented {
                Layout.columnSpan: layoutGrid.columns
                label: "New Window Split"
                description: "Choose where a new window is placed relative to the existing split."
                model: [
                    { "text": "Pointer", "value": 0 },
                    { "text": "Left / Top", "value": 1 },
                    { "text": "Right / Bottom", "value": 2 }
                ]
                currentValue: HyprlandService.dwindleForceSplit
                onActivated: (value) => HyprlandService.dwindleForceSplit = value
            }

            SettingSpinBox {
                label: "Default Split Ratio"
                description: "Initial size ratio for a new Dwindle split. 1.0 gives both sides equal space."
                from: 0.1
                to: 1.9
                stepSize: 0.1
                decimals: 1
                value: HyprlandService.dwindleDefaultSplitRatio
                defaultValue: 1.0
                onMoved: (value) => HyprlandService.dwindleDefaultSplitRatio = value
            }

            SettingSpinBox {
                label: "Split Width Multiplier"
                description: "Adjust automatic split widths for wide or ultrawide displays."
                from: 0.1
                to: 3.0
                stepSize: 0.1
                decimals: 1
                value: HyprlandService.dwindleSplitWidthMultiplier
                defaultValue: 1.0
                onMoved: (value) => HyprlandService.dwindleSplitWidthMultiplier = value
            }

            SettingToggle {
                label: "Prefer Focused Window"
                description: "Use the active window as the preferred target when creating splits."
                onToggled: (value) => HyprlandService.dwindleUseActiveForSplits = value
                Binding on checked { value: HyprlandService.dwindleUseActiveForSplits }
            }

            SettingToggle {
                label: "Persistent Direction Override"
                description: "Keep a manually selected split direction active until changed again."
                onToggled: (value) => HyprlandService.dwindlePermanentDirectionOverride = value
                Binding on checked { value: HyprlandService.dwindlePermanentDirectionOverride }
            }

            SettingSegmented {
                label: "Split Ratio Target"
                description: "Choose which side receives the new split ratio."
                model: [
                    { "text": "Directional", "value": 0 },
                    { "text": "Focused", "value": 1 }
                ]
                currentValue: HyprlandService.dwindleSplitBias
                onActivated: (value) => HyprlandService.dwindleSplitBias = value
            }

            SettingToggle {
                label: "Precise Window Dragging"
                description: "Place dragged windows more precisely based on the pointer position."
                onToggled: (value) => HyprlandService.dwindlePreciseMouseMove = value
                Binding on checked { value: HyprlandService.dwindlePreciseMouseMove }
            }
        }

        AppGroup {
            Layout.columnSpan: layoutGrid.columns
            title: "Advanced Master Options"
            icon: "pixel-sliders"
            badge: "MASTER"
            summary: HyprlandService.masterOrientation + " · " + Math.round(HyprlandService.masterMfact * 100) + "%"
            collapsible: true
            expanded: false
            columns: layoutGrid.columns
            showDividers: false
            visible: HyprlandService.hyprLayout === "master" && SettingsService.settingsAdvancedMode

            SettingSegmented {
                Layout.columnSpan: layoutGrid.columns
                label: "Master Position"
                description: "Place the master area on the selected side of the screen."
                model: [
                    { "text": "Left", "value": "left" },
                    { "text": "Right", "value": "right" },
                    { "text": "Top", "value": "top" },
                    { "text": "Bottom", "value": "bottom" },
                    { "text": "Center", "value": "center" }
                ]
                currentValue: HyprlandService.masterOrientation
                onActivated: (value) => HyprlandService.masterOrientation = value
            }

            SettingSpinBox {
                label: "Master Area Size"
                description: "Set the master area's share of the available space."
                from: 10
                to: 90
                stepSize: 5
                value: Math.round(HyprlandService.masterMfact * 100)
                defaultValue: 55
                suffix: "%"
                onMoved: (value) => HyprlandService.masterMfact = value / 100
            }

            SettingSegmented {
                label: "New Window Placement"
                description: "Choose whether new windows join the master or stack area."
                model: [
                    { "text": "Master", "value": "master" },
                    { "text": "Stack", "value": "slave" },
                    { "text": "Inherit", "value": "inherit" }
                ]
                currentValue: HyprlandService.masterNewStatus
                onActivated: (value) => HyprlandService.masterNewStatus = value
            }

            SettingToggle {
                label: "Allow Small Splits"
                description: "Allow the master layout to create smaller splits when space is limited."
                onToggled: (value) => HyprlandService.masterAllowSmallSplit = value
                Binding on checked { value: HyprlandService.masterAllowSmallSplit }
            }

            SettingToggle {
                label: "Smart Resizing"
                description: "Use the pointer position to determine the direction of resize operations."
                onToggled: (value) => HyprlandService.masterSmartResizing = value
                Binding on checked { value: HyprlandService.masterSmartResizing }
            }

            SettingToggle {
                label: "New Windows on Top"
                description: "Place new stack windows at the top of the stack."
                onToggled: (value) => HyprlandService.masterNewOnTop = value
                Binding on checked { value: HyprlandService.masterNewOnTop }
            }

            SettingSegmented {
                label: "Place New Windows"
                description: "Choose where a new window is inserted relative to the focused window."
                model: [
                    { "text": "Default", "value": "none" },
                    { "text": "Before", "value": "before" },
                    { "text": "After", "value": "after" }
                ]
                currentValue: HyprlandService.masterNewOnActive
                onActivated: (value) => HyprlandService.masterNewOnActive = value
            }

            SettingToggle {
                label: "Drop Windows at Cursor"
                description: "Place dragged windows at the pointer position when dropping them."
                onToggled: (value) => HyprlandService.masterDropAtCursor = value
                Binding on checked { value: HyprlandService.masterDropAtCursor }
            }

            SettingToggle {
                label: "Keep Master Position"
                description: "Keep the master window in its configured position when no stack windows remain."
                onToggled: (value) => HyprlandService.masterAlwaysKeepPosition = value
                Binding on checked { value: HyprlandService.masterAlwaysKeepPosition }
            }

            SettingToggle {
                label: "Focus Master on Close"
                description: "Return focus to the master window when another window closes."
                onToggled: (value) => HyprlandService.masterFocusMasterOnClose = value
                Binding on checked { value: HyprlandService.masterFocusMasterOnClose }
            }

            SettingSpinBox {
                label: "Center Master Threshold"
                description: "Number of stack windows required before the centered master layout activates. Set to 0 to always center."
                visible: HyprlandService.masterOrientation === "center"
                from: 0
                to: 10
                stepSize: 1
                value: HyprlandService.masterSlaveCountForCenter
                defaultValue: 2
                onMoved: (value) => HyprlandService.masterSlaveCountForCenter = Math.round(value)
            }

            SettingSegmented {
                Layout.columnSpan: layoutGrid.columns
                label: "Center Fallback"
                description: "Choose where the master area moves when the center threshold is not met."
                visible: HyprlandService.masterOrientation === "center"
                model: [
                    { "text": "Left", "value": "left" },
                    { "text": "Right", "value": "right" },
                    { "text": "Top", "value": "top" },
                    { "text": "Bottom", "value": "bottom" }
                ]
                currentValue: HyprlandService.masterCenterFallback
                onActivated: (value) => HyprlandService.masterCenterFallback = value
            }
        }
    }

    // ── Sub-Tab 2: Borders & Gaps ───────────────────────────────────────────────
    SettingsBentoGrid {
        id: bordersGrid

        subTabKey: "borders"
        visible: root.activeSubTab === "borders"

        AppGroup {
            id: bordersCornersGroup

            Layout.columnSpan: bordersGrid.columns
            title: "Borders & Style"
            icon: "pixel-window"
            summary: HyprlandService.hyprBorderSize + "px · " + root.borderStyleLabel(SettingsService.hyprBorderStyle)
            showReset: true
            collapsible: false
            columns: bordersGrid.columns
            showDividers: false

            SettingSpinBox {
                label: "Border Thickness"
                description: "Set the active and inactive window border width."
                from: 0
                to: 10
                stepSize: 1
                value: HyprlandService.hyprBorderSize
                defaultValue: 2
                suffix: "px"
                onMoved: (value) => HyprlandService.hyprBorderSize = Math.round(value)
            }

            SettingSegmented {
                Layout.columnSpan: bordersGrid.columns
                label: "Active Border Style"
                description: "Choose how the focused window's border is colored from your palette."
                model: [
                    { "text": "Gradient", "value": "gradient" },
                    { "text": "Primary", "value": "accent" },
                    { "text": "Secondary", "value": "complementary" },
                    { "text": "Subtle", "value": "subtle" }
                ]
                currentValue: SettingsService.hyprBorderStyle
                defaultValue: "gradient"
                onActivated: (value) => SettingsService.hyprBorderStyle = value
            }

            SettingSpinBox {
                label: "Border Gradient Angle"
                description: "Direction of the two-color gradient around the active window."
                visible: SettingsService.hyprBorderStyle === "gradient"
                from: 0
                to: 360
                stepSize: 15
                value: SettingsService.hyprBorderAngle
                defaultValue: 45
                suffix: "°"
                onMoved: (value) => SettingsService.hyprBorderAngle = Math.round(value)
            }

            SettingToggle {
                label: "Rotating Gradient Border"
                description: "Continuously rotate the active window's accent gradient border."
                visible: SettingsService.hyprBorderStyle === "gradient"
                onToggled: (value) => SettingsService.hyprAnimBorderSpin = value
                Binding on checked { value: SettingsService.hyprAnimBorderSpin }
            }

            SettingSpinBox {
                label: "Border Spin Duration"
                description: "Lower values spin the gradient border faster; higher values slow it down."
                visible: SettingsService.hyprBorderStyle === "gradient" && SettingsService.hyprAnimBorderSpin
                from: 15
                to: 120
                stepSize: 5
                value: SettingsService.hyprAnimBorderSpeed
                defaultValue: 60
                onMoved: (value) => SettingsService.hyprAnimBorderSpeed = Math.round(value)
            }

            SettingToggle {
                label: "Resize Windows on Border"
                description: "Allow clicking and dragging window borders directly to resize."
                onToggled: (value) => HyprlandService.hyprResizeOnBorder = value
                Binding on checked { value: HyprlandService.hyprResizeOnBorder }
            }

            SettingToggle {
                label: "Borderless Single Window"
                description: "Automatically hide borders and corner rounding when only one tiled window is visible on a workspace."
                onToggled: (value) => SettingsService.hyprSmartBorderless = value
                Binding on checked { value: SettingsService.hyprSmartBorderless }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Corner Rounding"
            icon: "pixel-window"
            summary: HyprlandService.hyprRounding + "px · p" + HyprlandService.hyprRoundingPower.toFixed(1)
            showReset: true
            collapsible: false

            SettingSpinBox {
                label: "Corner Rounding"
                description: "Round the corners of application windows."
                from: 0
                to: 40
                stepSize: 1
                value: HyprlandService.hyprRounding
                defaultValue: 16
                suffix: "px"
                onMoved: (value) => HyprlandService.hyprRounding = Math.round(value)
            }

            SettingSpinBox {
                label: "Corner Squircle Power"
                description: "2.0 is a standard circle; higher values (2.5–4.0) create smoother squircle corners."
                from: 1.0
                to: 4.0
                stepSize: 0.1
                decimals: 1
                value: HyprlandService.hyprRoundingPower
                defaultValue: 2.5
                onMoved: (value) => HyprlandService.hyprRoundingPower = Number(value.toFixed(1))
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Window Gaps"
            icon: "pixel-layers"
            summary: HyprlandService.hyprGapsIn + "px in · " + HyprlandService.hyprGapsOut + "px out" + (SettingsService.hyprSmartGaps ? " · Smart" : "")
            showReset: true
            collapsible: false

            SettingToggle {
                label: "Smart Gaps (Single Window)"
                description: "Remove inner and outer gaps automatically when only one tiled window is open on a workspace."
                onToggled: (value) => SettingsService.hyprSmartGaps = value
                Binding on checked { value: SettingsService.hyprSmartGaps }
            }

            SettingSpinBox {
                label: "Inner Gaps"
                description: "Space between tiled windows."
                from: 0
                to: 30
                stepSize: 1
                value: HyprlandService.hyprGapsIn
                defaultValue: 4
                suffix: "px"
                onMoved: (value) => HyprlandService.hyprGapsIn = Math.round(value)
            }

            SettingSpinBox {
                label: "Outer Gaps"
                description: "Space between windows and the screen edge."
                from: 0
                to: 60
                stepSize: 1
                value: HyprlandService.hyprGapsOut
                defaultValue: 8
                suffix: "px"
                onMoved: (value) => HyprlandService.hyprGapsOut = Math.round(value)
            }
        }
    }

    // ── Sub-Tab 3: Effects ──────────────────────────────────────────────────────
    SettingsBentoGrid {
        id: effectsGrid

        subTabKey: "effects"
        visible: root.activeSubTab === "effects"

        AppGroup {
            id: blurShadersGroup

            Layout.columnSpan: effectsGrid.columns
            title: "Blur, Transparency & Shaders"
            icon: "pixel-sparkles"
            summary: (HyprlandService.hyprBlur ? "Blur " + HyprlandService.hyprBlurSize + "/" + HyprlandService.hyprBlurPasses : "Blur Off") + (SettingsService.hyprScreenShader !== "none" ? " · " + SettingsService.hyprScreenShader : "")
            collapsible: false
            columns: effectsGrid.columns
            showDividers: false

            SettingToggle {
                id: blurToggle

                label: "Enable Window Blur"
                description: "Use background blur for translucent windows and shell surfaces."
                onToggled: (value) => HyprlandService.hyprBlur = value
                Binding on checked { value: HyprlandService.hyprBlur }
            }

            SettingToggle {
                label: "Blur X-Ray"
                description: "Floating windows blur the wallpaper directly instead of windows underneath (lower GPU usage)."
                enabled: HyprlandService.hyprBlur
                opacity: enabled ? 1 : 0.48
                onToggled: (value) => HyprlandService.hyprBlurXray = value
                Binding on checked { value: HyprlandService.hyprBlurXray }
            }

            SettingSpinBox {
                label: "Blur Size"
                description: "Higher values produce a softer, more diffuse blur."
                enabled: HyprlandService.hyprBlur
                opacity: enabled ? 1 : 0.48
                from: 1
                to: 20
                stepSize: 1
                value: HyprlandService.hyprBlurSize
                defaultValue: 6
                onMoved: (value) => HyprlandService.hyprBlurSize = Math.round(value)
            }

            SettingSpinBox {
                label: "Blur Passes"
                description: "More passes improve smoothness at a higher GPU cost."
                enabled: HyprlandService.hyprBlur
                opacity: enabled ? 1 : 0.48
                from: 1
                to: 10
                stepSize: 1
                value: HyprlandService.hyprBlurPasses
                defaultValue: 4
                onMoved: (value) => HyprlandService.hyprBlurPasses = Math.round(value)
            }

            ThemedSelect {
                label: "Blur Variant (Hyprland 0.57+)"
                description: "Choose a special blur shader effect (animated variants use extra GPU; auto-pauses on battery Eco)."
                enabled: HyprlandService.hyprBlur
                opacity: enabled ? 1 : 0.48
                comboWidth: 200
                model: [
                    "Kawase (Standard)",
                    "Frost",
                    "Acrylic",
                    "Prism",
                    "Haze",
                    "Aurora (Animated)",
                    "Drops (Animated)",
                    "Water (Animated)",
                    "Ripple (Animated)",
                    "Heat Shimmer (Animated)",
                    "Fluid Jar (Animated)"
                ]
                currentIndex: {
                    const vals = ["kawase", "frost", "acrylic", "prism", "haze", "aurora", "drops", "water", "ripple", "heat_shimmer", "fluid_jar"];
                    const idx = vals.indexOf(SettingsService.hyprBlurVariant);
                    return idx >= 0 ? idx : 0;
                }
                onActivated: (index) => {
                    const vals = ["kawase", "frost", "acrylic", "prism", "haze", "aurora", "drops", "water", "ripple", "heat_shimmer", "fluid_jar"];
                    SettingsService.hyprBlurVariant = vals[index] || "kawase";
                }
            }

            SettingSpinBox {
                label: "Blur Vibrancy"
                description: "Boost color saturation behind frosted translucent surfaces."
                enabled: HyprlandService.hyprBlur
                opacity: enabled ? 1 : 0.48
                from: 0
                to: 100
                stepSize: 5
                value: HyprlandService.hyprBlurVibrancy
                defaultValue: 17
                suffix: "%"
                onMoved: (value) => HyprlandService.hyprBlurVibrancy = Math.round(value)
            }

            SettingSegmented {
                Layout.columnSpan: effectsGrid.columns
                label: "Screen Shader"
                description: "Apply a real-time GLSL screen effect (cycle anytime with SUPER+ALT+H)."
                model: [
                    { "text": "Off", "value": "none" },
                    { "text": "Vibrance", "value": "vibrance" },
                    { "text": "Bloom", "value": "bloom" },
                    { "text": "Film Grain", "value": "film-grain" },
                    { "text": "CRT", "value": "crt" },
                    { "text": "Warm", "value": "warm" }
                ]
                currentValue: SettingsService.hyprScreenShader
                onActivated: (value) => SettingsService.hyprScreenShader = value
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Shadows & Accent Glow"
            icon: "pixel-sun"
            summary: HyprlandService.hyprShadow ? (SettingsService.shadowGlowEnabled ? "Glow " + SettingsService.shadowGlowOpacity + "% · " + HyprlandService.hyprShadowRange + "px" : "Shadow " + HyprlandService.hyprShadowRange + "px") : "Off"
            collapsible: false

            SettingToggle {
                id: shadowToggle

                label: "Enable Window Shadows"
                description: "Add depth around floating and tiled windows."
                onToggled: (value) => HyprlandService.hyprShadow = value
                Binding on checked { value: HyprlandService.hyprShadow }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeMd
                enabled: HyprlandService.hyprShadow
                opacity: enabled ? 1 : 0.48

                SettingToggle {
                    label: "Accent Window Glow"
                    description: "Tint the focused window's shadow with your wallpaper palette instead of a dark shadow."
                    onToggled: (value) => SettingsService.shadowGlowEnabled = value
                    Binding on checked { value: SettingsService.shadowGlowEnabled }
                }

                SettingSegmented {
                    label: "Glow Color"
                    description: "Choose which palette accent colors the active window glow."
                    visible: SettingsService.shadowGlowEnabled
                    model: [
                        { "text": "Primary", "value": "accent" },
                        { "text": "Secondary", "value": "complementary" }
                    ]
                    currentValue: SettingsService.shadowGlowMode
                    onActivated: (value) => SettingsService.shadowGlowMode = value
                }

                SettingSpinBox {
                    label: "Glow Intensity"
                    description: "Opacity of the focused window's accent glow."
                    visible: SettingsService.shadowGlowEnabled
                    from: 10
                    to: 100
                    stepSize: 5
                    value: SettingsService.shadowGlowOpacity
                    defaultValue: 80
                    suffix: "%"
                    onMoved: (value) => SettingsService.shadowGlowOpacity = Math.round(value)
                }

                SettingSpinBox {
                    label: "Glow & Shadow Range"
                    description: "Controls how far the window shadow or accent glow extends."
                    from: 1
                    to: 60
                    stepSize: 1
                    value: HyprlandService.hyprShadowRange
                    defaultValue: 14
                    suffix: "px"
                    onMoved: (value) => HyprlandService.hyprShadowRange = Math.round(value)
                }

                SettingSpinBox {
                    label: "Glow Falloff (Render Power)"
                    description: "Lower values create a wider, softer halo; higher values tighten the glow near the border."
                    from: 1
                    to: 4
                    stepSize: 1
                    value: HyprlandService.hyprShadowRenderPower
                    defaultValue: 3
                    onMoved: (value) => HyprlandService.hyprShadowRenderPower = Math.round(value)
                }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Window Opacity & Dimming"
            icon: "pixel-window"
            summary: HyprlandService.hyprActiveOpacity + "% / " + HyprlandService.hyprInactiveOpacity + "%" + (HyprlandService.hyprDimInactive ? " · Dim " + HyprlandService.hyprDimStrength + "%" : "")
            showReset: true
            collapsible: false

            SettingSpinBox {
                label: "Focused Window"
                description: "Default opacity of the currently focused application."
                from: 20
                to: 100
                stepSize: 5
                value: HyprlandService.hyprActiveOpacity
                defaultValue: 100
                suffix: "%"
                onMoved: (value) => HyprlandService.hyprActiveOpacity = Math.round(value)
            }

            SettingSpinBox {
                label: "Unfocused Windows"
                description: "Default opacity applied to windows that are not focused."
                from: 20
                to: 100
                stepSize: 5
                value: HyprlandService.hyprInactiveOpacity
                defaultValue: 95
                suffix: "%"
                onMoved: (value) => HyprlandService.hyprInactiveOpacity = Math.round(value)
            }

            SettingToggle {
                label: "Dim Unfocused Windows"
                description: "Subtly darken background windows to keep focus on the active window."
                onToggled: (value) => HyprlandService.hyprDimInactive = value
                Binding on checked { value: HyprlandService.hyprDimInactive }
            }

            SettingSpinBox {
                label: "Dim Strength"
                description: "How strongly unfocused windows are darkened."
                visible: HyprlandService.hyprDimInactive
                from: 0
                to: 50
                stepSize: 1
                value: HyprlandService.hyprDimStrength
                defaultValue: 5
                suffix: "%"
                onMoved: (value) => HyprlandService.hyprDimStrength = Math.round(value)
            }
        }

        AppGroup {
            Layout.columnSpan: effectsGrid.columns
            title: "Per-App Opacity"
            icon: "pixel-apps"
            summary: "Zen " + SettingsService.appOpacityBrowsers + "% · Discord " + SettingsService.appOpacityDiscord + "% · Foot " + SettingsService.terminalOpacityFoot + "%"
            showReset: true
            advancedOnly: true
            collapsible: true
            expanded: true
            columns: effectsGrid.columns
            showDividers: false

            SettingSpinBox {
                label: "Browsers (Zen, Firefox, Chrome, Brave)"
                description: "100% keeps web content opaque; lower values add frosted translucency."
                from: 50
                to: 100
                stepSize: 1
                value: SettingsService.appOpacityBrowsers
                defaultValue: 100
                suffix: "%"
                onMoved: (value) => SettingsService.appOpacityBrowsers = Math.round(value)
            }

            SettingSpinBox {
                label: "Discord & Vesktop"
                description: "Active opacity for Discord and Vesktop (inactive windows dim by 6%)."
                from: 50
                to: 100
                stepSize: 1
                value: SettingsService.appOpacityDiscord
                defaultValue: 93
                suffix: "%"
                onMoved: (value) => SettingsService.appOpacityDiscord = Math.round(value)
            }

            SettingSpinBox {
                label: "Spotify"
                description: "Active opacity for Spotify."
                from: 50
                to: 100
                stepSize: 1
                value: SettingsService.appOpacitySpotify
                defaultValue: 93
                suffix: "%"
                onMoved: (value) => SettingsService.appOpacitySpotify = Math.round(value)
            }

            SettingSpinBox {
                label: "Telegram"
                description: "Active opacity for Telegram Desktop."
                from: 50
                to: 100
                stepSize: 1
                value: SettingsService.appOpacityTelegram
                defaultValue: 93
                suffix: "%"
                onMoved: (value) => SettingsService.appOpacityTelegram = Math.round(value)
            }

            SettingSpinBox {
                label: "Dolphin File Manager"
                description: "Active opacity for KDE Dolphin."
                from: 50
                to: 100
                stepSize: 1
                value: SettingsService.appOpacityDolphin
                defaultValue: 93
                suffix: "%"
                onMoved: (value) => SettingsService.appOpacityDolphin = Math.round(value)
            }

            SettingSpinBox {
                label: "Code Editors (VSCodium, Code, Zed)"
                description: "Active opacity for VSCodium, VS Code, and Zed."
                from: 50
                to: 100
                stepSize: 1
                value: SettingsService.appOpacityEditors
                defaultValue: 95
                suffix: "%"
                onMoved: (value) => SettingsService.appOpacityEditors = Math.round(value)
            }

            SettingSpinBox {
                label: "Media Players (mpv, VLC, Gwenview)"
                description: "100% keeps videos and images crisp with accurate colors."
                from: 50
                to: 100
                stepSize: 1
                value: SettingsService.appOpacityMedia
                defaultValue: 100
                suffix: "%"
                onMoved: (value) => SettingsService.appOpacityMedia = Math.round(value)
            }

            SettingSpinBox {
                label: "Foot Terminal Background"
                description: "Sets background alpha in foot.ini so text stays 100% crisp (applies to new Foot windows)."
                from: 40
                to: 100
                stepSize: 1
                value: SettingsService.terminalOpacityFoot
                defaultValue: 90
                suffix: "%"
                onMoved: (value) => SettingsService.terminalOpacityFoot = Math.round(value)
            }

            SettingSpinBox {
                label: "Kitty Terminal Background"
                description: "Sets background_opacity in kitty.conf and reloads open Kitty windows live."
                from: 40
                to: 100
                stepSize: 1
                value: SettingsService.terminalOpacityKitty
                defaultValue: 90
                suffix: "%"
                onMoved: (value) => SettingsService.terminalOpacityKitty = Math.round(value)
            }

            ThemedText {
                Layout.columnSpan: effectsGrid.columns
                Layout.fillWidth: true
                text: "For any other app, add a custom rule in Window Rules & Displays."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Sub-Tab 4: Motion & Gaming ──────────────────────────────────────────────
    SettingsBentoGrid {
        id: motionGrid

        subTabKey: "motion"
        visible: root.activeSubTab === "motion"

        AppGroup {
            id: animationMotionGroup

            Layout.columnSpan: motionGrid.columns
            title: "Animation & Motion"
            icon: "pixel-sparkles"
            summary: HyprlandService.enableAnimations ? (SettingsService.hyprAnimCurve + " · " + HyprlandService.animationSpeedFactor.toFixed(1) + "x") : "Off"
            collapsible: false
            columns: motionGrid.columns
            showDividers: false

            SettingToggle {
                id: animationsToggle

                label: "Enable Hyprland Animations"
                description: "Turn compositor window, workspace and fade animations on or off."
                onToggled: (value) => HyprlandService.enableAnimations = value
                Binding on checked { value: HyprlandService.enableAnimations }
            }

            SettingSpinBox {
                label: "Animation Speed"
                description: "Controls Veyra's interface transition timing alongside Hyprland's animation preference."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                from: 0
                to: 2
                stepSize: 0.1
                decimals: 1
                value: HyprlandService.enableAnimations ? HyprlandService.animationSpeedFactor : 0
                suffix: "x"
                allowOff: true
                offText: "Off"
                onMoved: (value) => {
                    if (value <= 0.001) {
                        HyprlandService.enableAnimations = false;
                    } else {
                        HyprlandService.animationSpeedFactor = Number(value.toFixed(1));
                        if (!HyprlandService.enableAnimations)
                            HyprlandService.enableAnimations = true;
                    }
                }
            }

            SettingSegmented {
                Layout.columnSpan: motionGrid.columns
                label: "Quick Animation Preset"
                description: "Apply a curated Hyprland 0.57 motion bundle in one click."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                model: [
                    { "text": "Expressive", "value": "expressive" },
                    { "text": "Snappy", "value": "snappy" },
                    { "text": "Silk", "value": "silk" },
                    { "text": "Neo-Bounce", "value": "bouncy" },
                    { "text": "Minimal", "value": "minimal" }
                ]
                currentValue: {
                    if (SettingsService.hyprAnimCurve === "bouncy") return "bouncy";
                    if (SettingsService.hyprAnimCurve === "silk") return "silk";
                    if (SettingsService.hyprAnimCurve === "instant") return "minimal";
                    if (SettingsService.hyprAnimCurve === "snappy") return "snappy";
                    return "expressive";
                }
                onActivated: (value) => SettingsService.applyAnimationPreset(value)
            }

            ThemedSelect {
                label: "Animation Curve (Feel)"
                description: "Motion easing curve for windows, workspaces, and popups."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                comboWidth: 210
                model: [
                    "Overshot (Balanced Pop)",
                    "Spring (Lively)",
                    "Neo-Bounce (Cartoon Pop)",
                    "Silk (Ultra-Smooth)",
                    "Smooth (Ease)",
                    "Snappy (Fast Gaming)",
                    "Instant (Crisp)"
                ]
                currentIndex: {
                    const vals = ["overshot", "spring", "bouncy", "silk", "ease", "snappy", "instant"];
                    const idx = vals.indexOf(SettingsService.hyprAnimCurve);
                    return idx >= 0 ? idx : 0;
                }
                onActivated: (index) => {
                    const vals = ["overshot", "spring", "bouncy", "silk", "ease", "snappy", "instant"];
                    SettingsService.hyprAnimCurve = vals[index] || "overshot";
                }
            }

            ThemedSelect {
                label: "Window Open & Close Style"
                description: "Choose how windows appear and disappear."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                comboWidth: 210
                model: [
                    "Pop-in 80% (Default)",
                    "Deep Zoom (Pop-in 60%)",
                    "Subtle Pop (Pop-in 90%)",
                    "Slide",
                    "Slide from Top",
                    "Slide from Bottom",
                    "Gnomed"
                ]
                currentIndex: {
                    const vals = ["popin 80%", "popin 60%", "popin 90%", "slide", "slide top", "slide bottom", "gnomed"];
                    const idx = vals.indexOf(SettingsService.hyprAnimWindowStyle);
                    return idx >= 0 ? idx : 0;
                }
                onActivated: (index) => {
                    const vals = ["popin 80%", "popin 60%", "popin 90%", "slide", "slide top", "slide bottom", "gnomed"];
                    SettingsService.hyprAnimWindowStyle = vals[index] || "popin 80%";
                }
            }

            ThemedSelect {
                label: "Workspace Switch Style"
                description: "Choose how workspaces transition when switching."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                comboWidth: 210
                model: [
                    "Slide (Horizontal)",
                    "Slide (Vertical)",
                    "Slide + Fade (Horizontal)",
                    "Slide + Fade (Vertical)",
                    "Fade Only"
                ]
                currentIndex: {
                    const vals = ["slide", "slidevert", "slidefade 20%", "slidefadevert 20%", "fade"];
                    const idx = vals.indexOf(SettingsService.hyprAnimWorkspaceStyle);
                    return idx >= 0 ? idx : 0;
                }
                onActivated: (index) => {
                    const vals = ["slide", "slidevert", "slidefade 20%", "slidefadevert 20%", "fade"];
                    SettingsService.hyprAnimWorkspaceStyle = vals[index] || "slide";
                }
            }

            ThemedSelect {
                label: "Dropdown / Special Workspace Style"
                description: "Transition for special workspaces like the SUPER + ` scratchpad terminal."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                comboWidth: 210
                model: ["Slide Vertical", "Slide + Fade Vertical", "Pop-in 85%", "Fade"]
                currentIndex: {
                    const vals = ["slidevert", "slidefadevert 20%", "popin 85%", "fade"];
                    const idx = vals.indexOf(SettingsService.hyprAnimSpecialStyle);
                    return idx >= 0 ? idx : 0;
                }
                onActivated: (index) => {
                    const vals = ["slidevert", "slidefadevert 20%", "popin 85%", "fade"];
                    SettingsService.hyprAnimSpecialStyle = vals[index] || "slidevert";
                }
            }

            SettingToggle {
                label: "Rotating Gradient Border"
                description: "Continuously rotate the active window's accent gradient border."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                onToggled: (value) => SettingsService.hyprAnimBorderSpin = value
                Binding on checked { value: SettingsService.hyprAnimBorderSpin }
            }

            SettingSpinBox {
                label: "Border Spin Duration"
                description: "Lower values spin the gradient border faster; higher values slow it down."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                visible: SettingsService.hyprAnimBorderSpin
                from: 15
                to: 120
                stepSize: 5
                value: SettingsService.hyprAnimBorderSpeed
                defaultValue: 60
                onMoved: (value) => SettingsService.hyprAnimBorderSpeed = Math.round(value)
            }

            SettingToggle {
                label: "Shell & Layer Pop-in"
                description: "Animate bars, menus, and overlay popups."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                onToggled: (value) => SettingsService.hyprAnimLayers = value
                Binding on checked { value: SettingsService.hyprAnimLayers }
            }

            SettingSegmented {
                label: "Layer Animation Style"
                description: "Transition style for popups, launchers, and overlays."
                enabled: HyprlandService.enableAnimations
                visible: SettingsService.hyprAnimLayers
                opacity: enabled ? 1 : 0.48
                model: [
                    { "text": "Pop-in", "value": "popin 90%" },
                    { "text": "Slide Top", "value": "slide top" },
                    { "text": "Fade", "value": "fade" }
                ]
                currentValue: SettingsService.hyprAnimLayerStyle
                onActivated: (value) => SettingsService.hyprAnimLayerStyle = value
            }

            SettingToggle {
                label: "Workspace Wraparound Animation"
                description: "Keep slide direction natural when wrapping between the first and last workspace."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                onToggled: (value) => SettingsService.hyprAnimWorkspaceWraparound = value
                Binding on checked { value: SettingsService.hyprAnimWorkspaceWraparound }
            }

            SettingToggle {
                label: "Animate Manual Window Resizes"
                description: "Smoothly interpolate window frames while resizing by mouse or keyboard."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                onToggled: (value) => SettingsService.hyprAnimManualResizes = value
                Binding on checked { value: SettingsService.hyprAnimManualResizes }
            }

            SettingToggle {
                label: "Animate Mouse Window Dragging"
                description: "Add smooth trailing motion when dragging windows with the mouse."
                enabled: HyprlandService.enableAnimations
                opacity: enabled ? 1 : 0.48
                onToggled: (value) => SettingsService.hyprAnimMouseDragging = value
                Binding on checked { value: SettingsService.hyprAnimMouseDragging }
            }

            ThemedText {
                Layout.columnSpan: motionGrid.columns
                Layout.fillWidth: true
                text: "Power Saver and Game Mode may temporarily reduce motion."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Pointer & Focus Behavior"
            icon: "pixel-cursor"
            summary: HyprlandService.mouseFollowMouse !== 0 ? "Follow pointer" : "Click to focus"
            collapsible: false
            advancedOnly: true

            SettingToggle {
                id: focusFollowsPointerToggle

                label: "Focus Follows Pointer"
                description: "Move keyboard focus to the window under the pointer."
                onToggled: (value) => HyprlandService.mouseFollowMouse = value ? 1 : 0
                Binding on checked { value: HyprlandService.mouseFollowMouse !== 0 }
            }

            SettingSpinBox {
                label: "Cursor Inactive Timeout"
                description: "Hide the pointer after it has been idle. Set to Off to disable."
                from: 0
                to: 60
                stepSize: 1
                value: HyprlandService.cursorInactiveTimeout
                defaultValue: 5
                suffix: "s"
                allowOff: true
                offText: "Off"
                onMoved: (value) => HyprlandService.cursorInactiveTimeout = Math.round(value)
            }

            SettingToggle {
                id: preventCursorWarpsToggle

                label: "Prevent Cursor Warps"
                description: "Stop automatic pointer movement when focus changes."
                onToggled: (value) => HyprlandService.cursorNoWarps = value
                Binding on checked { value: HyprlandService.cursorNoWarps }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Display Sync & Gaming Performance"
            icon: "pixel-monitor"
            summary: "VRR " + root.vrrLabel(HyprlandService.hyprVrr) + " · Tearing " + (HyprlandService.hyprAllowTearing ? "On" : "Off")
            showReset: true
            collapsible: false
            advancedOnly: true

            SettingSegmented {
                label: "Adaptive Sync (VRR)"
                description: "Match monitor refresh rate to frame rate on FreeSync / G-Sync displays."
                model: [
                    { "text": "Off", "value": 0 },
                    { "text": "On", "value": 1 },
                    { "text": "Fullscreen", "value": 2 },
                    { "text": "Video & Game", "value": 3 }
                ]
                currentValue: HyprlandService.hyprVrr
                defaultValue: 0
                onActivated: (value) => HyprlandService.hyprVrr = Math.round(value)
            }

            SettingToggle {
                label: "Allow Tearing (Low-Latency Games)"
                description: "Permit immediate frame presentation for fullscreen games that request tearing to reduce input lag."
                onToggled: (value) => HyprlandService.hyprAllowTearing = value
                Binding on checked { value: HyprlandService.hyprAllowTearing }
            }
        }
    }
}
