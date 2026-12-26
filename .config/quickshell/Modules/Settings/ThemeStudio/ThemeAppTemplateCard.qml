import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Card {
    id: appTplCard

    required property var studio
    required property var templateData

    readonly property var mappingSlots: Object.keys(templateData.defaultMappings || {}).sort()
    readonly property int overrideCount: Object.keys(templateData.overrides || {}).length
    readonly property bool hasRequires: {
        const req = templateData.requires;
        if (!req)
            return false;
        const p = Array.isArray(req.paths) ? req.paths.length : 0;
        const b = Array.isArray(req.binaries) ? req.binaries.length : 0;
        return (p + b) > 0;
    }
    readonly property bool hasScriptHooks: Boolean(templateData.hasScriptHooks)
    readonly property bool scriptHooksAllowed: Boolean(templateData.scriptHooksAllowed)
    property bool mappingsOpen: false

    Layout.fillWidth: true
    implicitHeight: appTplCol.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
    contentPadding: Tokens.spaceMd
    cardRadius: Tokens.radiusMd
    shadowOffset: Tokens.buttonShadowOffset
    backgroundColor: Tokens.surface2
    borderColor: templateData.enabled ? Tokens.outlineActive : Tokens.outlineSubtle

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
                spacing: 3

                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    ThemedText {
                        text: appTplCard.templateData.name || appTplCard.templateData.id || ""
                        customSize: Constants.sizeSm
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                    }

                    Rectangle {
                        visible: !appTplCard.templateData.builtin && String(appTplCard.templateData.version || "") !== ""
                        implicitWidth: verBadgeLbl.implicitWidth + 10
                        implicitHeight: 18
                        radius: Tokens.radiusSm
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineSubtle

                        ThemedText {
                            id: verBadgeLbl

                            anchors.centerIn: parent
                            text: "v" + String(appTplCard.templateData.version || "1.0.0")
                            customSize: Tokens.fontMicro
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.textMuted
                        }
                    }

                    Rectangle {
                        implicitWidth: srcBadgeLbl.implicitWidth + Tokens.spaceSm * 2
                        implicitHeight: 18
                        radius: Tokens.radiusSm
                        color: appTplCard.templateData.builtin ? Tokens.surfaceAccentWarm : Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: appTplCard.templateData.builtin ? Tokens.outlineActive : Tokens.outlineSubtle

                        ThemedText {
                            id: srcBadgeLbl

                            anchors.centerIn: parent
                            text: appTplCard.templateData.builtin ? "Built-in" : "Community"
                            customSize: Tokens.fontMicro
                            font.weight: Font.Bold
                            color: appTplCard.templateData.builtin ? Tokens.accent : Tokens.textMuted
                        }
                    }

                    Rectangle {
                        visible: String(appTplCard.templateData.category || "") !== ""
                        implicitWidth: catBadgeLbl.implicitWidth + 10
                        implicitHeight: 18
                        radius: Tokens.radiusSm
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineSubtle

                        ThemedText {
                            id: catBadgeLbl

                            anchors.centerIn: parent
                            text: String(appTplCard.templateData.category || "")
                            customSize: Tokens.fontMicro
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.textMuted
                        }
                    }

                    Rectangle {
                        visible: appTplCard.hasRequires && Boolean(appTplCard.templateData.appDetected)
                        implicitWidth: detBadgeLbl.implicitWidth + 10
                        implicitHeight: 18
                        radius: Tokens.radiusSm
                        color: Tokens.surfaceAccentWarm
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        ThemedText {
                            id: detBadgeLbl

                            anchors.centerIn: parent
                            text: "App detected"
                            customSize: Tokens.fontMicro
                            font.weight: Font.Bold
                            color: Tokens.accent
                        }
                    }

                    Rectangle {
                        visible: Boolean(appTplCard.templateData.overridesBuiltin)
                        implicitWidth: ovBuiltinLbl.implicitWidth + 10
                        implicitHeight: 18
                        radius: Tokens.radiusSm
                        color: Tokens.surfaceAccentComplementary
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.accentComplementary

                        ThemedText {
                            id: ovBuiltinLbl

                            anchors.centerIn: parent
                            text: "Overrides built-in"
                            customSize: Tokens.fontMicro
                            font.weight: Font.Bold
                            color: Tokens.accentComplementary
                        }
                    }

                    Rectangle {
                        visible: appTplCard.hasScriptHooks
                        implicitWidth: hookBadgeLbl.implicitWidth + 10
                        implicitHeight: 18
                        radius: Tokens.radiusSm
                        color: Tokens.dangerTint
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.dangerBorder

                        ThemedText {
                            id: hookBadgeLbl

                            anchors.centerIn: parent
                            text: "Runs hook script"
                            customSize: Tokens.fontMicro
                            font.weight: Font.Bold
                            color: Tokens.danger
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
                            customSize: Tokens.fontMicro
                            font.weight: Font.Bold
                            color: Tokens.accent
                        }
                    }
                }

                ThemedText {
                    Layout.fillWidth: true
                    visible: String(appTplCard.templateData.description || "") !== ""
                    text: String(appTplCard.templateData.description || "")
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
                enabled: !appTplCard.studio.appTemplateActionRunning
                onClicked: appTplCard.studio.applyAppTemplateNow(appTplCard.templateData)
            }

            VeyraSwitch {
                checked: Boolean(appTplCard.templateData.enabled)
                accessibleName: "Toggle " + String(appTplCard.templateData.name || appTplCard.templateData.id || "")
                onToggled: (checked) => appTplCard.studio.toggleAppTemplate(appTplCard.templateData, checked)
            }
        }

        // Per-template script hook consent strip (only for templates declaring script hooks)
        Rectangle {
            visible: appTplCard.hasScriptHooks
            Layout.fillWidth: true
            implicitHeight: hookConsentRow.implicitHeight + Tokens.spaceXs * 2
            radius: Tokens.radiusSm
            color: appTplCard.scriptHooksAllowed ? Tokens.surface1 : Tokens.dangerTint
            border.width: Tokens.outlineWidth
            border.color: appTplCard.scriptHooksAllowed ? Tokens.outlineSubtle : Tokens.dangerBorder

            RowLayout {
                id: hookConsentRow

                anchors.fill: parent
                anchors.margins: Tokens.spaceXs
                spacing: Tokens.spaceSm

                ThemedText {
                    Layout.fillWidth: true
                    text: appTplCard.scriptHooksAllowed
                        ? "Hook scripts allowed for this template (runs on apply/undo)."
                        : "This template includes hook scripts (disabled by default). Enable to allow execution on apply/undo."
                    customSize: Tokens.fontMicro + 1
                    color: appTplCard.scriptHooksAllowed ? Tokens.textMuted : Tokens.danger
                    wrapMode: Text.WordWrap
                }

                VeyraSwitch {
                    checked: appTplCard.scriptHooksAllowed
                    enabled: !appTplCard.studio.appTemplateActionRunning
                    accessibleName: "Allow hook scripts for " + String(appTplCard.templateData.name || appTplCard.templateData.id || "")
                    onToggled: (checked) => appTplCard.studio.setAppTemplateScriptHooks(appTplCard.templateData, checked)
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
                        enabled: !appTplCard.studio.appTemplateActionRunning
                        onClicked: appTplCard.studio.resetAppTemplateMappings(appTplCard.templateData)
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
                            readonly property string effectiveToken: (appTplCard.templateData.effectiveMappings && appTplCard.templateData.effectiveMappings[modelData])
                                ? appTplCard.templateData.effectiveMappings[modelData]
                                : ((appTplCard.templateData.defaultMappings && appTplCard.templateData.defaultMappings[modelData]) || modelData)

                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            spacing: Tokens.spaceXs

                            Rectangle {
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                                radius: 4
                                color: appTplCard.studio.previewColorForToken(slotRow.effectiveToken)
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
                                model: appTplCard.studio.paletteTokens
                                currentIndex: Math.max(0, appTplCard.studio.paletteTokens.indexOf(slotRow.effectiveToken))
                                onActivated: (idx) => {
                                    const chosen = appTplCard.studio.paletteTokens[idx];
                                    if (chosen && chosen !== slotRow.effectiveToken)
                                        appTplCard.studio.setAppTemplateMapping(appTplCard.templateData, slotRow.modelData, chosen);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
