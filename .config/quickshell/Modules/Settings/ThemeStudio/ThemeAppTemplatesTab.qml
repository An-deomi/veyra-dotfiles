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
    id: templatesGrid

    required property var studio

    subTabKey: "templates"
    visible: studio.activeSubTab === "templates"

    AppGroup {
        id: dynamicAppThemesGroup

        Layout.columnSpan: templatesGrid.columns
        title: "Dynamic App Themes"
        icon: "pixel-apps"
        summary: studio.enabledAppTemplateCount + " / " + studio.appTemplates.length + " active"
        collapsible: false
        showDividers: false

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            ThemedText {
                Layout.fillWidth: true
                text: "Built-in and community templates rendered from the active Veyra/Matugen palette. Customize which palette token feeds each slot."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }

            VeyraButton {
                implicitHeight: 34
                text: "Open Templates Folder"
                onClicked: studio.openTemplatesFolder()
            }

            VeyraButton {
                variant: "ghost"
                implicitHeight: 34
                text: "Refresh"
                enabled: !studio.appTemplateListRunning
                onClicked: studio.reloadAppTemplates()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Repeater {
                model: studio.appTemplates

                delegate: Card {
                    id: appTplCard

                    required property var modelData
                    readonly property var mappingSlots: Object.keys(modelData.defaultMappings || {}).sort()
                    readonly property int overrideCount: Object.keys(modelData.overrides || {}).length
                    property bool mappingsOpen: false

                    Layout.fillWidth: true
                    implicitHeight: appTplCol.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                    contentPadding: Tokens.spaceMd
                    cardRadius: Tokens.radiusMd
                    shadowOffset: Tokens.buttonShadowOffset
                    backgroundColor: Tokens.surface2
                    borderColor: modelData.enabled ? Tokens.outlineActive : Tokens.outlineSubtle

                    ColumnLayout {
                        id: appTplCol

                        anchors.fill: parent
                        spacing: Tokens.spaceSm

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        text: appTplCard.modelData.name || appTplCard.modelData.id
                                        customSize: Constants.sizeSm
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: srcBadgeLbl.implicitWidth + Tokens.spaceSm * 2
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: appTplCard.modelData.builtin ? Tokens.surfaceAccentWarm : Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: appTplCard.modelData.builtin ? Tokens.outlineActive : Tokens.outlineSubtle

                                        ThemedText {
                                            id: srcBadgeLbl

                                            anchors.centerIn: parent
                                            text: appTplCard.modelData.builtin ? "Built-in" : "Community"
                                            customSize: Constants.sizeXs
                                            font.weight: Font.Bold
                                            color: appTplCard.modelData.builtin ? Tokens.accent : Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        visible: appTplCard.overrideCount > 0
                                        implicitWidth: ovBadgeLbl.implicitWidth + Tokens.spaceSm * 2
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surfaceAccentWarm
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineActive

                                        ThemedText {
                                            id: ovBadgeLbl

                                            anchors.centerIn: parent
                                            text: appTplCard.overrideCount + " custom"
                                            customSize: Constants.sizeXs
                                            font.weight: Font.Bold
                                            color: Tokens.accent
                                        }
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    visible: (appTplCard.modelData.description || "") !== ""
                                    text: appTplCard.modelData.description || ""
                                    customSize: Constants.sizeXs + 1
                                    color: Tokens.textMuted
                                    elide: Text.ElideRight
                                }
                            }

                            VeyraButton {
                                visible: appTplCard.mappingSlots.length > 0
                                variant: "ghost"
                                implicitHeight: 32
                                text: appTplCard.mappingsOpen ? "Hide Mappings" : "Mappings (" + appTplCard.mappingSlots.length + ")"
                                onClicked: appTplCard.mappingsOpen = !appTplCard.mappingsOpen
                            }

                            VeyraButton {
                                implicitHeight: 32
                                text: "Apply Now"
                                enabled: !studio.appTemplateActionRunning
                                onClicked: studio.applyAppTemplateNow(appTplCard.modelData)
                            }

                            Switch {
                                id: tplSwitch

                                checked: Boolean(appTplCard.modelData.enabled)
                                onToggled: studio.toggleAppTemplate(appTplCard.modelData, checked)
                                implicitWidth: 48
                                implicitHeight: 28

                                HoverHandler { cursorShape: Qt.PointingHandCursor }

                                indicator: Item {
                                    implicitWidth: 48
                                    implicitHeight: 28

                                    Rectangle {
                                        x: 0
                                        y: 2
                                        width: parent.width
                                        height: 26
                                        radius: Tokens.pixelMode ? 0 : 13
                                        color: Tokens.hardShadowColor
                                    }

                                    Rectangle {
                                        x: 0
                                        y: tplSwitch.pressed ? 1 : 0
                                        width: parent.width
                                        height: 26
                                        radius: Tokens.pixelMode ? 0 : 13
                                        color: tplSwitch.checked ? Tokens.accent : Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: tplSwitch.checked ? Tokens.outlineContrast : Tokens.outlineStrong

                                        Rectangle {
                                            x: tplSwitch.checked ? parent.width - width - 4 : 4
                                            y: (parent.height - height) / 2
                                            width: tplSwitch.pressed ? 21 : 18
                                            height: 18
                                            radius: Tokens.pixelMode ? 0 : 9
                                            color: tplSwitch.checked ? Tokens.surface0 : Tokens.textPrimary
                                            border.width: 2
                                            border.color: Tokens.outlineContrast

                                            Behavior on x { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                                        }

                                        Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                    }
                                }
                            }
                        }

                        // Per-template configurable color mapping override panel
                        Rectangle {
                            visible: appTplCard.mappingsOpen && appTplCard.mappingSlots.length > 0
                            Layout.fillWidth: true
                            implicitHeight: mappingCol.implicitHeight + Tokens.spaceSm * 2
                            radius: Tokens.radiusMd
                            color: Tokens.surface1
                            border.width: Tokens.outlineWidth
                            border.color: Tokens.outlineSubtle

                            ColumnLayout {
                                id: mappingCol

                                anchors.fill: parent
                                anchors.margins: Tokens.spaceSm
                                spacing: Tokens.spaceXs

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: "Color Token Overrides"
                                        customSize: Constants.sizeXs + 1
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                    }

                                    VeyraButton {
                                        visible: appTplCard.overrideCount > 0
                                        variant: "danger"
                                        implicitHeight: 28
                                        text: "Reset Overrides"
                                        enabled: !studio.appTemplateActionRunning
                                        onClicked: studio.resetAppTemplateMappings(appTplCard.modelData)
                                    }
                                }

                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: width >= 540 ? 2 : 1
                                    columnSpacing: Tokens.spaceSm
                                    rowSpacing: Tokens.spaceXs

                                    Repeater {
                                        model: appTplCard.mappingSlots

                                        delegate: RowLayout {
                                            id: slotRow

                                            required property string modelData
                                            readonly property string effectiveToken: (appTplCard.modelData.effectiveMappings && appTplCard.modelData.effectiveMappings[modelData])
                                                ? appTplCard.modelData.effectiveMappings[modelData]
                                                : ((appTplCard.modelData.defaultMappings && appTplCard.modelData.defaultMappings[modelData]) || modelData)

                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            Layout.preferredWidth: 1
                                            spacing: Tokens.spaceXs

                                            Rectangle {
                                                Layout.preferredWidth: 14
                                                Layout.preferredHeight: 14
                                                radius: 4
                                                color: studio.previewColorForToken(slotRow.effectiveToken)
                                                border.width: Tokens.outlineWidth
                                                border.color: Tokens.outlineContrast
                                            }

                                            ThemedText {
                                                Layout.preferredWidth: 120
                                                text: slotRow.modelData
                                                customSize: Constants.sizeXs + 1
                                                color: Tokens.textPrimary
                                                elide: Text.ElideRight
                                            }

                                            ComboBox {
                                                id: tokenCombo

                                                Layout.fillWidth: true
                                                implicitHeight: 28
                                                model: studio.paletteTokens
                                                currentIndex: Math.max(0, studio.paletteTokens.indexOf(slotRow.effectiveToken))
                                                onActivated: (idx) => {
                                                    const chosen = studio.paletteTokens[idx];
                                                    if (chosen && chosen !== slotRow.effectiveToken)
                                                        studio.setAppTemplateMapping(appTplCard.modelData, slotRow.modelData, chosen);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        ThemedText {
            visible: studio.appTemplates.length === 0
            text: "No app templates found. Place community templates under ~/.local/share/veyra/templates/<id>/."
            customSize: Constants.sizeXs + 1
            color: Tokens.textMuted
        }

        ThemedText {
            text: studio.appTemplateStatus
            visible: text !== ""
            customSize: Constants.sizeXs + 1
            color: Tokens.accent
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }
}
