import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

SettingsBentoGrid {
    id: paletteGrid

    required property var studio

    subTabKey: "palette"
    visible: studio.activeSubTab === "palette"

    BentoCard {
        Layout.columnSpan: paletteGrid.columns
        eyebrow: Theme.generateFromWallpaper ? "DYNAMIC WALLPAPER PALETTE" : "MANUAL PALETTE"
        title: Theme.currentScheme || "Custom"
        subtitle: (studio.schemeTypeNames[SettingsService.matugenSchemeType] || "Auto") + " · " + studio.contrastName(SettingsService.matugenContrast) + " contrast · " + studio.surfaceTintName(SettingsService.darkSurfaceTint) + " tint"
        icon: "pixel-palette"

        headerActions: [
            VeyraButton {
                text: "Regenerate"
                enabled: WallpaperManager.currentImagePath !== ""
                onClicked: Theme.generateTheme(WallpaperManager.currentImagePath)
            }
        ]

        GridLayout {
            Layout.fillWidth: true
            columns: width >= 560 ? 4 : 2
            columnSpacing: Constants.sizeSm
            rowSpacing: Constants.sizeSm

            Repeater {
                model: [
                    { label: "Surface", swatch: Theme.opaqueBg },
                    { label: "Text", swatch: Theme.fg },
                    { label: "Primary", swatch: Theme.accent },
                    { label: "Complementary", swatch: Theme.accentComplementary }
                ]

                delegate: Card {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: swatchCardCol.implicitHeight + Constants.sizeSm * 2 + Tokens.buttonShadowOffset
                    contentPadding: Constants.sizeSm
                    cardRadius: Tokens.radiusMd
                    shadowOffset: Tokens.buttonShadowOffset
                    backgroundColor: Tokens.surface2
                    borderColor: Tokens.outlineSubtle

                    ColumnLayout {
                        id: swatchCardCol

                        anchors.fill: parent
                        spacing: Constants.sizeXs

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 28
                            radius: Tokens.radiusSm
                            color: modelData.swatch
                            border.width: Tokens.outlineWidth
                            border.color: Tokens.outlineContrast
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: modelData.label
                            customSize: Constants.sizeXs + 1
                            font.weight: Font.Bold
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: String(modelData.swatch).toUpperCase()
                            customSize: Constants.sizeXs
                            font.features: ({ "tnum": 1 })
                            color: Tokens.textMuted
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        GridLayout {
            visible: Boolean(Theme.wallpaperColors && Theme.wallpaperColors.dark && Theme.wallpaperColors.light)
            Layout.fillWidth: true
            columns: width >= 520 ? 2 : 1
            columnSpacing: Constants.sizeSm
            rowSpacing: Constants.sizeSm

            Repeater {
                model: [
                    { label: "Dark Palette", icon: "pixel-moon", isDarkVariant: true, data: Theme.wallpaperColors ? Theme.wallpaperColors.dark : null },
                    { label: "Light Palette", icon: "pixel-sun", isDarkVariant: false, data: Theme.wallpaperColors ? Theme.wallpaperColors.light : null }
                ]

                delegate: Item {
                    id: variantCard

                    required property var modelData
                    readonly property bool isCurrent: Boolean(modelData.data) && (
                        (Theme.generateFromWallpaper && Theme.isDark === modelData.isDarkVariant)
                        || String(Theme.opaqueBg).toLowerCase() === String(modelData.data.bg || "").toLowerCase()
                    )

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    implicitHeight: 54 + Tokens.buttonShadowOffset

                    Rectangle {
                        z: 0
                        x: 0
                        y: Tokens.buttonShadowOffset
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        z: 1
                        x: 0
                        y: variantMouse.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: variantCard.isCurrent
                            ? Tokens.surfaceAccentWarm
                            : (variantMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2)
                        border.width: Tokens.outlineWidth
                        border.color: variantCard.isCurrent || variantMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Constants.sizeSm + 2
                            anchors.rightMargin: Constants.sizeSm + 2
                            spacing: Constants.sizeSm

                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: variantCard.isCurrent ? Tokens.accent : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: variantCard.isCurrent ? Tokens.outlineContrast : Tokens.outlineSubtle

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: variantCard.modelData.icon
                                    crisp: true
                                    iconSize: 14
                                    flat: true
                                    iconColor: variantCard.isCurrent ? Tokens.surface0 : Tokens.textMuted
                                }
                            }

                            ThemedText {
                                text: variantCard.modelData.label
                                customSize: Constants.sizeSm
                                font.weight: Font.Bold
                                color: variantCard.isCurrent ? Tokens.accent : Tokens.textPrimary
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Row {
                                spacing: 5
                                Layout.alignment: Qt.AlignVCenter

                                Repeater {
                                    model: variantCard.modelData.data ? [variantCard.modelData.data.bg, variantCard.modelData.data.fg, variantCard.modelData.data.accent, variantCard.modelData.data.accentComplementary] : []

                                    delegate: Rectangle {
                                        required property string modelData

                                        width: 18
                                        height: 18
                                        radius: 5
                                        color: modelData
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineContrast
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: variantMouse

                        z: 2
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: studio.applyWallpaperVariant(variantCard.modelData.isDarkVariant)
                    }
                }
            }
        }
    }

    AppGroup {
        Layout.columnSpan: paletteGrid.columns
        title: "Wallpaper Palette"
        icon: "pixel-picture"
        summary: (studio.schemeTypeNames[SettingsService.matugenSchemeType] || "Auto") + " · " + studio.contrastName(SettingsService.matugenContrast) + " · " + studio.surfaceTintName(SettingsService.darkSurfaceTint) + " tint"
        collapsible: false
        columns: paletteGrid.columns
        showDividers: false

        SettingToggle {
            label: "Dynamic Colors"
            description: "Regenerate the palette when the wallpaper changes."
            checked: Theme.generateFromWallpaper
            onToggled: (checked) => {
                Theme.generateFromWallpaper = checked;
                Theme.saveScheme();
                if (checked && WallpaperManager.currentImagePath !== "")
                    Theme.generateTheme(WallpaperManager.currentImagePath);
            }
        }

        ThemedSelect {
            label: "Material You Scheme Style"
            description: "Changes how colors are derived across Quickshell, Hyprland, terminals, GTK/Qt, and apps."
            model: studio.schemeTypeChoices
            textMap: studio.schemeTypeNames
            currentIndex: studio.schemeTypeIndex(SettingsService.matugenSchemeType)
            defaultIndex: 0
            onActivated: (index) => {
                const chosen = studio.schemeTypeChoices[index] || "auto";
                SettingsService.matugenSchemeType = chosen;
                studio.statusText = "Switched scheme style to " + (studio.schemeTypeNames[chosen] || chosen) + ".";
                studio.scheduleSchemeReapply();
            }
        }

        SettingSegmented {
            Layout.columnSpan: paletteGrid.columns
            label: "Palette Contrast"
            description: "Adjust tonal contrast across Quickshell and all themed apps."
            model: studio.contrastOptions
            currentValue: studio.snappedContrast(SettingsService.matugenContrast)
            defaultValue: 0.0
            onActivated: (value) => {
                SettingsService.matugenContrast = Number(value);
                studio.statusText = "Updated palette contrast to " + Number(value).toFixed(1) + ".";
                studio.scheduleSchemeReapply();
            }
        }

        SettingSegmented {
            Layout.columnSpan: paletteGrid.columns
            label: "Dark Surface Tint"
            description: "Lift dark surfaces off pure black with a subtle primary tint. Leaves light mode untouched."
            model: studio.surfaceTintOptions
            currentValue: studio.snappedSurfaceTint(SettingsService.darkSurfaceTint)
            defaultValue: 1.0
            onActivated: (value) => {
                SettingsService.darkSurfaceTint = Number(value);
                studio.statusText = "Updated dark surface tint to " + studio.surfaceTintName(value) + ".";
                studio.scheduleSchemeReapply();
            }
        }
    }
}
