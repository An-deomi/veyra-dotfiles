import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Utils

Item {
    id: root

    property bool noteLoading: false
    property bool copied: false
    property bool ownsInputFocus: false
    readonly property string notePath: XdgPaths.stateDir + "/quick_note.txt"
    property bool frameless: SettingsService.barIslandMode && !DisplayProfileService.gameModeActive

    function saveNote() {
        if (XdgPaths.safeTestMode || saveProc.running)
            return;

        saveProc.stdinEnabled = true;
        saveProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/write_text.py",
            root.notePath,
            "600"
        ];
        saveProc.running = true;
        saveProc.write(noteArea.text);
        saveProc.stdinEnabled = false;
    }

    function copyNote() {
        if (noteArea.text === "" || copyProc.running)
            return;

        SettingsService.playUiSound("ui-tick");
        copyProc.stdinEnabled = true;
        copyProc.command = ["wl-copy"];
        copyProc.running = true;
        copyProc.write(noteArea.text);
        copyProc.stdinEnabled = false;
        root.copied = true;
        copiedTimer.restart();
    }

    implicitWidth: root.frameless ? 384 : 404
    implicitHeight: noteCol.implicitHeight + (root.frameless ? 0 : (24 + Tokens.cardShadowOffset))

    Component.onDestruction: {
        if (root.ownsInputFocus) {
            root.ownsInputFocus = false;
            AppState.textInputActive = false;
        }
    }

    FileView {
        id: noteFile

        path: root.notePath
        printErrors: false
        onLoaded: {
            const loaded = text();
            if (loaded !== noteArea.text) {
                root.noteLoading = true;
                noteArea.text = loaded;
                root.noteLoading = false;
            }
        }
    }

    Timer {
        id: saveTimer

        interval: 350
        repeat: false
        onTriggered: root.saveNote()
    }

    Timer {
        id: copiedTimer

        interval: 1500
        repeat: false
        onTriggered: root.copied = false
    }

    Process {
        id: saveProc
    }

    Process {
        id: copyProc
    }

    // Hard-offset Neo-Cartoon shadow (zero shader/VRAM overhead)
    Rectangle {
        visible: !root.frameless
        x: 0
        y: Tokens.cardShadowOffset
        width: cardFrame.width
        height: cardFrame.height
        radius: cardFrame.radius
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: cardFrame

        anchors.fill: parent
        anchors.rightMargin: 0
        anchors.bottomMargin: root.frameless ? 0 : Tokens.cardShadowOffset
        radius: root.frameless ? 0 : Tokens.radiusLg
        color: root.frameless ? "transparent" : Tokens.surface0
        border.width: root.frameless ? 0 : Tokens.outlineWidth
        border.color: noteArea.activeFocus ? Tokens.outlineActive : Tokens.outlineSubtle

        Behavior on border.color {
            ColorAnimation { duration: Constants.animFast }
        }

        ColumnLayout {
            id: noteCol

            anchors.fill: parent
            anchors.margins: root.frameless ? 0 : 12
            spacing: 8

            // Journal Header Card
            Card {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: headerRow.implicitHeight + 16 + Tokens.cardShadowOffset
                backgroundColor: Tokens.surface1
                borderColor: noteArea.activeFocus ? Tokens.outlineActive : Tokens.outlineStrong
                cardRadius: Tokens.radiusMd
                contentPadding: 8
                shadowOffset: Tokens.cardShadowOffset

                RowLayout {
                    id: headerRow

                    anchors.fill: parent
                    spacing: 8

                    Rectangle {
                        Layout.preferredWidth: 30
                        Layout.preferredHeight: 30
                        Layout.alignment: Qt.AlignVCenter
                        radius: Tokens.radiusSm
                        color: Tokens.surface0
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "pixel-note"
                            crisp: true
                            iconSize: 15
                            iconColor: Tokens.accent
                            flat: true
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            ThemedText {
                                text: "FIELD JOURNAL"
                                customSize: 8
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: 0.8
                                color: Tokens.textMuted
                            }

                            Rectangle {
                                implicitWidth: stateTagText.implicitWidth + 8
                                implicitHeight: 14
                                radius: Tokens.radiusXs
                                color: (root.copied || saveTimer.running) ? Tokens.surfaceAccentWarm : Tokens.surface0
                                border.width: 1
                                border.color: (root.copied || saveTimer.running) ? Tokens.outlineActive : Tokens.outlineSubtle

                                ThemedText {
                                    id: stateTagText

                                    anchors.centerIn: parent
                                    text: root.copied ? "COPIED" : (saveTimer.running ? "EDIT" : "SAVED")
                                    customSize: 8
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    color: (root.copied || saveTimer.running) ? Tokens.accent : Tokens.textMuted
                                }
                            }

                            Rectangle {
                                implicitWidth: mdBadge.implicitWidth + 8
                                implicitHeight: 14
                                radius: Tokens.radiusXs
                                color: Tokens.surface0
                                border.width: 1
                                border.color: Tokens.outlineSubtle

                                ThemedText {
                                    id: mdBadge

                                    anchors.centerIn: parent
                                    text: ".md"
                                    customSize: 8
                                    font.bold: true
                                    color: Tokens.textMuted
                                }
                            }

                            Item { Layout.fillWidth: true }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: "Quick Note"
                            customSize: Constants.sizeSm
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.textPrimary
                            elide: Text.ElideRight
                        }
                    }

                    // Copy pill
                    Item {
                        visible: noteArea.text.length > 0
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: copyRow.implicitWidth + 12

                        Rectangle {
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: copyMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusSm
                            color: root.copied
                                ? Tokens.accent
                                : (copyMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0)
                            border.width: Tokens.outlineWidth
                            border.color: root.copied
                                ? Tokens.outlineContrast
                                : (copyMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                            Behavior on y {
                                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                            }

                            RowLayout {
                                id: copyRow

                                anchors.centerIn: parent
                                spacing: 4

                                SvgIcon {
                                    icon: root.copied ? "pixel-check" : "pixel-copy"
                                    crisp: true
                                    iconSize: 12
                                    flat: true
                                    iconColor: root.copied ? Tokens.surface0 : (copyMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
                                }

                                ThemedText {
                                    text: root.copied ? "Copied" : "Copy"
                                    customSize: 10
                                    font.bold: true
                                    color: root.copied ? Tokens.surface0 : Tokens.textPrimary
                                }
                            }
                        }

                        MouseArea {
                            id: copyMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.copyNote()
                        }
                    }

                    // Clear pill
                    Item {
                        visible: noteArea.text.length > 0
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: clearRow.implicitWidth + 12

                        Rectangle {
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: clearMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusSm
                            color: clearMouse.pressed
                                ? Tokens.surfaceDangerStrong
                                : (clearMouse.containsMouse ? Tokens.dangerTint : Tokens.surface0)
                            border.width: Tokens.outlineWidth
                            border.color: clearMouse.containsMouse ? Tokens.danger : Tokens.outlineSubtle

                            Behavior on y {
                                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                            }

                            RowLayout {
                                id: clearRow

                                anchors.centerIn: parent
                                spacing: 4

                                SvgIcon {
                                    icon: "pixel-trash"
                                    crisp: true
                                    iconSize: 12
                                    flat: true
                                    iconColor: clearMouse.containsMouse ? Tokens.danger : Tokens.textMuted
                                }

                                ThemedText {
                                    text: "Clear"
                                    customSize: 10
                                    font.bold: true
                                    color: clearMouse.containsMouse ? Tokens.danger : Tokens.textMuted
                                }
                            }
                        }

                        MouseArea {
                            id: clearMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                saveTimer.stop();
                                noteArea.text = "";
                                root.saveNote();
                            }
                        }
                    }
                }
            }

            // Recessed Editor Well
            Item {
                Layout.fillWidth: true
                implicitHeight: 132

                // 4-corner pixel brackets
                Item {
                    anchors.fill: parent
                    z: 5
                    opacity: noteArea.activeFocus ? 0.75 : 0.45

                    Behavior on opacity { NumberAnimation { duration: Constants.animFast } }

                    Rectangle { x: 4; y: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { x: 4; y: 4; width: 2; height: 6; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 2; height: 6; color: Tokens.accent }
                    Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: Tokens.accent }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: Tokens.accent }
                }

                ClippingRectangle {
                    anchors.fill: parent
                    anchors.margins: Tokens.outlineWidth
                    radius: Math.max(0, Tokens.radiusMd - Tokens.outlineWidth)
                    color: noteArea.activeFocus ? Tokens.surface0 : Tokens.surface1

                    // Recessed inner top shadow clipped to rounded interior corners
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: 3
                        color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.34 : 0.13)
                    }

                    Behavior on color {
                        ColorAnimation { duration: Constants.animFast }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.IBeamCursor
                        onClicked: {
                            root.ownsInputFocus = true;
                            AppState.textInputActive = true;
                            noteArea.forceActiveFocus();
                        }
                    }

                    ScrollView {
                        id: noteScroll

                        anchors.fill: parent
                        anchors.margins: Math.max(6, Constants.sizeXs - Tokens.outlineWidth)
                        contentWidth: availableWidth
                        clip: true
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                        ScrollBar.vertical: VeyraScrollBar {}

                        TextArea {
                            id: noteArea

                            width: Math.max(1, noteScroll.availableWidth)
                            font.family: Tokens.fontFamily
                            font.pixelSize: Math.round(Constants.sizeSm * SettingsService.fontScale)
                            color: Tokens.textPrimary
                            placeholderText: "# Field Journal\nJot down notes, commands, or snippets…"
                            placeholderTextColor: Tokens.textMuted
                            selectionColor: Tokens.accent
                            selectedTextColor: Theme.isDark ? Tokens.surface0 : Tokens.textPrimary
                            wrapMode: TextEdit.Wrap
                            horizontalAlignment: TextUtils.isRtl(text) ? TextEdit.AlignRight : TextEdit.AlignLeft
                            selectByMouse: true
                            background: null
                            padding: 2

                            onTextChanged: {
                                if (!root.noteLoading)
                                    saveTimer.restart();
                            }

                            onActiveFocusChanged: {
                                root.ownsInputFocus = activeFocus;
                                AppState.textInputActive = activeFocus;
                            }

                            Keys.onEscapePressed: {
                                noteArea.focus = false;
                                root.ownsInputFocus = false;
                                AppState.textInputActive = false;
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Tokens.radiusMd
                    color: "transparent"
                    border.width: Tokens.outlineWidth
                    border.color: noteArea.activeFocus ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on border.color {
                        ColorAnimation { duration: Constants.animFast }
                    }
                }
            }

            // Footer Status Strip
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 22
                spacing: 6

                ThemedText {
                    text: "▸"
                    customSize: 9
                    font.bold: true
                    color: Tokens.accent
                }

                ThemedText {
                    text: noteArea.text.length === 0
                        ? "Auto-saved markdown journal"
                        : (noteArea.lineCount + (noteArea.lineCount === 1 ? " ln" : " lns") + " · " + noteArea.text.length + " ch")
                    customSize: 9
                    font.features: ({ "tnum": 1 })
                    color: Tokens.textMuted
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                KeycapBadge {
                    text: "Esc"
                    compact: true
                }

                ThemedText {
                    text: noteArea.activeFocus ? "unfocus" : "close"
                    customSize: 9
                    color: Tokens.textMuted
                }
            }
        }
    }
}
