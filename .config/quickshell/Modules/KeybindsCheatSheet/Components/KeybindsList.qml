import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components

ColumnLayout {
    id: rightFlick

    required property var keybindsRoot
    property var currentBinds: []

    property var groupedBinds: {
        let groups = [];
        let currentGroup = null;
        for (let i = 0; i < currentBinds.length; i++) {
            let item = currentBinds[i];
            if (item.is_subheader) {
                if (currentGroup !== null && currentGroup.binds.length > 0)
                    groups.push(currentGroup);

                currentGroup = {
                    "name": item.name,
                    "binds": []
                };
            } else {
                if (currentGroup === null)
                    currentGroup = {
                        "name": "General",
                        "binds": []
                    };

                currentGroup.binds.push(item);
            }
        }
        if (currentGroup !== null && currentGroup.binds.length > 0)
            groups.push(currentGroup);

        return groups;
    }

    signal editRequested(var data)
    signal deleteRequested(var data)
    signal toggleDisabledRequested(var data)
    signal resetRequested(var data)

    function setAllCollapsed(collapsed) {
        bindsContainer.setAllCollapsed(collapsed);
    }

    spacing: 0

    AppContainer {
        id: bindsContainer

        Layout.fillWidth: true
        Layout.fillHeight: true
        contentPadding: Constants.sizeLg
        maxContentWidth: 1080

        // Top 4-tile interactive KPI bento strip
        GridLayout {
            Layout.fillWidth: true
            columns: width >= 720 ? 4 : 2
            columnSpacing: Constants.sizeMd
            rowSpacing: Constants.sizeMd

            BentoStatTile {
                icon: "pixel-keyboard"
                label: "ACTIVE BINDS"
                value: String(keybindsRoot.activeKeybinds)
                detail: keybindsRoot.totalKeybinds + " total configured"
                active: keybindsRoot.filterMode === "all"
                clickable: true
                onClicked: keybindsRoot.filterMode = "all"
            }

            BentoStatTile {
                icon: "pixel-plus"
                label: "CUSTOM"
                value: String(keybindsRoot.customKeybinds)
                detail: "User commands"
                active: keybindsRoot.filterMode === "custom"
                clickable: true
                onClicked: keybindsRoot.filterMode = (keybindsRoot.filterMode === "custom" ? "all" : "custom")
            }

            BentoStatTile {
                icon: "pixel-sliders"
                label: "MODIFIED"
                value: String(keybindsRoot.modifiedKeybinds)
                detail: "Rebound or overridden"
                active: keybindsRoot.filterMode === "modified"
                clickable: true
                onClicked: keybindsRoot.filterMode = (keybindsRoot.filterMode === "modified" ? "all" : "modified")
            }

            BentoStatTile {
                icon: "pixel-eye-off"
                label: "DISABLED"
                value: String(keybindsRoot.disabledKeybinds)
                detail: "Suppressed built-ins"
                active: keybindsRoot.filterMode === "disabled"
                attention: keybindsRoot.disabledKeybinds > 0 && keybindsRoot.filterMode === "disabled"
                clickable: true
                onClicked: keybindsRoot.filterMode = (keybindsRoot.filterMode === "disabled" ? "all" : "disabled")
            }
        }

        // Inline dismissible status / reload banner
        BentoCard {
            visible: keybindsRoot.statusBannerText !== ""
            attention: keybindsRoot.statusBannerError
            emphasized: !keybindsRoot.statusBannerError
            contentPadding: Constants.sizeSm + 2
            showHeaderDivider: false

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                SvgIcon {
                    icon: keybindsRoot.statusBannerError ? "pixel-info" : "pixel-check"
                    iconSize: 16
                    flat: true
                    iconColor: keybindsRoot.statusBannerError ? Tokens.danger : Tokens.accent
                    Layout.alignment: Qt.AlignVCenter
                }

                ThemedText {
                    Layout.fillWidth: true
                    text: keybindsRoot.statusBannerText
                    customSize: Constants.sizeXs + 1
                    font.weight: Font.DemiBold
                    color: keybindsRoot.statusBannerError ? Tokens.danger : Tokens.textPrimary
                    wrapMode: Text.WordWrap
                }

                SvgIconButton {
                    icon: "pixel-close"
                    iconSize: 13
                    padding: Constants.size2Xs
                    flat: true
                    iconColor: Theme.muted
                    hoverColor: Theme.fg
                    onClicked: keybindsRoot.clearStatusBanner()
                }
            }
        }

        Repeater {
            model: rightFlick.groupedBinds

            AppGroup {
                title: modelData.name || "General"
                icon: keybindsRoot.categoryIcon(modelData.name)
                badge: (modelData.binds ? modelData.binds.length : 0) + " binds"
                showBadge: true
                showDividers: true
                rowGap: Constants.sizeXs
                expanded: true

                Repeater {
                    model: modelData.binds

                    KeybindItem {
                        Layout.fillWidth: true
                        uiElements: modelData.uiElements || []
                        defaultKeys: modelData.defaultKeys || []
                        desc: modelData.desc || ""
                        command: modelData.command || ""
                        custom: modelData.custom === true
                        editable: modelData.editable !== false
                        modified: modelData.modified === true
                        disabled: modelData.disabled === true
                        bindData: modelData
                        onEditRequested: (data) => rightFlick.editRequested(data)
                        onDeleteRequested: (data) => rightFlick.deleteRequested(data)
                        onToggleDisabledRequested: (data) => rightFlick.toggleDisabledRequested(data)
                        onResetRequested: (data) => rightFlick.resetRequested(data)
                    }
                }
            }
        }

        // Empty state card
        BentoCard {
            visible: currentBinds.length === 0
            eyebrow: "NO RESULTS"
            title: keybindsRoot.searchText.trim() !== ""
                ? "No matching shortcuts"
                : (keybindsRoot.filterMode !== "all" ? "No shortcuts in this filter" : "No keybinds loaded")
            subtitle: keybindsRoot.searchText.trim() !== "" || keybindsRoot.filterMode !== "all"
                ? "Try clearing your search or switching back to All shortcuts."
                : "Add a custom shortcut or reload Hyprland keybinds."
            icon: "pixel-keyboard"

            headerActions: [
                VeyraButton {
                    visible: keybindsRoot.searchText.trim() !== "" || keybindsRoot.filterMode !== "all"
                    text: "Clear filters"
                    onClicked: {
                        keybindsRoot.searchText = "";
                        keybindsRoot.filterMode = "all";
                    }
                },
                VeyraButton {
                    variant: "primary"
                    text: "+ Add Shortcut"
                    onClicked: keybindsRoot.openNewShortcut()
                }
            ]
        }
    }
}
