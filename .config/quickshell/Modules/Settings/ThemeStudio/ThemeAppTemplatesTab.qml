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

    readonly property int filteredActiveCount: {
        let count = 0;
        const arr = studio.filteredInstalledTemplates || [];
        for (let i = 0; i < arr.length; i++) {
            if (arr[i] && arr[i].enabled)
                count++;
        }
        return count;
    }

    subTabKey: "templates"
    visible: studio.activeSubTab === "templates"

    // ── Inner Sub-Tab Bar ───────────────────────────────────────────────────────
    Card {
        Layout.columnSpan: templatesGrid.columns
        Layout.fillWidth: true
        implicitHeight: innerTabBar.implicitHeight + Tokens.spaceSm * 2 + Tokens.buttonShadowOffset
        contentPadding: Tokens.spaceSm
        cardRadius: Tokens.radiusMd
        shadowOffset: Tokens.buttonShadowOffset
        backgroundColor: Tokens.surface2
        borderColor: Tokens.outlineSubtle

        RowLayout {
            id: innerTabBar

            anchors.fill: parent
            spacing: Tokens.spaceXs

            VeyraButton {
                implicitHeight: 30
                variant: templatesGrid.studio.appTemplatesSubTab === "installed" ? "primary" : "ghost"
                text: "Installed (" + templatesGrid.studio.appTemplates.length + ")"
                onClicked: templatesGrid.studio.appTemplatesSubTab = "installed"
            }

            VeyraButton {
                implicitHeight: 30
                variant: templatesGrid.studio.appTemplatesSubTab === "catalog" ? "primary" : "ghost"
                text: templatesGrid.studio.templateCatalogLoaded
                    ? ("Catalog (" + templatesGrid.studio.templateCatalogItems.length + ")")
                    : "Catalog"
                onClicked: templatesGrid.studio.appTemplatesSubTab = "catalog"
            }

            VeyraButton {
                implicitHeight: 30
                variant: templatesGrid.studio.appTemplatesSubTab === "import" ? "primary" : "ghost"
                text: templatesGrid.studio.importedAppTemplates.length > 0
                    ? ("Import (" + templatesGrid.studio.importedAppTemplates.length + ")")
                    : "Import"
                onClicked: templatesGrid.studio.appTemplatesSubTab = "import"
            }

            Item { Layout.fillWidth: true }

            VeyraButton {
                visible: templatesGrid.studio.appTemplatesSubTab !== "catalog"
                variant: "ghost"
                implicitHeight: 30
                text: "Open Folder"
                onClicked: templatesGrid.studio.openTemplatesFolder()
            }

            VeyraButton {
                visible: templatesGrid.studio.appTemplatesSubTab !== "catalog"
                variant: "ghost"
                implicitHeight: 30
                text: "Refresh"
                enabled: !templatesGrid.studio.appTemplateListRunning
                onClicked: templatesGrid.studio.reloadAppTemplates()
            }

            VeyraButton {
                visible: templatesGrid.studio.appTemplatesSubTab === "catalog"
                variant: "primary"
                implicitHeight: 30
                text: templatesGrid.studio.templateCatalogLoading
                    ? "Loading…"
                    : (templatesGrid.studio.templateCatalogLoaded ? "Refresh" : "Browse Catalog")
                enabled: !templatesGrid.studio.templateCatalogLoading && templatesGrid.studio.templateCatalogBusyId === ""
                onClicked: templatesGrid.studio.fetchTemplateCatalog()
            }
        }
    }

    // ── View 1: Installed (Default Daily View) ──────────────────────────────────
    ColumnLayout {
        Layout.columnSpan: templatesGrid.columns
        Layout.fillWidth: true
        visible: templatesGrid.studio.appTemplatesSubTab === "installed"
        spacing: Tokens.spaceSm

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceXs

            VeyraButton {
                implicitHeight: 28
                variant: templatesGrid.studio.appTemplateSourceFilter === "all" ? "primary" : "secondary"
                text: "All (" + templatesGrid.studio.appTemplates.length + ")"
                onClicked: templatesGrid.studio.appTemplateSourceFilter = "all"
            }

            VeyraButton {
                implicitHeight: 28
                variant: templatesGrid.studio.appTemplateSourceFilter === "builtin" ? "primary" : "secondary"
                text: "Built-in (" + templatesGrid.studio.builtinAppTemplates.length + ")"
                onClicked: templatesGrid.studio.appTemplateSourceFilter = "builtin"
            }

            VeyraButton {
                implicitHeight: 28
                variant: templatesGrid.studio.appTemplateSourceFilter === "community" ? "primary" : "secondary"
                text: "Community (" + templatesGrid.studio.communityAppTemplates.length + ")"
                onClicked: templatesGrid.studio.appTemplateSourceFilter = "community"
            }

            Item { Layout.fillWidth: true }

            ThemedText {
                text: templatesGrid.filteredActiveCount + " / " + templatesGrid.studio.filteredInstalledTemplates.length + " active"
                customSize: Tokens.fontMicro + 1
                font.family: Tokens.displayFontFamily
                color: Tokens.textMuted
            }
        }

        ThemedText {
            Layout.fillWidth: true
            visible: templatesGrid.studio.appTemplateStatus !== ""
            text: templatesGrid.studio.appTemplateStatus
            customSize: Tokens.fontCaption
            color: Tokens.accent
            wrapMode: Text.WordWrap
        }

        GridLayout {
            id: installedGrid

            Layout.fillWidth: true
            visible: templatesGrid.studio.filteredInstalledTemplates.length > 0
            columns: width >= 760 ? 2 : 1
            columnSpacing: Tokens.spaceSm
            rowSpacing: Tokens.spaceSm

            Repeater {
                model: templatesGrid.studio.filteredInstalledTemplates

                delegate: ThemeAppTemplateCard {
                    required property var modelData

                    studio: templatesGrid.studio
                    templateData: modelData
                    selected: templatesGrid.studio.selectedConfigTemplateId === String(modelData.id || "")
                    onConfigureClicked: {
                        const tid = String(modelData.id || "");
                        templatesGrid.studio.selectedConfigTemplateId =
                            (templatesGrid.studio.selectedConfigTemplateId === tid) ? "" : tid;
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            visible: templatesGrid.studio.filteredInstalledTemplates.length === 0
            implicitHeight: installedEmptyTxt.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
            contentPadding: Tokens.spaceMd
            cardRadius: Tokens.radiusMd
            shadowOffset: Tokens.buttonShadowOffset
            backgroundColor: Tokens.surface2
            borderColor: Tokens.outlineSubtle

            ThemedText {
                id: installedEmptyTxt

                anchors.fill: parent
                text: "No templates match the selected filter."
                customSize: Tokens.fontCaption
                color: Tokens.textMuted
            }
        }

        // Single shared full-width Configuration Drawer below the 2-column grid
        Card {
            id: configDrawer

            readonly property var tpl: templatesGrid.studio.selectedConfigTemplate
            readonly property var mappingSlots: tpl ? Object.keys(tpl.defaultMappings || {}).sort() : []
            readonly property int overrideCount: tpl ? Object.keys(tpl.overrides || {}).length : 0
            readonly property bool hasScriptHooks: Boolean(tpl && tpl.hasScriptHooks)
            readonly property bool scriptHooksAllowed: Boolean(tpl && tpl.scriptHooksAllowed)

            visible: tpl !== null
            Layout.fillWidth: true
            implicitHeight: configDrawerCol.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
            contentPadding: Tokens.spaceMd
            cardRadius: Tokens.radiusMd
            shadowOffset: Tokens.buttonShadowOffset
            backgroundColor: Tokens.surface1
            borderColor: Tokens.outlineActive

            ColumnLayout {
                id: configDrawerCol

                anchors.fill: parent
                spacing: Tokens.spaceSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceSm

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        ThemedText {
                            text: configDrawer.tpl
                                ? ("Configure: " + String(configDrawer.tpl.name || configDrawer.tpl.id || ""))
                                : ""
                            customSize: Constants.sizeSm
                            font.weight: Font.Bold
                            color: Tokens.textPrimary
                        }

                        ThemedText {
                            visible: configDrawer.tpl !== null
                            text: configDrawer.tpl
                                ? (String(configDrawer.tpl.summary || "")
                                    + (configDrawer.tpl.version && !configDrawer.tpl.builtin ? (" · v" + configDrawer.tpl.version) : "")
                                    + (configDrawer.tpl.author ? (" · by " + configDrawer.tpl.author) : ""))
                                : ""
                            customSize: Tokens.fontMicro + 1
                            color: Tokens.textMuted
                            elide: Text.ElideRight
                        }
                    }

                    VeyraButton {
                        visible: configDrawer.overrideCount > 0
                        variant: "danger"
                        implicitHeight: 28
                        text: "Reset Overrides"
                        enabled: !templatesGrid.studio.appTemplateActionRunning
                        onClicked: {
                            if (configDrawer.tpl)
                                templatesGrid.studio.resetAppTemplateMappings(configDrawer.tpl);
                        }
                    }

                    VeyraButton {
                        variant: "ghost"
                        implicitHeight: 28
                        text: "Close"
                        onClicked: templatesGrid.studio.selectedConfigTemplateId = ""
                    }
                }

                // Per-template script hook consent toggle (only shown inside drawer)
                Rectangle {
                    visible: configDrawer.hasScriptHooks
                    Layout.fillWidth: true
                    implicitHeight: drawerHookRow.implicitHeight + Tokens.spaceSm * 2
                    radius: Tokens.radiusSm
                    color: configDrawer.scriptHooksAllowed ? Tokens.surface2 : Tokens.dangerTint
                    border.width: Tokens.outlineWidth
                    border.color: configDrawer.scriptHooksAllowed ? Tokens.outlineSubtle : Tokens.dangerBorder

                    RowLayout {
                        id: drawerHookRow

                        anchors.fill: parent
                        anchors.margins: Tokens.spaceSm
                        spacing: Tokens.spaceSm

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            ThemedText {
                                text: "Allow hook scripts"
                                customSize: Constants.sizeXs + 1
                                font.weight: Font.Bold
                                color: configDrawer.scriptHooksAllowed ? Tokens.textPrimary : Tokens.danger
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: configDrawer.scriptHooksAllowed
                                    ? "Enabled: this template's hook scripts run on apply/undo."
                                    : "Disabled by default for safety. Toggle on to allow this template's hook scripts to run."
                                customSize: Tokens.fontMicro + 1
                                color: configDrawer.scriptHooksAllowed ? Tokens.textMuted : Tokens.danger
                                wrapMode: Text.WordWrap
                            }
                        }

                        VeyraSwitch {
                            checked: configDrawer.scriptHooksAllowed
                            enabled: !templatesGrid.studio.appTemplateActionRunning
                            accessibleName: "Allow hook scripts"
                            onToggled: (checked) => {
                                if (configDrawer.tpl)
                                    templatesGrid.studio.setAppTemplateScriptHooks(configDrawer.tpl, checked);
                            }
                        }
                    }
                }

                // Color Token Overrides grid
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: configDrawer.mappingSlots.length > 0
                    spacing: Tokens.spaceXs

                    ThemedText {
                        text: "Color Token Overrides"
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: width >= 540 ? 2 : 1
                        columnSpacing: Tokens.spaceSm
                        rowSpacing: Tokens.spaceXs

                        Repeater {
                            model: configDrawer.mappingSlots

                            delegate: RowLayout {
                                id: slotRow

                                required property string modelData
                                readonly property string effectiveToken: (configDrawer.tpl && configDrawer.tpl.effectiveMappings && configDrawer.tpl.effectiveMappings[modelData])
                                    ? configDrawer.tpl.effectiveMappings[modelData]
                                    : ((configDrawer.tpl && configDrawer.tpl.defaultMappings && configDrawer.tpl.defaultMappings[modelData]) || modelData)

                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: 1
                                spacing: Tokens.spaceXs

                                Rectangle {
                                    Layout.preferredWidth: 14
                                    Layout.preferredHeight: 14
                                    radius: 4
                                    color: templatesGrid.studio.previewColorForToken(slotRow.effectiveToken)
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineContrast
                                }

                                ThemedText {
                                    Layout.preferredWidth: 130
                                    text: slotRow.modelData
                                    customSize: Constants.sizeXs + 1
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                }

                                ComboBox {
                                    Layout.fillWidth: true
                                    implicitHeight: 28
                                    model: templatesGrid.studio.paletteTokens
                                    currentIndex: Math.max(0, templatesGrid.studio.paletteTokens.indexOf(slotRow.effectiveToken))
                                    onActivated: (idx) => {
                                        const chosen = templatesGrid.studio.paletteTokens[idx];
                                        if (configDrawer.tpl && chosen && chosen !== slotRow.effectiveToken)
                                            templatesGrid.studio.setAppTemplateMapping(configDrawer.tpl, slotRow.modelData, chosen);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ── View 2: Catalog (Strictly On-Demand) ────────────────────────────────────
    ColumnLayout {
        Layout.columnSpan: templatesGrid.columns
        Layout.fillWidth: true
        visible: templatesGrid.studio.appTemplatesSubTab === "catalog"
        spacing: Tokens.spaceSm

        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            ThemedText {
                Layout.fillWidth: true
                text: templatesGrid.studio.templateCatalogNote !== ""
                    ? templatesGrid.studio.templateCatalogNote
                    : "On-demand catalog from An-deomi/veyra-templates — zero background polling."
                customSize: Tokens.fontCaption
                color: templatesGrid.studio.templateCatalogNote !== "" ? Tokens.accent : Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }

        // Category filter pills
        Flow {
            Layout.fillWidth: true
            visible: templatesGrid.studio.templateCatalogLoaded && templatesGrid.studio.templateCatalogItems.length > 0
            spacing: Tokens.spaceXs

            Repeater {
                model: templatesGrid.catalogCategories

                delegate: VeyraButton {
                    required property string modelData

                    implicitHeight: 28
                    variant: templatesGrid.studio.templateCatalogCategory === modelData ? "primary" : "secondary"
                    text: modelData === "all" ? "All" : modelData
                    onClicked: templatesGrid.studio.templateCatalogCategory = modelData
                }
            }
        }

        Card {
            Layout.fillWidth: true
            visible: templatesGrid.studio.templateCatalogError !== ""
            implicitHeight: tplCatErrText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
            backgroundColor: Tokens.surface2
            borderColor: Tokens.danger
            cardRadius: Tokens.radiusMd
            shadowOffset: Tokens.buttonShadowOffset
            contentPadding: Tokens.spaceMd

            ThemedText {
                id: tplCatErrText

                anchors.fill: parent
                text: templatesGrid.studio.templateCatalogError
                customSize: Tokens.fontCaption
                color: Tokens.danger
                wrapMode: Text.WordWrap
            }
        }

        Card {
            Layout.fillWidth: true
            visible: !templatesGrid.studio.templateCatalogLoaded && !templatesGrid.studio.templateCatalogLoading && templatesGrid.studio.templateCatalogError === ""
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
            visible: templatesGrid.studio.templateCatalogLoaded && !templatesGrid.studio.templateCatalogLoading && templatesGrid.filteredCatalogItems.length === 0 && templatesGrid.studio.templateCatalogError === ""
            implicitHeight: tplCatEmptyText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
            backgroundColor: Tokens.surface2
            cardRadius: Tokens.radiusMd
            shadowOffset: Tokens.buttonShadowOffset
            contentPadding: Tokens.spaceMd

            ThemedText {
                id: tplCatEmptyText

                anchors.fill: parent
                text: templatesGrid.studio.templateCatalogItems.length === 0
                    ? "No templates were returned by the catalog."
                    : "No catalog templates match category '" + templatesGrid.studio.templateCatalogCategory + "'."
                customSize: Tokens.fontCaption
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }
        }

        GridLayout {
            Layout.fillWidth: true
            visible: templatesGrid.filteredCatalogItems.length > 0
            columns: width >= 760 ? 2 : 1
            columnSpacing: Tokens.spaceSm
            rowSpacing: Tokens.spaceSm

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
                    readonly property bool isBusy: templatesGrid.studio.templateCatalogBusyId === catTplCard.tplId
                    readonly property bool actionsDisabled: templatesGrid.studio.templateCatalogLoading || templatesGrid.studio.templateCatalogBusyId !== ""
                    readonly property bool hasRequires: {
                        const req = modelData.requires;
                        if (!req)
                            return false;
                        const p = Array.isArray(req.paths) ? req.paths.length : 0;
                        const b = Array.isArray(req.binaries) ? req.binaries.length : 0;
                        return (p + b) > 0;
                    }
                    readonly property bool hasScriptHooks: Boolean(modelData.hasScriptHooks)

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    implicitHeight: catTplCol.implicitHeight + Tokens.spaceSm * 2 + Tokens.buttonShadowOffset
                    contentPadding: Tokens.spaceSm
                    cardRadius: Tokens.radiusMd
                    shadowOffset: Tokens.buttonShadowOffset
                    backgroundColor: Tokens.surface2
                    borderColor: catTplCard.status === "update-available" ? Tokens.outlineActive : Tokens.outlineSubtle

                    ColumnLayout {
                        id: catTplCol

                        anchors.fill: parent
                        spacing: Tokens.spaceXs

                        // Row 1: icon + title + version + status
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceSm

                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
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
                                    iconSize: 14
                                    flat: true
                                    iconColor: (catTplCard.isInstalled || catTplCard.status === "update-available")
                                        ? Tokens.accent
                                        : Tokens.textMuted
                                }
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: String(catTplCard.modelData.name || catTplCard.tplId)
                                customSize: Constants.sizeSm
                                font.weight: Font.Bold
                                color: Tokens.textPrimary
                                maximumLineCount: 1
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                implicitWidth: catVerLbl.implicitWidth + 8
                                implicitHeight: 17
                                radius: Tokens.radiusSm
                                color: Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineSubtle

                                ThemedText {
                                    id: catVerLbl

                                    anchors.centerIn: parent
                                    text: catTplCard.status === "update-available" && catTplCard.installedVersion !== ""
                                        ? ("v" + catTplCard.installedVersion + "→" + catTplCard.remoteVersion)
                                        : ("v" + catTplCard.remoteVersion)
                                    customSize: Tokens.fontMicro
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    color: Tokens.textMuted
                                }
                            }

                            Rectangle {
                                implicitWidth: catStatusLbl.implicitWidth + 8
                                implicitHeight: 17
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
                        }

                        // Row 2: concise badges (no duplicate hook switch here)
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            Rectangle {
                                visible: String(catTplCard.modelData.category || "") !== ""
                                implicitWidth: catCatLbl.implicitWidth + 10
                                implicitHeight: 17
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
                                implicitHeight: 17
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
                                implicitHeight: 17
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
                                implicitHeight: 17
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

                            Item { Layout.fillWidth: true }
                        }

                        // Row 3: 2-line elided description
                        ThemedText {
                            Layout.fillWidth: true
                            text: String(catTplCard.modelData.description || "")
                            customSize: Tokens.fontCaption
                            color: Tokens.textMuted
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                        }

                        Item { Layout.fillHeight: true }

                        // Row 4: author + actions
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceXs

                            ThemedText {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: String(catTplCard.modelData.author || "") !== ""
                                    ? ("by " + String(catTplCard.modelData.author || ""))
                                    : ""
                                customSize: Tokens.fontMicro + 1
                                color: Tokens.textMuted
                                elide: Text.ElideRight
                            }

                            VeyraButton {
                                visible: !catTplCard.isInstalled
                                variant: "primary"
                                implicitHeight: 28
                                enabled: !catTplCard.actionsDisabled
                                text: catTplCard.isBusy && templatesGrid.studio.templateCatalogBusyAction === "install"
                                    ? "Installing…"
                                    : "Install"
                                onClicked: templatesGrid.studio.runTemplateCatalogAction("install", catTplCard.tplId)
                            }

                            VeyraButton {
                                visible: catTplCard.status === "update-available"
                                variant: "primary"
                                implicitHeight: 28
                                enabled: !catTplCard.actionsDisabled
                                text: catTplCard.isBusy && templatesGrid.studio.templateCatalogBusyAction === "update"
                                    ? "Updating…"
                                    : "Update"
                                onClicked: templatesGrid.studio.runTemplateCatalogAction("update", catTplCard.tplId)
                            }

                            VeyraButton {
                                visible: catTplCard.isInstalled
                                variant: "danger"
                                implicitHeight: 28
                                enabled: !catTplCard.actionsDisabled
                                text: catTplCard.isBusy && templatesGrid.studio.templateCatalogBusyAction === "uninstall"
                                    ? "Removing…"
                                    : "Uninstall"
                                onClicked: templatesGrid.studio.runTemplateCatalogAction("uninstall", catTplCard.tplId)
                            }
                        }
                    }
                }
            }
        }
    }

    // ── View 3: Import (Manual URL / Local File Importer) ───────────────────────
    ColumnLayout {
        Layout.columnSpan: templatesGrid.columns
        Layout.fillWidth: true
        visible: templatesGrid.studio.appTemplatesSubTab === "import"
        spacing: Tokens.spaceSm

        AppGroup {
            Layout.fillWidth: true
            title: "Manual Template Import"
            icon: "pixel-folder"
            badge: "GitHub + local"
            summary: templatesGrid.studio.importedAppTemplates.length + " imported"
            collapsible: false
            showDividers: false

            ThemedText {
                Layout.fillWidth: true
                text: "Import Noctalia community templates or a standalone local file. Imports start disabled and script hooks are blocked on untrusted imports. Catalog-managed templates are managed under the Catalog tab."
                customSize: Tokens.fontCaption
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                VeyraTextField {
                    Layout.fillWidth: true
                    enabled: !templatesGrid.studio.importTemplateActionRunning
                    text: templatesGrid.studio.importTemplateSource
                    onTextChanged: templatesGrid.studio.importTemplateSource = text
                    placeholderText: "GitHub template-folder URL or local path"
                    showSubmitHint: false
                }

                VeyraButton {
                    implicitHeight: 34
                    text: "File"
                    enabled: !templatesGrid.studio.importTemplateActionRunning
                    onClicked: templatesGrid.studio.openImportTemplateFileDialog()
                }

                VeyraButton {
                    implicitHeight: 34
                    text: "Folder"
                    enabled: !templatesGrid.studio.importTemplateActionRunning
                    onClicked: templatesGrid.studio.openImportTemplateFolderDialog()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                VeyraTextField {
                    Layout.fillWidth: true
                    enabled: !templatesGrid.studio.importTemplateActionRunning
                    text: templatesGrid.studio.importTemplateName
                    onTextChanged: templatesGrid.studio.importTemplateName = text
                    placeholderText: "Name (optional — auto-detected)"
                    showSubmitHint: false
                }

                VeyraTextField {
                    Layout.fillWidth: true
                    enabled: !templatesGrid.studio.importTemplateActionRunning
                    text: templatesGrid.studio.importTemplateOutput
                    onTextChanged: templatesGrid.studio.importTemplateOutput = text
                    placeholderText: "Output path (standalone file only)"
                    showSubmitHint: false
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                BusyIndicator {
                    visible: templatesGrid.studio.importTemplateActionRunning
                        && templatesGrid.studio.importTemplateActionMode === "import"
                    running: visible
                    implicitWidth: 26
                    implicitHeight: 26
                    Accessible.name: "Importing template"
                }

                VeyraButton {
                    variant: "primary"
                    implicitHeight: 32
                    text: templatesGrid.studio.importTemplateActionRunning && templatesGrid.studio.importTemplateActionMode === "import"
                        ? (templatesGrid.studio.importTemplateSource.trim().startsWith("http") ? "Downloading…" : "Importing…")
                        : "Import Template"
                    enabled: !templatesGrid.studio.importTemplateActionRunning
                    onClicked: templatesGrid.studio.importManualTemplate()
                }

                Item { Layout.fillWidth: true }

                ThemedText {
                    text: templatesGrid.studio.importedAppTemplates.length + " imported"
                    customSize: Tokens.fontMicro + 1
                    font.family: Tokens.displayFontFamily
                    color: Tokens.textMuted
                }
            }

            ThemedText {
                Layout.fillWidth: true
                text: templatesGrid.studio.importTemplateStatus
                color: Tokens.textMuted
                customSize: Tokens.fontCaption
                wrapMode: Text.WordWrap
            }
        }

        AppGroup {
            Layout.fillWidth: true
            title: "Imported Templates"
            icon: "pixel-apps"
            summary: templatesGrid.studio.importedAppTemplates.length + " manual"
            collapsible: false
            showDividers: false

            ThemedText {
                Layout.fillWidth: true
                visible: templatesGrid.studio.importedAppTemplates.length === 0
                text: "No manually imported or legacy templates found. Catalog templates from veyra-templates are managed under the Catalog tab."
                customSize: Tokens.fontCaption
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: templatesGrid.studio.importedAppTemplates.length > 0
                spacing: Tokens.spaceXs

                Repeater {
                    model: templatesGrid.studio.importedAppTemplates

                    delegate: Card {
                        id: impTplCard

                        required property var modelData
                        readonly property string tplId: String(modelData.id || "")

                        Layout.fillWidth: true
                        implicitHeight: impTplRow.implicitHeight + Tokens.spaceSm * 2 + Tokens.buttonShadowOffset
                        contentPadding: Tokens.spaceSm
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: Boolean(modelData.enabled) ? Tokens.outlineActive : Tokens.outlineSubtle

                        RowLayout {
                            id: impTplRow

                            anchors.fill: parent
                            spacing: Tokens.spaceSm

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        text: String(impTplCard.modelData.name || impTplCard.tplId)
                                        customSize: Constants.sizeSm
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: impBadgeLbl.implicitWidth + 10
                                        implicitHeight: 17
                                        radius: Tokens.radiusSm
                                        color: Tokens.surfaceAccentComplementary
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.accentComplementary

                                        ThemedText {
                                            id: impBadgeLbl

                                            anchors.centerIn: parent
                                            text: "Imported"
                                            customSize: Tokens.fontMicro
                                            font.weight: Font.Bold
                                            color: Tokens.accentComplementary
                                        }
                                    }
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    text: String(impTplCard.modelData.summary || "Imported color template")
                                    customSize: Tokens.fontMicro + 1
                                    color: Tokens.textMuted
                                    elide: Text.ElideRight
                                }
                            }

                            VeyraSwitch {
                                checked: Boolean(impTplCard.modelData.enabled)
                                enabled: !templatesGrid.studio.importTemplateActionRunning
                                accessibleName: "Toggle " + String(impTplCard.modelData.name || impTplCard.tplId)
                                onToggled: (checked) => templatesGrid.studio.toggleImportedTemplate(impTplCard.tplId, checked)
                            }

                            VeyraButton {
                                implicitHeight: 28
                                text: "Preview"
                                enabled: !templatesGrid.studio.importTemplateActionRunning
                                onClicked: templatesGrid.studio.previewImportedTemplate(impTplCard.tplId)
                            }

                            VeyraButton {
                                implicitHeight: 28
                                text: "Restore"
                                enabled: !templatesGrid.studio.importTemplateActionRunning
                                onClicked: templatesGrid.studio.restoreImportedTemplate(impTplCard.tplId)
                            }

                            VeyraButton {
                                variant: "danger"
                                implicitHeight: 28
                                text: "Remove"
                                enabled: !templatesGrid.studio.importTemplateActionRunning
                                onClicked: templatesGrid.studio.removeImportedTemplate(impTplCard.tplId)
                            }
                        }
                    }
                }
            }
        }
    }
}
