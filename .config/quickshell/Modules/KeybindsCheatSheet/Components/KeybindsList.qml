import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

ColumnLayout {
    // searchField moved to parent
    // ThemedSearchBar moved to parent

    id: rightFlick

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

    signal searchRequested(string text)
    signal editRequested(var data)
    signal deleteRequested(var data)

    function focusSearch() {
    }

    function setAllCollapsed(collapsed) {
        bindsContainer.setAllCollapsed(collapsed);
    }

    spacing: 0

    AppContainer {
        id: bindsContainer

        Layout.fillWidth: true
        Layout.fillHeight: true
        contentPadding: 0

        Repeater {
            model: rightFlick.groupedBinds

            AppGroup {
                title: modelData.name || "General"
                icon: "keyboard"
                badge: (modelData.binds ? modelData.binds.length : 0) + " binds"
                showBadge: true
                expanded: true

                Repeater {
                    model: modelData.binds

                    KeybindItem {
                        Layout.fillWidth: true
                        uiElements: modelData.uiElements || []
                        desc: modelData.desc || ""
                        custom: modelData.custom === true
                        bindData: modelData
                        onEditRequested: (data) => rightFlick.editRequested(data)
                        onDeleteRequested: (data) => rightFlick.deleteRequested(data)
                    }

                }

            }

        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: 300
            visible: currentBinds.length === 0

            GhostEmptyState {
                anchors.centerIn: parent
                text: "No keybinds loaded"
                isAnimating: currentBinds.length === 0
            }

        }

    }

}
