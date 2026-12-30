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
    id: riceGrid

    required property var studio

    subTabKey: "rice"
    visible: studio.activeSubTab === "rice"

    AppGroup {
        Layout.columnSpan: riceGrid.columns
        title: "Rice Profiles"
        icon: "pixel-layers"
        summary: studio.riceProfiles.length + " profiles"
        collapsible: false
        showDividers: false

        ThemedText {
            Layout.fillWidth: true
            text: "Switch your bar layout, borders, gaps, blur, opacity, terminal alpha, and scheme style together in one click."
            customSize: Constants.sizeXs + 1
            color: Tokens.textMuted
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            VeyraTextField {
                id: riceProfileNameField

                Layout.fillWidth: true
                placeholderText: "Name current rice setup…"
                showSubmitHint: false
                Component.onCompleted: text = studio.riceProfileName
                onTextChanged: {
                    if (studio.riceProfileName !== text)
                        studio.riceProfileName = text;
                }

                Connections {
                    target: root
                    function onRiceProfileNameChanged() {
                        if (riceProfileNameField.text !== studio.riceProfileName)
                            riceProfileNameField.text = studio.riceProfileName;
                    }
                }
            }

            VeyraButton {
                variant: "primary"
                text: "Save Profile"
                enabled: studio.riceProfileName.trim() !== "" && !studio.riceProfileActionRunning
                onClicked: studio.saveRiceProfile()
            }
        }

        SettingsBentoGrid {
            Layout.fillWidth: true
            visible: studio.riceProfiles.length > 0

            Repeater {
                model: studio.riceProfiles

                delegate: Card {
                    required property var modelData

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: riceCardCol.implicitHeight + Constants.sizeMd * 2 + Tokens.buttonShadowOffset
                    contentPadding: Constants.sizeMd
                    cardRadius: Tokens.radiusMd
                    shadowOffset: Tokens.buttonShadowOffset
                    backgroundColor: Tokens.surface2
                    borderColor: modelData.builtin ? Tokens.outlineStrong : Tokens.outlineSubtle

                    ColumnLayout {
                        id: riceCardCol

                        anchors.fill: parent
                        spacing: Constants.sizeSm

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Constants.sizeXs

                            ThemedText {
                                Layout.fillWidth: true
                                text: modelData.name
                                customSize: Constants.sizeSm
                                font.family: Tokens.displayFontFamily
                                font.weight: Font.Bold
                                color: Tokens.textPrimary
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                implicitWidth: riceTypeLbl.implicitWidth + Constants.sizeSm * 2
                                implicitHeight: 18
                                radius: Tokens.radiusSm
                                color: modelData.builtin ? Tokens.surfaceAccentWarm : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: modelData.builtin ? Tokens.outlineActive : Tokens.outlineSubtle

                                ThemedText {
                                    id: riceTypeLbl

                                    anchors.centerIn: parent
                                    text: modelData.builtin ? "Built-in" : "Custom"
                                    customSize: Constants.sizeXs
                                    font.family: Tokens.displayFontFamily
                                    font.weight: Font.Bold
                                    color: modelData.builtin ? Tokens.accent : Tokens.textMuted
                                }
                            }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: modelData.summary || ""
                            customSize: Constants.sizeXs
                            color: Tokens.textMuted
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Constants.sizeXs

                            Item { Layout.fillWidth: true }

                            VeyraButton {
                                variant: "primary"
                                implicitHeight: 32
                                text: "Apply"
                                onClicked: studio.applyRiceProfile(modelData)
                            }

                            VeyraButton {
                                variant: "danger"
                                implicitHeight: 32
                                visible: !modelData.builtin
                                text: "Delete"
                                onClicked: {
                                    studio.confirmDeleteRiceProfile(modelData.id, modelData.name);
                                }
                            }
                        }
                    }
                }
            }
        }

        ThemedText {
            text: studio.riceProfileStatus
            visible: text !== ""
            customSize: Constants.sizeXs + 1
            color: Tokens.accent
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }

    AppGroup {
        Layout.columnSpan: riceGrid.columns
        title: "Companion Pill & Floating Overlay"
        icon: "pixel-sparkles"
        summary: (SettingsService.companionType === "off"
            ? "Off"
            : (SettingsService.companionType === "kuro" ? "Kuro" : "Shiero")
              + " · " + (SettingsService.companionMode === "floating" ? "Floating" : "Island")
              + " · " + SettingsService.companionScale + "x")
        collapsible: false

        SettingSegmented {
            label: "Companion"
            description: "Choose Pixel Shiero (ginger tabby), Pixel Kuro (midnight tuxedo cat), or turn off."
            model: [
                { "text": "Shiero", "value": "shiero" },
                { "text": "Kuro", "value": "kuro" },
                { "text": "Off", "value": "off" }
            ]
            currentValue: SettingsService.companionType
            defaultValue: "shiero"
            onActivated: (value) => SettingsService.companionType = value
        }

        ThemedText {
            Layout.fillWidth: true
            visible: SettingsService.companionType !== "off"
            text: "Tip: Click to chat · Double-click to pet · Middle-click for yarn · Scroll for a fish treat · Right-click to nap or open menu."
            customSize: Constants.sizeXs + 1
            color: Tokens.textMuted
            wrapMode: Text.WordWrap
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

    AppGroup {
        Layout.columnSpan: riceGrid.columns
        title: "Pixel Art & Indie Extras"
        icon: "pixel-sparkles"
        summary: (SettingsService.pixelModeEnabled ? "Pixel UI on" : "Standard UI")
        collapsible: false

        SettingToggle {
            label: "Boss Arena Transition (SUPER + G)"
            description: "Play a retro chime and show a crisp HUD banner on entering Gaming mode, plus survival duration on exit."
            checked: SettingsService.bossArenaBannerEnabled
            defaultValue: true
            onToggled: (checked) => SettingsService.bossArenaBannerEnabled = checked
        }

        SettingSpinBox {
            label: "Boss Arena Banner Duration"
            description: "How long the 'ENTERING ARENA' HUD banner stays on screen after pressing SUPER + G."
            from: 0.5
            to: 10.0
            stepSize: 0.5
            decimals: 1
            value: SettingsService.bossArenaBannerDuration
            defaultValue: 2.0
            suffix: "s"
            enabled: SettingsService.bossArenaBannerEnabled
            onMoved: (val) => {
                SettingsService.bossArenaBannerDuration = Math.max(0.5, Math.min(10.0, Math.round(val * 10) / 10));
            }
        }

        SettingToggle {
            label: "Launcher Pixel Clerk (SUPER + Space)"
            description: "Add a reactive 24x24 pixel shopkeeper to the App Launcher header that responds to =math, >cmd, :emoji, and idle browsing."
            checked: SettingsService.launcherNpcEnabled
            defaultValue: true
            onToggled: (checked) => SettingsService.launcherNpcEnabled = checked
        }

        SettingToggle {
            label: "Veyra Pixel UI Mode"
            description: "Switch Veyra to crisp 0px corners, stepped 9-slice accent borders, RPG segmented progress bars, and pixel display headers."
            checked: SettingsService.pixelModeEnabled
            defaultValue: false
            onToggled: (checked) => SettingsService.pixelModeEnabled = checked
        }

        SettingToggle {
            label: "Synced Lyrics Strip"
            description: "Fetch and display live synced lyrics (via LRCLIB) in the Music popup and above Desktop CAVA."
            checked: SettingsService.lyricsEnabled
            defaultValue: true
            onToggled: (checked) => SettingsService.lyricsEnabled = checked
        }

        SettingToggle {
            label: "Gaming Bar GPU Telemetry"
            description: "Show a compact GPU utilization and temperature pill in the Gaming workspace bar."
            checked: SettingsService.gamingBarTelemetryEnabled
            defaultValue: true
            onToggled: (checked) => SettingsService.gamingBarTelemetryEnabled = checked
        }

        SettingToggle {
            label: "Bar Keyboard Layout Badge"
            description: "Show a clickable EN / ع indicator on the bar when multiple keyboard layouts are enabled."
            checked: SettingsService.barKbLayoutBadgeEnabled
            defaultValue: true
            onToggled: (checked) => SettingsService.barKbLayoutBadgeEnabled = checked
        }

        SettingToggle {
            label: "Mute UI SFX in Game Mode"
            description: "Silence UI clicks and chimes while Game Mode is active (Boss Arena chimes still play)."
            checked: SettingsService.uiSoundsMuteInGame
            defaultValue: true
            onToggled: (checked) => SettingsService.uiSoundsMuteInGame = checked
        }

        SettingToggle {
            label: "Mute UI SFX During Media"
            description: "Silence UI clicks and chimes while music or video is actively playing."
            checked: SettingsService.uiSoundsMuteInMedia
            defaultValue: false
            onToggled: (checked) => SettingsService.uiSoundsMuteInMedia = checked
        }
    }
}
