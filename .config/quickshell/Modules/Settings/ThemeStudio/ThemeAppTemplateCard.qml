import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Card {
    id: appTplCard

    required property var studio
    required property var templateData
    property bool selected: false

    signal configureClicked()

    readonly property var mappingSlots: Object.keys(templateData.defaultMappings || {}).sort()
    readonly property int overrideCount: Object.keys(templateData.overrides || {}).length
    readonly property bool hasScriptHooks: Boolean(templateData.hasScriptHooks)
    readonly property bool canConfigure: mappingSlots.length > 0 || hasScriptHooks
    readonly property string originKind: String(templateData.originKind || (templateData.builtin ? "builtin" : "community"))
    readonly property string sourceLabel: originKind === "builtin"
        ? "Built-in"
        : (originKind === "imported" ? "Imported" : "Community")
    readonly property string resolvedIcon: {
        const explicitIcon = String(templateData.icon || "").trim();
        if (explicitIcon !== "")
            return explicitIcon;
        const cat = String(templateData.category || "").toLowerCase();
        switch (cat) {
        case "gaming":
            return "pixel-gamepad";
        case "audio":
        case "media":
            return "pixel-music";
        case "ai":
            return "pixel-sparkles";
        case "browser":
            return "pixel-globe";
        case "chat":
        case "messaging":
            return "pixel-chat";
        case "editor":
            return "pixel-sliders";
        case "icons":
            return "pixel-palette";
        default:
            return "pixel-apps";
        }
    }
    readonly property string configButtonLabel: {
        if (appTplCard.hasScriptHooks)
            return appTplCard.overrideCount > 0 ? ("Configure · " + appTplCard.overrideCount) : "Configure";
        return appTplCard.overrideCount > 0
            ? ("Mappings (" + appTplCard.mappingSlots.length + ") · " + appTplCard.overrideCount)
            : ("Mappings (" + appTplCard.mappingSlots.length + ")");
    }
    readonly property string oneLineDesc: {
        const desc = String(templateData.description || "").trim();
        if (desc !== "")
            return desc;
        return String(templateData.summary || "App palette template");
    }

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: 1
    Layout.fillHeight: true
    implicitHeight: appTplCol.implicitHeight + Tokens.spaceSm * 2 + Tokens.buttonShadowOffset
    contentPadding: Tokens.spaceSm
    cardRadius: Tokens.radiusMd
    shadowOffset: Tokens.buttonShadowOffset
    backgroundColor: Tokens.surface2
    borderColor: appTplCard.selected
        ? Tokens.outlineActive
        : (templateData.enabled ? Tokens.outlineActive : Tokens.outlineSubtle)

    ColumnLayout {
        id: appTplCol

        anchors.fill: parent
        spacing: Tokens.spaceXs

        // Row 1: icon + elided title + enable switch
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Rectangle {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                Layout.alignment: Qt.AlignVCenter
                radius: Tokens.radiusSm
                color: templateData.enabled ? Tokens.surfaceAccentWarm : Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: templateData.enabled ? Tokens.outlineActive : Tokens.outlineSubtle

                SvgIcon {
                    anchors.centerIn: parent
                    icon: appTplCard.resolvedIcon
                    crisp: String(icon).startsWith("pixel-")
                    iconSize: 14
                    flat: true
                    iconColor: templateData.enabled ? Tokens.accent : Tokens.textMuted
                }
            }

            ThemedText {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: String(appTplCard.templateData.name || appTplCard.templateData.id || "")
                customSize: Constants.sizeSm
                font.weight: Font.Bold
                color: Tokens.textPrimary
                maximumLineCount: 1
                elide: Text.ElideRight
            }

            VeyraSwitch {
                checked: Boolean(appTplCard.templateData.enabled)
                accessibleName: "Toggle " + String(appTplCard.templateData.name || appTplCard.templateData.id || "")
                onToggled: (checked) => appTplCard.studio.toggleAppTemplate(appTplCard.templateData, checked)
            }
        }

        // Row 2: concise single-line badges
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Rectangle {
                implicitWidth: srcBadgeLbl.implicitWidth + 10
                implicitHeight: 17
                radius: Tokens.radiusSm
                color: appTplCard.originKind === "builtin"
                    ? Tokens.surfaceAccentWarm
                    : (appTplCard.originKind === "imported" ? Tokens.surfaceAccentComplementary : Tokens.surface1)
                border.width: Tokens.outlineWidth
                border.color: appTplCard.originKind === "builtin"
                    ? Tokens.outlineActive
                    : (appTplCard.originKind === "imported" ? Tokens.accentComplementary : Tokens.outlineSubtle)

                ThemedText {
                    id: srcBadgeLbl

                    anchors.centerIn: parent
                    text: appTplCard.sourceLabel
                    customSize: Tokens.fontMicro
                    font.weight: Font.Bold
                    color: appTplCard.originKind === "builtin"
                        ? Tokens.accent
                        : (appTplCard.originKind === "imported" ? Tokens.accentComplementary : Tokens.textMuted)
                }
            }

            Rectangle {
                visible: String(appTplCard.templateData.category || "") !== ""
                implicitWidth: catBadgeLbl.implicitWidth + 10
                implicitHeight: 17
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
                visible: appTplCard.hasScriptHooks
                implicitWidth: hookBadgeLbl.implicitWidth + 10
                implicitHeight: 17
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

            Item { Layout.fillWidth: true }
        }

        // Row 3: uniform 1-line elided description
        ThemedText {
            Layout.fillWidth: true
            text: appTplCard.oneLineDesc
            customSize: Tokens.fontCaption
            color: Tokens.textMuted
            maximumLineCount: 1
            elide: Text.ElideRight
        }

        Item { Layout.fillHeight: true }

        // Row 4: compact actions
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceXs

            VeyraButton {
                implicitHeight: 28
                text: "Apply"
                enabled: !appTplCard.studio.appTemplateActionRunning
                onClicked: appTplCard.studio.applyAppTemplateNow(appTplCard.templateData)
            }

            VeyraButton {
                visible: appTplCard.canConfigure
                variant: appTplCard.selected ? "primary" : "ghost"
                implicitHeight: 28
                text: appTplCard.configButtonLabel
                onClicked: appTplCard.configureClicked()
            }

            Item { Layout.fillWidth: true }
        }
    }
}
