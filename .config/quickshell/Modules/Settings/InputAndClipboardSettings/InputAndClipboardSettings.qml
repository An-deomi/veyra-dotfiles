import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Keyboard & Clipboard"
    pageDescription: "Manage keyboard layouts and adjust clipboard history behavior."
    pageIcon: "pixel-keyboard"
    SettingsBentoGrid {
        id: inputGrid

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Keyboard Layouts"
            icon: "pixel-keyboard"
            showDividers: false

            Repeater {
                model: SettingsService.enabledKbLayouts

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    SettingRowTemplate {
                        label: {
                            let nameMap = {
                                "us": "English (US)",
                                "ara": "Arabic",
                                "latam": "Spanish (LatAm)",
                                "es": "Spanish (ES)",
                                "fr": "French",
                                "de": "German",
                                "it": "Italian",
                                "pt": "Portuguese",
                                "ru": "Russian"
                            };
                            return nameMap[modelData] || modelData;
                        }
                        description: index === 0 ? "Primary Layout" : "Secondary Layout"

                        SvgIconButton {
                            icon: "pixel-trash"
                            visible: SettingsService.enabledKbLayouts.length > 1
                            onClicked: {
                                let layouts = [...SettingsService.enabledKbLayouts];
                                let idx = layouts.indexOf(modelData);
                                if (idx !== -1) {
                                    layouts.splice(idx, 1);
                                    SettingsService.enabledKbLayouts = layouts;
                                }
                            }
                        }
                    }

                    Divider {
                        Layout.fillWidth: true
                        visible: true
                    }
                }
            }

            ThemedSelect {
                label: "Add Layout"
                description: "Select a language to add"
                searchable: true
                model: [
                    "None",
                    "English (US)",
                    "Arabic",
                    "Spanish (LatAm)",
                    "Spanish (ES)",
                    "French",
                    "German",
                    "Italian",
                    "Portuguese",
                    "Russian"
                ]
                currentIndex: 0
                onActivated: (index) => {
                    if (index === 0) return;

                    let codeMap = [
                        "", "us", "ara", "latam", "es", "fr", "de", "it", "pt", "ru"
                    ];
                    let code = codeMap[index];
                    if (SettingsService.enabledKbLayouts.indexOf(code) === -1) {
                        let layouts = [...SettingsService.enabledKbLayouts];
                        layouts.push(code);
                        SettingsService.enabledKbLayouts = layouts;
                    }

                    // Reset the select back to "None"
                    currentIndex = Qt.binding(() => 0);
                }
            }

            ThemedSelect {
                label: "Layout Switch Shortcut"
                description: "Key combination to cycle between active keyboard layouts"
                model: ["Alt + Shift", "Super + Space", "Caps Lock", "Ctrl + Shift", "None"]
                currentIndex: {
                    const vals = ["grp:alt_shift_toggle", "grp:win_space_toggle", "grp:caps_toggle", "grp:ctrl_shift_toggle", ""];
                    const idx = vals.indexOf(SettingsService.kbToggleShortcut);
                    return idx >= 0 ? idx : 0;
                }
                comboWidth: 190
                onActivated: (index) => {
                    const vals = ["grp:alt_shift_toggle", "grp:win_space_toggle", "grp:caps_toggle", "grp:ctrl_shift_toggle", ""];
                    SettingsService.kbToggleShortcut = vals[index] !== undefined ? vals[index] : "grp:alt_shift_toggle";
                }
            }

            ThemedSelect {
                label: "Caps Lock Behavior"
                description: "Optionally remap Caps Lock for faster Vim/terminal or gaming ergonomics"
                model: ["Normal Caps Lock", "Act as Escape", "Act as Ctrl", "Swap Caps Lock & Escape"]
                currentIndex: {
                    const vals = ["", "caps:escape", "caps:ctrl_modifier", "caps:swapescape"];
                    const idx = vals.indexOf(SettingsService.kbCapsBehavior);
                    return idx >= 0 ? idx : 0;
                }
                comboWidth: 210
                onActivated: (index) => {
                    const vals = ["", "caps:escape", "caps:ctrl_modifier", "caps:swapescape"];
                    SettingsService.kbCapsBehavior = vals[index] || "";
                }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Typing Feel & NumLock"
            icon: "pixel-sliders"

            SettingSpinBox {
                label: "Key Repeat Rate"
                description: "Characters per second when holding a key down"
                from: 15
                to: 100
                stepSize: 5
                value: SettingsService.kbRepeatRate
                defaultValue: 40
                suffix: "/s"
                onMoved: (val) => SettingsService.kbRepeatRate = Math.round(val)
            }

            SettingSpinBox {
                label: "Key Repeat Delay"
                description: "Milliseconds before a held key starts repeating"
                from: 150
                to: 1000
                stepSize: 25
                value: SettingsService.kbRepeatDelay
                defaultValue: 400
                suffix: "ms"
                onMoved: (val) => SettingsService.kbRepeatDelay = Math.round(val)
            }

            SettingToggle {
                label: "NumLock On at Login"
                description: "Automatically enable NumLock when Hyprland starts"
                onToggled: (val) => SettingsService.kbNumlockByDefault = val
                Binding on checked { value: SettingsService.kbNumlockByDefault }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Clipboard"
            icon: "pixel-copy"

            ThemedSelect {
                label: "Clipboard Max History Items"
                description: "Limit number of clipboard entries displayed"
                model: ["25 items", "50 items", "100 items", "200 items", "500 items"]
                currentIndex: {
                    let items = SettingsService.clipboardMaxItems;
                    if (items === 25)
                        return 0;

                    if (items === 50)
                        return 1;

                    if (items === 100)
                        return 2;

                    if (items === 200)
                        return 3;

                    if (items === 500)
                        return 4;

                    return 1;
                }
                onActivated: (index) => {
                    let vals = [25, 50, 100, 200, 500];
                    SettingsService.clipboardMaxItems = vals[index];
                }
            }
        }
    }

}
