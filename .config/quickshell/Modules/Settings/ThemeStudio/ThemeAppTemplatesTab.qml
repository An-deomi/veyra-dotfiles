import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components

SettingsBentoGrid {
    id: templatesGrid

    required property var studio

    readonly property var catalogCategories: {
        const seen = {};
        const cats = [];
        const items = studio.templateCatalogItems || [];
        for (let i = 0; i < items.length; i++) {
            const c = items[i] && items[i].category ? String(items[i].category) : "";
            if (c !== "" && !seen[c]) {
                seen[c] = true;
                cats.push(c);
            }
        }
        cats.sort();
        return ["all"].concat(cats);
    }

    readonly property var filteredCatalogItems: {
        const selected = String(studio.templateCatalogCategory || "all");
        const items = studio.templateCatalogItems || [];
        if (selected === "all")
            return items;
        const out = [];
        for (let i = 0; i < items.length; i++) {
            const it = items[i];
            if (it && String(it.category || "misc") === selected)
                out.push(it);
        }
        return out;
    }

    subTabKey: "templates"
    visible: studio.activeSubTab === "templates"

    // 1. Built-in Templates
    AppGroup {
        id: builtinTemplatesGroup

        Layout.columnSpan: templatesGrid.columns
        title: "Built-in Templates"
        icon: "pixel-apps"
        summary: {
            let active = 0;
            const arr = studio.builtinAppTemplates || [];
            for (let i = 0; i < arr.length; i++) {
                if (arr[i] && arr[i].enabled)
                    active++;
            }
            return active + " / " + arr.length + " active";
        }
        collapsible: false
        showDividers: false

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            ThemedText {
                Layout.fillWidth: true
                text: "Built-in app themes bundled with Veyra. Customize which palette token feeds each slot."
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
            visible: studio.builtinAppTemplates.length > 0
            spacing: Tokens.spaceSm

            Repeater {
                model: studio.builtinAppTemplates

                delegate: ThemeAppTemplateCard {
                    required property var modelData

                    studio: templatesGrid.studio
                    templateData: modelData
                }
            }
        }

        ThemedText {
            visible: studio.builtinAppTemplates.length === 0
            text: "No built-in templates found."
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

    // 2. Installed Community Templates
    AppGroup {
        id: installedCommunityGroup

        Layout.columnSpan: templatesGrid.columns
        visible: studio.communityAppTemplates.length > 0
        title: "Installed Community Templates"
        icon: "pixel-palette"
        summary: {
            let active = 0;
            const arr = studio.communityAppTemplates || [];
            for (let i = 0; i < arr.length; i++) {
                if (arr[i] && arr[i].enabled)
                    active++;
            }
            return active + " / " + arr.length + " active";
        }
        collapsible: false
        showDividers: false

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            Repeater {
                model: studio.communityAppTemplates

                delegate: ThemeAppTemplateCard {
                    required property var modelData

                    studio: templatesGrid.studio
                    templateData: modelData
                }
            }
        }
    }

    // 3. Community Template Catalog (strictly on-demand, zero background polling)
    AppGroup {
        id: communityCatalogGroup

        Layout.columnSpan: templatesGrid.columns
        title: "Community Template Catalog"
        subtitle: "On-demand catalog from An-deomi/veyra-templates"
        icon: "pixel-download"
        collapsible: true
        expanded: false
        summary: studio.templateCatalogLoading
            ? "Loading…"
            : (studio.templateCatalogLoaded ? (studio.templateCatalogItems.length + " in catalog") : "On-demand")
        showDividers: false

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            ThemedText {
                Layout.fillWidth: true
                text: studio.templateCatalogNote !== ""
                    ? studio.templateCatalogNote
                    : "Fetches registry.json only when requested — zero background polling."
                customSize: Tokens.fontCaption
                color: studio.templateCatalogNote !== "" ? Tokens.accent : Tokens.textMuted
                wrapMode: Text.WordWrap
            }

            VeyraButton {
                variant: "primary"
                implicitHeight: 34
                text: studio.templateCatalogLoading
                    ? "Loading…"
                    : (studio.templateCatalogLoaded ? "Refresh" : "Browse Catalog")
                enabled: !studio.templateCatalogLoading && studio.templateCatalogBusyId === ""
                onClicked: studio.fetchTemplateCatalog()
            }
        }

        // Category filter chips
        Flow {
            Layout.fillWidth: true
            visible: studio.templateCatalogLoaded && studio.templateCatalogItems.length > 0
            spacing: Tokens.spaceXs

            Repeater {
                model: templatesGrid.catalogCategories

                delegate: VeyraButton {
                    required property string modelData

                    implicitHeight: 28
                    variant: studio.templateCatalogCategory === modelData ? "primary" : "secondary"
                    text: modelData === "all" ? "All" : modelData
                    onClicked: studio.templateCatalogCategory = modelData
                }
            }
        }

        Card {
            Layout.fillWidth: true
            visible: studio.templateCatalogError !== ""
            implicitHeight: tplCatErrText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
            backgroundColor: Tokens.surface2
            borderColor: Tokens.danger
            cardRadius: Tokens.radiusMd
            shadowOffset: Tokens.buttonShadowOffset
            contentPadding: Tokens.spaceMd

            ThemedText {
                id: tplCatErrText

                anchors.fill: parent
                text: studio.templateCatalogError
                customSize: Tokens.fontCaption
                color: Tokens.danger
                wrapMode: Text.WordWrap
            }
        }

        Card {
            Layout.fillWidth: true
            visible: !studio.templateCatalogLoaded && !studio.templateCatalogLoading && studio.templateCatalogError === ""
            implicitHeight: tplCatPromptText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
            backgroundColor: Tokens.surface2
            cardRadius: Tokens.radiusMd
            shadowOffset: Tokens.buttonShadowOffset
            contentPadding: Tokens.spaceMd

            ThemedText {
                id: tplCatPromptText

                anchors.fill: parent
                text: "Click Browse Catalog to fetch community app templates from GitHub, check installed-app detection, and install or update in one click."
                customSize: Tokens.fontCaption
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }

        Card {
            Layout.fillWidth: true
            visible: studio.templateCatalogLoaded && !studio.templateCatalogLoading && templatesGrid.filteredCatalogItems.length === 0 && studio.templateCatalogError === ""
            implicitHeight: tplCatEmptyText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
            backgroundColor: Tokens.surface2
            cardRadius: Tokens.radiusMd
            shadowOffset: Tokens.buttonShadowOffset
            contentPadding: Tokens.spaceMd

            ThemedText {
                id: tplCatEmptyText

                anchors.fill: parent
                text: studio.templateCatalogItems.length === 0
                    ? "No templates were returned by the catalog."
                    : "No catalog templates match category '" + studio.templateCatalogCategory + "'."
                customSize: Tokens.fontCaption
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: templatesGrid.filteredCatalogItems.length > 0
            spacing: Tokens.spaceSm

            Repeater {
                model: templatesGrid.filteredCatalogItems

                delegate: Card {
                    id: catTplCard

                    required property var modelData
                    readonly property string tplId: String(modelData.id || "")
                    readonly property string status: String(modelData.status || "available")
                    readonly property bool isInstalled: Boolean(modelData.installed)
                    readonly property string installedVersion: String(modelData.installedVersion || "")
                    readonly property string remoteVersion: String(modelData.version || "1.0.0")
                    readonly property bool isBusy: studio.templateCatalogBusyId === catTplCard.tplId
                    readonly property bool actionsDisabled: studio.templateCatalogLoading || studio.templateCatalogBusyId !== ""
                    readonly property bool hasRequires: {
                        const req = modelData.requires;
                        if (!req)
                            return false;
                        const p = Array.isArray(req.paths) ? req.paths.length : 0;
                        const b = Array.isArray(req.binaries) ? req.binaries.length : 0;
                        return (p + b) > 0;
                    }
                    readonly property bool hasScriptHooks: Boolean(modelData.hasScriptHooks)
                    readonly property bool scriptHooksAllowed: Boolean(modelData.scriptHooksAllowed)

                    Layout.fillWidth: true
                    implicitHeight: catTplCol.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                    contentPadding: Tokens.spaceMd
                    cardRadius: Tokens.radiusMd
                    shadowOffset: Tokens.buttonShadowOffset
                    backgroundColor: Tokens.surface2
                    borderColor: catTplCard.status === "update-available" ? Tokens.outlineActive : Tokens.outlineSubtle

                    ColumnLayout {
                        id: catTplCol

                        anchors.fill: parent
                        spacing: Tokens.spaceSm

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceMd

                            Rectangle {
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 40
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: (catTplCard.isInstalled || catTplCard.status === "update-available")
                                    ? Tokens.surfaceAccentWarm
                                    : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: catTplCard.status === "update-available"
                                    ? Tokens.outlineActive
                                    : Tokens.outlineSubtle

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: catTplCard.modelData.icon || "pixel-palette"
                                    crisp: String(icon).startsWith("pixel-")
                                    iconSize: 18
                                    flat: true
                                    iconColor: (catTplCard.isInstalled || catTplCard.status === "update-available")
                                        ? Tokens.accent
                                        : Tokens.textMuted
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 3

                                Flow {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        text: catTplCard.modelData.name || catTplCard.tplId
                                        customSize: Tokens.fontBody
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                    }

                                    Rectangle {
                                        implicitWidth: catVerLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ThemedText {
                                            id: catVerLbl

                                            anchors.centerIn: parent
                                            text: catTplCard.status === "update-available" && catTplCard.installedVersion !== ""
                                                ? ("v" + catTplCard.installedVersion + " → v" + catTplCard.remoteVersion)
                                                : ("v" + catTplCard.remoteVersion)
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: catStatusLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: catTplCard.status === "update-available" ? Tokens.surfaceAccentWarm : Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: catTplCard.status === "update-available" ? Tokens.outlineActive : Tokens.outlineSubtle

                                        ThemedText {
                                            id: catStatusLbl

                                            anchors.centerIn: parent
                                            text: catTplCard.status === "update-available"
                                                ? "Update"
                                                : (catTplCard.isInstalled ? "Installed" : "Available")
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: catTplCard.status === "update-available" ? Tokens.accent : Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        visible: String(catTplCard.modelData.category || "") !== ""
                                        implicitWidth: catCatLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ThemedText {
                                            id: catCatLbl

                                            anchors.centerIn: parent
                                            text: String(catTplCard.modelData.category || "")
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        visible: catTplCard.hasRequires && Boolean(catTplCard.modelData.appDetected)
                                        implicitWidth: catDetLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surfaceAccentWarm
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineActive

                                        ThemedText {
                                            id: catDetLbl

                                            anchors.centerIn: parent
                                            text: "App detected"
                                            customSize: Tokens.fontMicro
                                            font.weight: Font.Bold
                                            color: Tokens.accent
                                        }
                                    }

                                    Rectangle {
                                        visible: Boolean(catTplCard.modelData.overridesBuiltin)
                                        implicitWidth: catOvLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surfaceAccentComplementary
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.accentComplementary

                                        ThemedText {
                                            id: catOvLbl

                                            anchors.centerIn: parent
                                            text: "Overrides built-in"
                                            customSize: Tokens.fontMicro
                                            font.weight: Font.Bold
                                            color: Tokens.accentComplementary
                                        }
                                    }

                                    Rectangle {
                                        visible: catTplCard.hasScriptHooks
                                        implicitWidth: catHookLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.dangerTint
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.dangerBorder

                                        ThemedText {
                                            id: catHookLbl

                                            anchors.centerIn: parent
                                            text: "Runs hook script"
                                            customSize: Tokens.fontMicro
                                            font.weight: Font.Bold
                                            color: Tokens.danger
                                        }
                                    }

                                    ThemedText {
                                        visible: String(catTplCard.modelData.author || "") !== ""
                                        text: "by " + String(catTplCard.modelData.author || "")
                                        customSize: Tokens.fontMicro + 1
                                        color: Tokens.textMuted
                                    }
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    visible: String(catTplCard.modelData.description || "") !== ""
                                    text: String(catTplCard.modelData.description || "")
                                    customSize: Tokens.fontCaption
                                    color: Tokens.textMuted
                                    wrapMode: Text.WordWrap
                                }
                            }

                            VeyraButton {
                                visible: !catTplCard.isInstalled
                                variant: "primary"
                                implicitHeight: 32
                                enabled: !catTplCard.actionsDisabled
                                text: catTplCard.isBusy && studio.templateCatalogBusyAction === "install"
                                    ? "Installing…"
                                    : "Install"
                                onClicked: studio.runTemplateCatalogAction("install", catTplCard.tplId)
                            }

                            VeyraButton {
                                visible: catTplCard.status === "update-available"
                                variant: "primary"
                                implicitHeight: 32
                                enabled: !catTplCard.actionsDisabled
                                text: catTplCard.isBusy && studio.templateCatalogBusyAction === "update"
                                    ? "Updating…"
                                    : "Update"
                                onClicked: studio.runTemplateCatalogAction("update", catTplCard.tplId)
                            }

                            VeyraButton {
                                visible: catTplCard.isInstalled
                                variant: "danger"
                                implicitHeight: 32
                                enabled: !catTplCard.actionsDisabled
                                text: catTplCard.isBusy && studio.templateCatalogBusyAction === "uninstall"
                                    ? "Removing…"
                                    : "Uninstall"
                                onClicked: studio.runTemplateCatalogAction("uninstall", catTplCard.tplId)
                            }
                        }

                        // Script hook note / consent toggle
                        Rectangle {
                            visible: catTplCard.hasScriptHooks
                            Layout.fillWidth: true
                            implicitHeight: catHookRow.implicitHeight + Tokens.spaceXs * 2
                            radius: Tokens.radiusSm
                            color: (catTplCard.isInstalled && catTplCard.scriptHooksAllowed) ? Tokens.surface1 : Tokens.dangerTint
                            border.width: Tokens.outlineWidth
                            border.color: (catTplCard.isInstalled && catTplCard.scriptHooksAllowed) ? Tokens.outlineSubtle : Tokens.dangerBorder

                            RowLayout {
                                id: catHookRow

                                anchors.fill: parent
                                anchors.margins: Tokens.spaceXs
                                spacing: Tokens.spaceSm

                                ThemedText {
                                    Layout.fillWidth: true
                                    text: catTplCard.isInstalled
                                        ? (catTplCard.scriptHooksAllowed
                                            ? "Hook scripts allowed for this template."
                                            : "Hook scripts disabled by default. Toggle to allow execution on apply/undo.")
                                        : "Includes optional hook scripts (disabled by default after install until you opt in)."
                                    customSize: Tokens.fontMicro + 1
                                    color: (catTplCard.isInstalled && catTplCard.scriptHooksAllowed) ? Tokens.textMuted : Tokens.danger
                                    wrapMode: Text.WordWrap
                                }

                                VeyraSwitch {
                                    visible: catTplCard.isInstalled
                                    checked: catTplCard.scriptHooksAllowed
                                    enabled: !studio.appTemplateActionRunning
                                    accessibleName: "Allow hook scripts for " + String(catTplCard.modelData.name || catTplCard.tplId)
                                    onToggled: (checked) => studio.setAppTemplateScriptHooks(catTplCard.modelData, checked)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
