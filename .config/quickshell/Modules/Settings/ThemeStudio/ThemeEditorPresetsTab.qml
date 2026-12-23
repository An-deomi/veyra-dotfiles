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
    id: editorGrid

    required property var studio

    subTabKey: "editor"
    visible: studio.activeSubTab === "editor"

    AppGroup {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
        title: "Custom Color Editor"
        icon: "pixel-palette"
        summary: Theme.currentScheme || "Custom"
        collapsible: false
        showDividers: false

        GridLayout {
            Layout.fillWidth: true
            columns: width >= 460 ? 2 : 1
            columnSpacing: Constants.sizeSm
            rowSpacing: Constants.sizeSm

            Repeater {
                model: [
                    { label: "Background", color: studio.draftBg, dialog: 0 },
                    { label: "Foreground", color: studio.draftFg, dialog: 1 },
                    { label: "Accent", color: studio.draftAccent, dialog: 2 },
                    { label: "Complementary", color: studio.draftComplementary, dialog: 3 }
                ]

                delegate: Item {
                    id: editorSwatchCard

                    required property var modelData

                    function openPicker() {
                        studio.openColorDialog(modelData.dialog);
                    }

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 58 + Tokens.buttonShadowOffset

                    MouseArea {
                        id: swatchMouse

                        z: 0
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: editorSwatchCard.openPicker()
                    }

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
                        y: swatchMouse.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: swatchMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: swatchMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Constants.sizeSm + 2
                            anchors.rightMargin: Constants.sizeSm
                            spacing: Constants.sizeSm

                            Rectangle {
                                Layout.preferredWidth: 30
                                Layout.preferredHeight: 30
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: modelData.color
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineContrast
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                ThemedText {
                                    text: modelData.label
                                    customSize: Constants.sizeXs + 2
                                    font.weight: Font.Bold
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                ThemedText {
                                    text: String(modelData.color).toUpperCase()
                                    customSize: Constants.sizeXs
                                    font.features: ({ "tnum": 1 })
                                    color: Tokens.textMuted
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            VeyraButton {
                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: 56
                                implicitHeight: 30
                                text: "Edit"
                                onClicked: editorSwatchCard.openPicker()
                            }
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 108 + Tokens.buttonShadowOffset

            Rectangle {
                z: 0
                x: 0
                y: Tokens.buttonShadowOffset
                width: parent.width
                height: 108
                radius: Tokens.radiusLg
                color: Tokens.hardShadowColor
            }

            Rectangle {
                z: 1
                x: 0
                y: 0
                width: parent.width
                height: 108
                radius: Tokens.radiusLg
                color: studio.draftBg
                border.color: studio.draftAccent
                border.width: Tokens.outlineWidth

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Constants.sizeMd
                    spacing: Constants.sizeXs

                    // Tiny mock top capsule hint
                    Row {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 5
                        opacity: 0.92

                        Rectangle {
                            width: 24
                            height: 6
                            radius: 3
                            color: studio.draftAccent
                        }

                        Rectangle {
                            width: 44
                            height: 6
                            radius: 3
                            color: Qt.rgba(studio.draftFg.r, studio.draftFg.g, studio.draftFg.b, 0.25)
                        }

                        Rectangle {
                            width: 18
                            height: 6
                            radius: 3
                            color: studio.draftComplementary
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: Constants.sizeMd

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 2

                            ThemedText {
                                text: "Veyra Preview"
                                color: studio.draftFg
                                customSize: Constants.sizeMd + 1
                                font.bold: true
                                Layout.fillWidth: true
                            }

                            ThemedText {
                                text: "Your custom palette in action"
                                color: Qt.rgba(studio.draftFg.r, studio.draftFg.g, studio.draftFg.b, 0.72)
                                customSize: Constants.sizeXs + 2
                                Layout.fillWidth: true
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 82
                            Layout.preferredHeight: 34
                            Layout.alignment: Qt.AlignVCenter
                            radius: Tokens.radiusMd
                            color: studio.draftAccent
                            border.width: Tokens.outlineWidth
                            border.color: Tokens.outlineContrast

                            ThemedText {
                                anchors.centerIn: parent
                                text: "Accent"
                                color: studio.draftBg
                                customSize: Constants.sizeXs + 2
                                font.bold: true
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            Layout.alignment: Qt.AlignVCenter
                            radius: 14
                            color: studio.draftComplementary
                            border.width: Tokens.outlineWidth
                            border.color: Tokens.outlineContrast
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            VeyraButton { variant: "primary"; text: "Apply Palette"; onClicked: studio.applyDraft() }
            VeyraButton { text: "Discard Changes"; onClicked: studio.syncDraft() }
            Item { Layout.fillWidth: true }
        }
    }

    AppGroup {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
        title: "Saved Palettes"
        icon: "pixel-layers"
        summary: studio.savedPresets.length + " saved"
        collapsible: false
        showDividers: false

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            VeyraButton { text: "Import JSON"; onClicked: studio.openImportDialog() }
            VeyraButton { text: "Export Current"; onClicked: studio.openExportDialog() }
            Item { Layout.fillWidth: true }

            ThemedText {
                text: studio.savedPresets.length + " saved"
                customSize: Constants.sizeXs + 1
                font.features: ({ "tnum": 1 })
                color: Tokens.textMuted
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            VeyraTextField {
                id: presetNameField

                Layout.fillWidth: true
                placeholderText: "Name this palette…"
                showSubmitHint: false
                Component.onCompleted: text = studio.presetName
                onTextChanged: {
                    if (studio.presetName !== text)
                        studio.presetName = text;
                }

                Connections {
                    target: root
                    function onPresetNameChanged() {
                        if (presetNameField.text !== studio.presetName)
                            presetNameField.text = studio.presetName;
                    }
                }
            }

            VeyraButton { variant: "primary"; text: "Save Palette"; enabled: studio.presetName.trim() !== "" && !studio.presetActionRunning; onClicked: studio.savePreset() }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm
            visible: studio.savedPresets.length > 0

            Repeater {
                model: studio.savedPresets

                delegate: Card {
                    required property var modelData

                    Layout.fillWidth: true
                    implicitHeight: presetCardCol.implicitHeight + Constants.sizeMd * 2 + Tokens.buttonShadowOffset
                    contentPadding: Constants.sizeMd
                    cardRadius: Tokens.radiusMd
                    shadowOffset: Tokens.buttonShadowOffset
                    backgroundColor: Tokens.surface2
                    borderColor: Tokens.outlineSubtle

                    ColumnLayout {
                        id: presetCardCol

                        anchors.fill: parent
                        spacing: Constants.sizeSm

                        // Clipped 4-segment color ribbon with crisp 2px outline
                        Item {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 22

                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: Tokens.outlineWidth
                                radius: Math.max(0, Tokens.radiusSm - Tokens.outlineWidth)
                                color: "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    spacing: 0

                                    Repeater {
                                        model: [modelData.bg, modelData.fg, modelData.accent, modelData.accentComplementary]

                                        delegate: Rectangle {
                                            required property string modelData

                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            color: modelData
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                z: 2
                                anchors.fill: parent
                                radius: Tokens.radiusSm
                                color: "transparent"
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineContrast
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Constants.sizeXs

                            ThemedText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: modelData.name
                                customSize: Constants.sizeSm
                                font.weight: Font.Bold
                                color: Tokens.textPrimary
                                elide: Text.ElideRight
                            }

                            VeyraButton {
                                implicitHeight: 30
                                text: "Apply"
                                onClicked: studio.loadPreset(modelData)
                            }

                            VeyraButton {
                                variant: "danger"
                                implicitHeight: 30
                                text: "Delete"
                                onClicked: {
                                    studio.confirmDeletePreset(modelData.id, modelData.name);
                                }
                            }
                        }
                    }
                }
            }
        }

        ThemedText {
            visible: studio.savedPresets.length === 0
            text: "No saved palettes yet. Apply a custom palette and save it here."
            customSize: Constants.sizeXs + 1
            color: Tokens.textMuted
        }

        ThemedText {
            text: studio.statusText
            visible: text !== ""
            customSize: Constants.sizeXs + 1
            color: Tokens.accent
            wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
    }
}
