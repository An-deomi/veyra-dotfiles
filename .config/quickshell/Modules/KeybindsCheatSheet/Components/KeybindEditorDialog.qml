import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components

Dialog {
    id: root

    required property var keybindsRoot

    // "new" | "edit-custom" | "edit-builtin"
    property string mode: "new"
    property string editingId: ""
    property string defaultCombo: ""
    property string canonicalDefault: ""
    property string builtinDesc: ""
    property string defaultCommand: ""
    property bool builtinEnabled: true
    property bool builtinModified: false
    property bool recording: false
    property string errorMessage: ""

    readonly property var previewElements: {
        const raw = comboField.text.trim();
        if (raw === "")
            return [];
        const modLabels = { "SUPER": "Super", "META": "Super", "WIN": "Super", "MOD": "Super", "CTRL": "Ctrl", "CONTROL": "Ctrl", "ALT": "Alt", "SHIFT": "Shift" };
        const keyLabels = {
            "return": "Enter", "enter": "Enter", "space": "Space", "tab": "Tab",
            "left": "←", "right": "→", "up": "↑", "down": "↓",
            "backspace": "Backspace", "escape": "Esc", "esc": "Esc", "delete": "Del",
            "minus": "-", "equal": "=", "comma": ",", "period": "."
        };
        const parts = raw.split("+").map((p) => p.trim()).filter((p) => p !== "");
        const els = [];
        for (let i = 0; i < parts.length; i++) {
            const p = parts[i];
            let label = p;
            if (i < parts.length - 1) {
                label = modLabels[p.toUpperCase()] || p;
            } else {
                const lower = p.toLowerCase();
                label = keyLabels[lower] || (p.length === 1 ? p.toUpperCase() : p);
            }
            els.push({ text: label, isKey: true });
            if (i < parts.length - 1)
                els.push({ text: "+", isKey: false });
        }
        return els;
    }

    readonly property var liveConflict: {
        if (!root.visible || !root.keybindsRoot)
            return null;
        if (root.mode === "edit-builtin" && !root.builtinEnabled)
            return null;
        const combo = comboField.text.trim();
        if (combo === "")
            return null;
        return root.keybindsRoot.comboConflict(
            combo,
            root.mode === "edit-custom" ? root.editingId : "",
            root.mode === "edit-builtin" ? root.canonicalDefault : ""
        );
    }

    readonly property bool isKeybindsToggleSelf: root.mode === "edit-builtin" && root.builtinDesc === "Toggle Keybinds Manager" && !root.builtinEnabled

    signal saveCustomRequested(var shortcutData)
    signal saveBuiltinRequested(var overrideData)
    signal resetBuiltinRequested(string defaultCombo)
    signal deleteCustomRequested(var shortcutData)

    function qtKeyToHyprName(event) {
        const key = event.key;
        // Ignore bare modifiers
        if (key === Qt.Key_Shift || key === Qt.Key_Control || key === Qt.Key_Meta
                || key === Qt.Key_Alt || key === Qt.Key_AltGr
                || key === Qt.Key_Super_L || key === Qt.Key_Super_R
                || key === Qt.Key_Hyper_L || key === Qt.Key_Hyper_R)
            return "";

        if (key >= Qt.Key_A && key <= Qt.Key_Z)
            return String.fromCharCode(65 + (key - Qt.Key_A));
        if (key >= Qt.Key_0 && key <= Qt.Key_9)
            return String.fromCharCode(48 + (key - Qt.Key_0));
        if (key >= Qt.Key_F1 && key <= Qt.Key_F12)
            return "F" + (1 + key - Qt.Key_F1);

        switch (key) {
        case Qt.Key_Return:
        case Qt.Key_Enter:
            return "Return";
        case Qt.Key_Space:
            return "Space";
        case Qt.Key_Tab:
        case Qt.Key_Backtab:
            return "Tab";
        case Qt.Key_Backspace:
            return "BackSpace";
        case Qt.Key_Delete:
            return "Delete";
        case Qt.Key_Insert:
            return "Insert";
        case Qt.Key_Home:
            return "Home";
        case Qt.Key_End:
            return "End";
        case Qt.Key_PageUp:
            return "Page_Up";
        case Qt.Key_PageDown:
            return "Page_Down";
        case Qt.Key_Left:
            return "Left";
        case Qt.Key_Right:
            return "Right";
        case Qt.Key_Up:
            return "Up";
        case Qt.Key_Down:
            return "Down";
        case Qt.Key_Print:
            return "Print";
        case Qt.Key_Pause:
            return "Pause";
        case Qt.Key_Menu:
            return "Menu";
        case Qt.Key_Escape:
            return "Escape";
        case Qt.Key_Minus:
        case Qt.Key_Underscore:
            return "Minus";
        case Qt.Key_Equal:
        case Qt.Key_Plus:
            return "Equal";
        case Qt.Key_Comma:
        case Qt.Key_Less:
            return "comma";
        case Qt.Key_Period:
        case Qt.Key_Greater:
            return "period";
        case Qt.Key_Slash:
        case Qt.Key_Question:
            return "slash";
        case Qt.Key_Backslash:
        case Qt.Key_Bar:
            return "backslash";
        case Qt.Key_Semicolon:
        case Qt.Key_Colon:
            return "semicolon";
        case Qt.Key_Apostrophe:
        case Qt.Key_QuoteDbl:
            return "apostrophe";
        case Qt.Key_BracketLeft:
        case Qt.Key_BraceLeft:
            return "bracketleft";
        case Qt.Key_BracketRight:
        case Qt.Key_BraceRight:
            return "bracketright";
        case Qt.Key_QuoteLeft:
        case Qt.Key_AsciiTilde:
            return "grave";
        case Qt.Key_VolumeUp:
            return "XF86AudioRaiseVolume";
        case Qt.Key_VolumeDown:
            return "XF86AudioLowerVolume";
        case Qt.Key_VolumeMute:
            return "XF86AudioMute";
        case Qt.Key_MicMute:
            return "XF86AudioMicMute";
        case Qt.Key_MonBrightnessUp:
            return "XF86MonBrightnessUp";
        case Qt.Key_MonBrightnessDown:
            return "XF86MonBrightnessDown";
        case Qt.Key_MediaPlay:
        case Qt.Key_MediaTogglePlayPause:
            return "XF86AudioPlay";
        case Qt.Key_MediaPause:
            return "XF86AudioPause";
        case Qt.Key_MediaNext:
            return "XF86AudioNext";
        case Qt.Key_MediaPrevious:
            return "XF86AudioPrev";
        case Qt.Key_MediaStop:
            return "XF86AudioStop";
        case Qt.Key_Calculator:
            return "XF86Calculator";
        }
        return "";
    }

    function openNew(defaultCategory) {
        mode = "new";
        editingId = "";
        defaultCombo = "";
        canonicalDefault = "";
        builtinDesc = "";
        defaultCommand = "";
        builtinEnabled = true;
        builtinModified = false;
        recording = false;
        errorMessage = "";
        nameField.text = "";
        comboField.text = "SUPER + SHIFT + K";
        commandField.text = "";
        const idx = categoryBox.model.indexOf(defaultCategory || "My Shortcuts");
        categoryBox.currentIndex = idx >= 0 ? idx : 5;
        open();
        nameField.textField.forceActiveFocus();
    }

    function openForEdit(data) {
        if (!data)
            return;
        recording = false;
        errorMessage = "";
        if (data.custom) {
            mode = "edit-custom";
            editingId = data.id || "";
            defaultCombo = "";
            canonicalDefault = "";
            builtinDesc = "";
            defaultCommand = "";
            builtinEnabled = true;
            builtinModified = false;
            nameField.text = data.desc || "";
            comboField.text = data.rawCombo || "";
            commandField.text = data.command || "";
            const idx = categoryBox.model.indexOf(data.category || "My Shortcuts");
            categoryBox.currentIndex = idx >= 0 ? idx : 5;
            open();
            nameField.textField.forceActiveFocus();
        } else {
            mode = "edit-builtin";
            editingId = "";
            defaultCombo = data.defaultCombo || data.rawCombo || "";
            canonicalDefault = data.canonicalDefault || "";
            builtinDesc = data.desc || "";
            defaultCommand = data.defaultCommand || "";
            builtinEnabled = !data.disabled;
            builtinModified = Boolean(data.modified);
            nameField.text = data.desc || "";
            comboField.text = data.rawCombo || data.defaultCombo || "";
            commandField.text = data.customCommand || "";
            open();
            recorderBox.forceActiveFocus();
        }
    }

    modal: true
    anchors.centerIn: Overlay.overlay
    width: Math.min(540, parent ? parent.width - 40 : 540)
    padding: Constants.sizeLg
    standardButtons: Dialog.NoButton
    onVisibleChanged: {
        if (!visible)
            recording = false;
    }

    header: Item {}

    background: Rectangle {
        color: Theme.opaqueBg
        radius: Chrome.radiusLg
        border.width: Chrome.borderWidth
        border.color: Chrome.borderColor
    }

    contentItem: ColumnLayout {
        spacing: Constants.sizeMd

        // Modal title bar
        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            Rectangle {
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                radius: Chrome.radiusSm
                color: Chrome.accentTint
                border.width: Chrome.borderWidth
                border.color: Chrome.accentTintStrong

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "keyboard"
                    iconSize: 16
                    flat: true
                    iconColor: Theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                ThemedText {
                    text: root.mode === "new"
                        ? "Add Custom Shortcut"
                        : (root.mode === "edit-custom" ? "Edit Custom Shortcut" : "Adjust Built-in Shortcut")
                    customSize: Constants.sizeLg
                    font.weight: Font.Bold
                    color: Theme.fg
                    Layout.fillWidth: true
                }

                ThemedText {
                    text: root.mode === "edit-builtin"
                        ? "Rebind keys, override command, disable, or reset to default"
                        : "Create a shortcut that runs a shell command or Hyprland IPC"
                    customSize: Constants.sizeXs + 1
                    color: Theme.muted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            SvgIconButton {
                icon: "x"
                iconSize: 14
                padding: Constants.size2Xs
                flat: true
                iconColor: Theme.muted
                hoverColor: Theme.fg
                onClicked: root.reject()
            }
        }

        Divider {}

        // Built-in summary plate
        Rectangle {
            visible: root.mode === "edit-builtin"
            Layout.fillWidth: true
            implicitHeight: builtinInfoCol.implicitHeight + Constants.sizeSm * 2
            radius: Chrome.radiusMd
            color: Theme.bgSecondary
            border.width: Chrome.borderWidth
            border.color: Chrome.borderColor

            ColumnLayout {
                id: builtinInfoCol
                anchors.fill: parent
                anchors.margins: Constants.sizeSm
                spacing: 2

                ThemedText {
                    Layout.fillWidth: true
                    text: root.builtinDesc
                    customSize: Constants.sizeMd
                    font.weight: Font.DemiBold
                    color: Theme.fg
                    elide: Text.ElideRight
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: "Default: " + root.defaultCombo + (root.defaultCommand !== "" ? "  ·  " + root.defaultCommand : "")
                    customSize: Constants.sizeXs
                    color: Theme.muted
                    elide: Text.ElideRight
                }
            }
        }

        // Custom shortcut name + category
        VeyraTextField {
            id: nameField
            Layout.fillWidth: true
            visible: root.mode !== "edit-builtin"
            label: "Shortcut name"
            placeholderText: "Open browser"
            customSize: Constants.sizeSm
            showSubmitHint: false
        }

        ThemedSelect {
            id: categoryBox
            visible: root.mode !== "edit-builtin"
            Layout.fillWidth: true
            label: "Category"
            comboWidth: 220
            model: ["Applications", "Windows", "Workspaces", "System", "Quickshell", "My Shortcuts"]
            currentIndex: 5
            onActivated: (idx) => {
                categoryBox.currentIndex = idx;
            }
        }

        // Press-to-record keybind picker
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeXs

            ThemedText {
                text: "Key combination"
                customSize: Constants.sizeSm
                font.weight: Font.DemiBold
                color: Theme.fg
            }

            FocusScope {
                id: recorderBox

                Layout.fillWidth: true
                implicitHeight: 68
                activeFocusOnTab: true

                Keys.onPressed: (event) => {
                    if (!root.recording)
                        return;

                    const mods = [];
                    if (event.modifiers & Qt.MetaModifier)
                        mods.push("SUPER");
                    if (event.modifiers & Qt.ControlModifier)
                        mods.push("CTRL");
                    if (event.modifiers & Qt.AltModifier)
                        mods.push("ALT");
                    if ((event.modifiers & Qt.ShiftModifier) || event.key === Qt.Key_Backtab)
                        mods.push("SHIFT");

                    if (event.key === Qt.Key_Escape && mods.length === 0) {
                        root.recording = false;
                        event.accepted = true;
                        return;
                    }

                    const keyName = root.qtKeyToHyprName(event);
                    if (keyName !== "") {
                        comboField.text = mods.length > 0 ? (mods.join(" + ") + " + " + keyName) : keyName;
                        root.recording = false;
                        event.accepted = true;
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Chrome.radiusMd
                    color: root.recording ? Chrome.accentTint : Theme.bgTertiary
                    border.width: root.recording ? Chrome.focusRingWidth : Chrome.borderWidth
                    border.color: root.recording ? Chrome.focusRingColor : (recHover.hovered ? Chrome.accentTintStrong : Chrome.borderColor)

                    Behavior on color { ColorAnimation { duration: Constants.animFast } }
                    Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                    HoverHandler { id: recHover }
                    TapHandler {
                        onTapped: {
                            root.recording = !root.recording;
                            if (root.recording)
                                recorderBox.forceActiveFocus();
                        }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Constants.sizeMd
                        anchors.rightMargin: Constants.sizeSm + 2
                        spacing: Constants.sizeSm

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ThemedText {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.right: parent.right
                                visible: root.recording || root.previewElements.length === 0
                                text: root.recording
                                    ? "Press shortcut keys… (Esc to cancel)"
                                    : "Click Record and press keys"
                                customSize: Constants.sizeSm
                                font.weight: root.recording ? Font.DemiBold : Font.Normal
                                color: root.recording ? Theme.accent : Theme.muted
                                elide: Text.ElideRight
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !root.recording && root.previewElements.length > 0
                                spacing: 5

                                Repeater {
                                    model: root.previewElements

                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool isSuper: modelData.isKey && modelData.text.toLowerCase() === "super"

                                        width: modelData.isKey ? recCap.width : recSep.implicitWidth
                                        height: 26

                                        Rectangle {
                                            id: recCap
                                            visible: modelData.isKey
                                            width: Math.max(recCapTxt.implicitWidth + Constants.sizeMd, Constants.size2Xl + 2)
                                            height: 26
                                            radius: Chrome.radiusSm
                                            color: isSuper ? Chrome.accentTint : Theme.bgSecondary
                                            border.width: Chrome.borderWidth
                                            border.color: isSuper ? Chrome.accentTintStrong : Chrome.borderColor

                                            ThemedText {
                                                id: recCapTxt
                                                anchors.centerIn: parent
                                                text: modelData.isKey ? modelData.text : ""
                                                customSize: Constants.sizeXs + 1
                                                font.bold: true
                                                color: isSuper ? Theme.accent : Theme.fg
                                            }
                                        }

                                        ThemedText {
                                            id: recSep
                                            visible: !modelData.isKey
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: !modelData.isKey ? modelData.text : ""
                                            customSize: Constants.sizeXs + 1
                                            font.bold: true
                                            color: Theme.muted
                                        }
                                    }
                                }
                            }
                        }

                        VeyraButton {
                            implicitHeight: 32
                            variant: root.recording ? "primary" : "secondary"
                            text: root.recording ? "Stop" : "Record"
                            onClicked: {
                                root.recording = !root.recording;
                                if (root.recording)
                                    recorderBox.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            VeyraTextField {
                id: comboField
                Layout.fillWidth: true
                placeholderText: "SUPER + SHIFT + B"
                customSize: Constants.sizeSm
                showSubmitHint: false
            }

            ThemedText {
                Layout.fillWidth: true
                text: "Click Record and press keys, or edit manually below if Hyprland intercepts an existing shortcut."
                color: Theme.muted
                customSize: Constants.sizeXs
                wrapMode: Text.WordWrap
            }
        }

        // Command input (required for custom, optional override for built-in)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeXs

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraTextField {
                    id: commandField
                    Layout.fillWidth: true
                    label: root.mode === "edit-builtin" ? "Command override (optional)" : "Command"
                    placeholderText: root.mode === "edit-builtin"
                        ? (root.defaultCommand !== "" ? root.defaultCommand : "Keep built-in Hyprland action (or enter a command)")
                        : "kitty, zen-browser, or hyprctl dispatch ..."
                    customSize: Constants.sizeSm
                    showSubmitHint: false
                }

                VeyraButton {
                    visible: root.mode === "edit-builtin" && commandField.text.trim() !== ""
                    Layout.alignment: Qt.AlignBottom
                    implicitHeight: 38
                    text: "Clear"
                    onClicked: commandField.text = ""
                }
            }
        }

        // Built-in enable / disable toggle
        SettingToggle {
            visible: root.mode === "edit-builtin"
            label: "Shortcut Enabled"
            description: "Turn off to suppress this built-in shortcut without removing it from defaults."
            checked: root.builtinEnabled
            onToggled: (val) => root.builtinEnabled = val
        }

        // Self-lockout warning when disabling Toggle Keybinds Manager
        Rectangle {
            visible: root.isKeybindsToggleSelf
            Layout.fillWidth: true
            implicitHeight: warnSelfText.implicitHeight + Constants.sizeSm * 2
            radius: Chrome.radiusMd
            color: Chrome.attentionTint
            border.width: Chrome.borderWidth
            border.color: Chrome.attention

            ThemedText {
                id: warnSelfText
                anchors.fill: parent
                anchors.margins: Constants.sizeSm
                text: "Note: Disabling Toggle Keybinds Manager disables its Super + K shortcut. You can still reopen it via IPC (`qs ipc call widgets toggle veyra_keybinds`)."
                color: Chrome.attention
                customSize: Constants.sizeXs
                wrapMode: Text.WordWrap
            }
        }

        // Live conflict or backend error banner
        Rectangle {
            visible: Boolean(root.liveConflict) || root.errorMessage !== ""
            Layout.fillWidth: true
            implicitHeight: conflictText.implicitHeight + Constants.sizeSm * 2
            radius: Chrome.radiusMd
            color: Chrome.attentionTint
            border.width: Chrome.borderWidth
            border.color: Chrome.attention

            ThemedText {
                id: conflictText
                anchors.fill: parent
                anchors.margins: Constants.sizeSm
                text: root.errorMessage !== ""
                    ? root.errorMessage
                    : (root.liveConflict
                        ? ("Already assigned to: " + (root.liveConflict.desc || "another shortcut")
                            + " (" + (root.liveConflict.category || "General") + ")")
                        : "")
                color: Chrome.attention
                customSize: Constants.sizeXs + 1
                font.weight: Font.DemiBold
                wrapMode: Text.WordWrap
            }
        }

        // Footer action row
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Constants.sizeXs
            spacing: Constants.sizeSm

            VeyraButton {
                visible: root.mode === "edit-builtin" && root.builtinModified
                text: "Reset to Default"
                onClicked: root.resetBuiltinRequested(root.defaultCombo)
            }

            VeyraButton {
                visible: root.mode === "edit-custom"
                text: "Delete"
                onClicked: {
                    root.reject();
                    root.deleteCustomRequested({ "id": root.editingId, "desc": nameField.text.trim(), "custom": true });
                }
            }

            Item { Layout.fillWidth: true }

            VeyraButton {
                text: "Cancel"
                onClicked: root.reject()
            }

            VeyraButton {
                text: root.mode === "new" ? "Add Shortcut" : "Save Changes"
                variant: "primary"
                enabled: {
                    if (root.liveConflict)
                        return false;
                    if (root.mode === "edit-builtin")
                        return comboField.text.trim() !== "";
                    return nameField.text.trim() !== ""
                        && comboField.text.trim() !== ""
                        && commandField.text.trim() !== "";
                }
                onClicked: {
                    root.errorMessage = "";
                    if (root.mode === "edit-builtin") {
                        const cmd = commandField.text.trim();
                        root.saveBuiltinRequested({
                            "defaultCombo": root.defaultCombo,
                            "combo": comboField.text.trim(),
                            "command": cmd,
                            "clearCommand": cmd === "",
                            "disabled": !root.builtinEnabled
                        });
                    } else {
                        root.saveCustomRequested({
                            "id": root.editingId,
                            "name": nameField.text.trim(),
                            "combo": comboField.text.trim(),
                            "category": categoryBox.model[categoryBox.currentIndex] || "My Shortcuts",
                            "command": commandField.text.trim()
                        });
                    }
                }
            }
        }
    }
}
