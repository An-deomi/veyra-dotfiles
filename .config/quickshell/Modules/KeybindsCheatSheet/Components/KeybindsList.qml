import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components

Item {
    id: rightFlick

    required property var keybindsRoot
    property var currentBinds: []
    property var collapsedGroups: ({})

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

    readonly property var flatRows: {
        let rows = [];
        const groups = groupedBinds;
        const collapsedMap = collapsedGroups || {};
        for (let gi = 0; gi < groups.length; gi++) {
            const g = groups[gi];
            const isCollapsed = Boolean(collapsedMap[g.name]);
            rows.push({
                "rowType": "groupHeader",
                "groupName": g.name || "General",
                "bindCount": g.binds ? g.binds.length : 0,
                "collapsed": isCollapsed,
                "isFirstGroup": gi === 0
            });
            if (!isCollapsed && g.binds && g.binds.length > 0) {
                for (let bi = 0; bi < g.binds.length; bi++) {
                    rows.push({
                        "rowType": "bind",
                        "bind": g.binds[bi],
                        "showTopDivider": bi > 0
                    });
                }
                rows.push({
                    "rowType": "groupFooter"
                });
            }
        }
        return rows;
    }

    signal editRequested(var data)
    signal deleteRequested(var data)
    signal toggleDisabledRequested(var data)
    signal resetRequested(var data)

    function setAllCollapsed(collapsed) {
        if (!collapsed) {
            collapsedGroups = ({});
            return;
        }
        let next = {};
        const groups = groupedBinds;
        for (let i = 0; i < groups.length; i++)
            next[groups[i].name || "General"] = true;
        collapsedGroups = next;
    }

    function toggleGroup(groupName) {
        const key = groupName || "General";
        let next = Object.assign({}, collapsedGroups || {});
        if (next[key])
            delete next[key];
        else
            next[key] = true;
        collapsedGroups = next;
    }

    function resetScroll() {
        bindsListView.positionViewAtBeginning();
    }

    Component {
        id: groupHeaderComponent

        Item {
            id: headerItem

            property var rowData: ({})

            readonly property int topGap: (rowData && rowData.isFirstGroup) ? 0 : Constants.sizeLg
            readonly property bool isCollapsed: Boolean(rowData && rowData.collapsed)
            readonly property int cardWidth: Math.max(0, width - Tokens.cardShadowOffset)
            readonly property int bodyHeight: Math.max(48, headerRow.implicitHeight + Constants.sizeMd * 2)

            x: bindsListView.contentColX
            width: bindsListView.contentColWidth
            implicitHeight: topGap + bodyHeight + (isCollapsed ? Tokens.cardShadowOffset : 0)

            // Hard-offset card shadow
            Rectangle {
                x: Tokens.cardShadowOffset
                y: headerItem.topGap + Tokens.cardShadowOffset
                width: headerItem.cardWidth
                height: headerItem.isCollapsed
                    ? headerItem.bodyHeight
                    : Math.max(0, headerItem.bodyHeight - Tokens.cardShadowOffset)
                topLeftRadius: Tokens.radiusLg
                topRightRadius: Tokens.radiusLg
                bottomLeftRadius: headerItem.isCollapsed ? Tokens.radiusLg : 0
                bottomRightRadius: headerItem.isCollapsed ? Tokens.radiusLg : 0
                color: Tokens.cardShadowColor
            }

            // Card header body
            Rectangle {
                id: headerCard

                x: 0
                y: headerItem.topGap
                width: headerItem.cardWidth
                height: headerItem.bodyHeight
                topLeftRadius: Tokens.radiusLg
                topRightRadius: Tokens.radiusLg
                bottomLeftRadius: headerItem.isCollapsed ? Tokens.radiusLg : 0
                bottomRightRadius: headerItem.isCollapsed ? Tokens.radiusLg : 0
                color: headerMouse.containsMouse ? Tokens.surface2 : Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: headerItem.isCollapsed
                    ? (headerMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)
                    : Tokens.outlineStrong

                Behavior on color { ColorAnimation { duration: Constants.animFast } }

                // Mask bottom border when expanded so bind rows connect seamlessly
                Rectangle {
                    visible: !headerItem.isCollapsed
                    x: Tokens.outlineWidth
                    anchors.bottom: parent.bottom
                    width: Math.max(0, parent.width - Tokens.outlineWidth * 2)
                    height: Tokens.outlineWidth
                    color: headerCard.color
                }

                // Inner divider below header when expanded
                Rectangle {
                    visible: !headerItem.isCollapsed
                    x: Constants.sizeLg
                    anchors.bottom: parent.bottom
                    width: Math.max(0, parent.width - Constants.sizeLg * 2)
                    height: Tokens.outlineWidth
                    radius: 1
                    color: Tokens.outlineSubtle
                }

                MouseArea {
                    id: headerMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (headerItem.rowData && headerItem.rowData.groupName)
                            rightFlick.toggleGroup(headerItem.rowData.groupName);
                    }
                }

                RowLayout {
                    id: headerRow

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Constants.sizeLg
                    anchors.rightMargin: Constants.sizeLg
                    spacing: Constants.sizeSm

                    Rectangle {
                        readonly property bool chipActive: !headerItem.isCollapsed

                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        radius: Tokens.radiusSm
                        color: chipActive ? Tokens.surfaceAccentWarm : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: chipActive ? Tokens.outlineActive : Tokens.outlineSubtle

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: headerItem.rowData ? rightFlick.keybindsRoot.categoryIcon(headerItem.rowData.groupName) : "pixel-keyboard"
                            crisp: true
                            iconSize: 15
                            flat: true
                            iconColor: parent.chipActive
                                ? Tokens.accent
                                : (headerMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                        }
                    }

                    ThemedText {
                        text: (headerItem.rowData && headerItem.rowData.groupName) ? headerItem.rowData.groupName : "General"
                        customSize: Constants.sizeMd
                        font.family: Tokens.displayFontFamily
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        radius: Tokens.radiusSm
                        implicitWidth: badgeLbl.implicitWidth + Constants.sizeSm * 2 + 2
                        implicitHeight: 22
                        color: Tokens.surfaceAccentWarm
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        ThemedText {
                            id: badgeLbl

                            anchors.centerIn: parent
                            text: ((headerItem.rowData && headerItem.rowData.bindCount) ? headerItem.rowData.bindCount : 0) + " binds"
                            customSize: Constants.sizeXs + 1
                            font.family: Tokens.displayFontFamily
                            color: Tokens.accent
                            font.weight: Font.Bold
                            font.features: ({ "tnum": 1 })
                        }
                    }

                    SvgIcon {
                        icon: "pixel-chevron-down"
                        crisp: true
                        iconSize: 15
                        flat: true
                        iconColor: headerMouse.containsMouse ? Tokens.accent : Tokens.textMuted
                        rotation: headerItem.isCollapsed ? -90 : 0
                        Layout.alignment: Qt.AlignVCenter

                        Behavior on rotation {
                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: bindRowComponent

        Item {
            id: bindRow

            property var rowData: ({})

            readonly property var bind: (rowData && rowData.bind) ? rowData.bind : ({})
            readonly property bool showTopDivider: Boolean(rowData && rowData.showTopDivider)
            readonly property int cardWidth: Math.max(0, width - Tokens.cardShadowOffset)
            readonly property int itemTopY: showTopDivider ? (Constants.sizeXs * 2 + 1) : Constants.sizeMd

            x: bindsListView.contentColX
            width: bindsListView.contentColWidth
            implicitHeight: itemTopY + bindItem.implicitHeight

            // Continuous right-edge shadow strip
            Rectangle {
                x: bindRow.cardWidth
                y: 0
                width: Tokens.cardShadowOffset
                height: parent.height
                color: Tokens.cardShadowColor
            }

            // Card fill
            Rectangle {
                x: 0
                y: 0
                width: bindRow.cardWidth
                height: parent.height
                color: Tokens.surface1
            }

            // Left & right card borders
            Rectangle {
                x: 0
                y: 0
                width: Tokens.outlineWidth
                height: parent.height
                color: Tokens.outlineStrong
            }

            Rectangle {
                x: Math.max(0, bindRow.cardWidth - Tokens.outlineWidth)
                y: 0
                width: Tokens.outlineWidth
                height: parent.height
                color: Tokens.outlineStrong
            }

            Divider {
                visible: bindRow.showTopDivider
                x: Constants.sizeLg
                y: Constants.sizeXs
                width: Math.max(0, bindRow.cardWidth - Constants.sizeLg * 2)
            }

            KeybindItem {
                id: bindItem

                x: Constants.sizeLg
                y: bindRow.itemTopY
                width: Math.max(0, bindRow.cardWidth - Constants.sizeLg * 2)
                uiElements: bindRow.bind.uiElements || []
                defaultKeys: bindRow.bind.defaultKeys || []
                desc: bindRow.bind.desc || ""
                command: bindRow.bind.command || ""
                custom: bindRow.bind.custom === true
                editable: bindRow.bind.editable !== false
                modified: bindRow.bind.modified === true
                disabled: bindRow.bind.disabled === true
                bindData: bindRow.bind
                onEditRequested: (data) => rightFlick.editRequested(data)
                onDeleteRequested: (data) => rightFlick.deleteRequested(data)
                onToggleDisabledRequested: (data) => rightFlick.toggleDisabledRequested(data)
                onResetRequested: (data) => rightFlick.resetRequested(data)
            }
        }
    }

    Component {
        id: groupFooterComponent

        Item {
            id: footerItem

            property var rowData: ({})

            readonly property int cardWidth: Math.max(0, width - Tokens.cardShadowOffset)
            readonly property int bodyHeight: Constants.sizeMd

            x: bindsListView.contentColX
            width: bindsListView.contentColWidth
            implicitHeight: bodyHeight + Tokens.cardShadowOffset

            // Top-right continuation of shadow strip above shadow body top edge
            Rectangle {
                x: footerItem.cardWidth
                y: 0
                width: Tokens.cardShadowOffset
                height: Tokens.cardShadowOffset
                color: Tokens.cardShadowColor
            }

            // Rounded bottom shadow
            Rectangle {
                x: Tokens.cardShadowOffset
                y: Tokens.cardShadowOffset
                width: footerItem.cardWidth
                height: footerItem.bodyHeight
                topLeftRadius: 0
                topRightRadius: 0
                bottomLeftRadius: Tokens.radiusLg
                bottomRightRadius: Tokens.radiusLg
                color: Tokens.cardShadowColor
            }

            // Footer cap card body
            Rectangle {
                x: 0
                y: 0
                width: footerItem.cardWidth
                height: footerItem.bodyHeight
                topLeftRadius: 0
                topRightRadius: 0
                bottomLeftRadius: Tokens.radiusLg
                bottomRightRadius: Tokens.radiusLg
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineStrong

                // Mask top border so last bind row connects seamlessly
                Rectangle {
                    x: Tokens.outlineWidth
                    y: 0
                    width: Math.max(0, parent.width - Tokens.outlineWidth * 2)
                    height: Tokens.outlineWidth
                    color: Tokens.surface1
                }
            }
        }
    }

    ListView {
        id: bindsListView

        readonly property int contentColWidth: Math.min(Math.max(0, width - Constants.sizeLg * 2), 1080)
        readonly property int contentColX: Math.round((width - contentColWidth) / 2)

        anchors.fill: parent
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 240
        topMargin: Constants.sizeLg
        bottomMargin: Constants.sizeXl
        model: rightFlick.flatRows

        ScrollBar.vertical: VeyraScrollBar {
            parent: rightFlick
            anchors.top: bindsListView.top
            anchors.bottom: bindsListView.bottom
            anchors.right: bindsListView.right
        }

        header: Item {
            width: bindsListView.width
            height: headerCol.implicitHeight + Constants.sizeLg

            ColumnLayout {
                id: headerCol

                x: bindsListView.contentColX
                width: bindsListView.contentColWidth
                spacing: Constants.sizeLg

                // Top 4-tile interactive KPI bento strip
                GridLayout {
                    Layout.fillWidth: true
                    columns: width >= 720 ? 4 : 2
                    columnSpacing: Constants.sizeMd
                    rowSpacing: Constants.sizeMd

                    BentoStatTile {
                        icon: "pixel-keyboard"
                        label: "ACTIVE BINDS"
                        value: String(rightFlick.keybindsRoot.activeKeybinds)
                        detail: rightFlick.keybindsRoot.totalKeybinds + " total configured"
                        active: rightFlick.keybindsRoot.filterMode === "all"
                        clickable: true
                        onClicked: rightFlick.keybindsRoot.filterMode = "all"
                    }

                    BentoStatTile {
                        icon: "pixel-plus"
                        label: "CUSTOM"
                        value: String(rightFlick.keybindsRoot.customKeybinds)
                        detail: "User commands"
                        active: rightFlick.keybindsRoot.filterMode === "custom"
                        clickable: true
                        onClicked: rightFlick.keybindsRoot.filterMode = (rightFlick.keybindsRoot.filterMode === "custom" ? "all" : "custom")
                    }

                    BentoStatTile {
                        icon: "pixel-sliders"
                        label: "MODIFIED"
                        value: String(rightFlick.keybindsRoot.modifiedKeybinds)
                        detail: "Rebound or overridden"
                        active: rightFlick.keybindsRoot.filterMode === "modified"
                        clickable: true
                        onClicked: rightFlick.keybindsRoot.filterMode = (rightFlick.keybindsRoot.filterMode === "modified" ? "all" : "modified")
                    }

                    BentoStatTile {
                        icon: "pixel-eye-off"
                        label: "DISABLED"
                        value: String(rightFlick.keybindsRoot.disabledKeybinds)
                        detail: "Suppressed built-ins"
                        active: rightFlick.keybindsRoot.filterMode === "disabled"
                        attention: rightFlick.keybindsRoot.disabledKeybinds > 0 && rightFlick.keybindsRoot.filterMode === "disabled"
                        clickable: true
                        onClicked: rightFlick.keybindsRoot.filterMode = (rightFlick.keybindsRoot.filterMode === "disabled" ? "all" : "disabled")
                    }
                }

                // Inline dismissible status / reload banner
                BentoCard {
                    visible: rightFlick.keybindsRoot.statusBannerText !== ""
                    attention: rightFlick.keybindsRoot.statusBannerError
                    emphasized: !rightFlick.keybindsRoot.statusBannerError
                    contentPadding: Constants.sizeSm + 2
                    showHeaderDivider: false

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Constants.sizeSm

                        SvgIcon {
                            icon: rightFlick.keybindsRoot.statusBannerError ? "pixel-info" : "pixel-check"
                            iconSize: 16
                            flat: true
                            iconColor: rightFlick.keybindsRoot.statusBannerError ? Tokens.danger : Tokens.accent
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: rightFlick.keybindsRoot.statusBannerText
                            customSize: Constants.sizeXs + 1
                            font.weight: Font.DemiBold
                            color: rightFlick.keybindsRoot.statusBannerError ? Tokens.danger : Tokens.textPrimary
                            wrapMode: Text.WordWrap
                        }

                        SvgIconButton {
                            icon: "pixel-close"
                            iconSize: 13
                            padding: Constants.size2Xs
                            flat: true
                            iconColor: Theme.muted
                            hoverColor: Theme.fg
                            onClicked: rightFlick.keybindsRoot.clearStatusBanner()
                        }
                    }
                }

                // Loading / Empty state card
                BentoCard {
                    visible: rightFlick.currentBinds.length === 0
                    eyebrow: rightFlick.keybindsRoot.isLoading ? "LOADING" : "NO RESULTS"
                    title: rightFlick.keybindsRoot.isLoading
                        ? "Loading shortcuts…"
                        : (rightFlick.keybindsRoot.searchText.trim() !== ""
                            ? "No matching shortcuts"
                            : (rightFlick.keybindsRoot.filterMode !== "all" ? "No shortcuts in this filter" : "No keybinds loaded"))
                    subtitle: rightFlick.keybindsRoot.isLoading
                        ? "Reading Hyprland bindings and overrides."
                        : (rightFlick.keybindsRoot.searchText.trim() !== "" || rightFlick.keybindsRoot.filterMode !== "all"
                            ? "Try clearing your search or switching back to All shortcuts."
                            : "Add a custom shortcut or reload Hyprland keybinds.")
                    icon: "pixel-keyboard"

                    headerActions: [
                        VeyraButton {
                            visible: !rightFlick.keybindsRoot.isLoading && (rightFlick.keybindsRoot.searchText.trim() !== "" || rightFlick.keybindsRoot.filterMode !== "all")
                            text: "Clear filters"
                            onClicked: {
                                rightFlick.keybindsRoot.searchText = "";
                                rightFlick.keybindsRoot.filterMode = "all";
                            }
                        },
                        VeyraButton {
                            visible: !rightFlick.keybindsRoot.isLoading
                            variant: "primary"
                            text: "+ Add Shortcut"
                            onClicked: rightFlick.keybindsRoot.openNewShortcut()
                        }
                    ]
                }
            }
        }

        delegate: Loader {
            id: rowLoader

            required property var modelData
            required property int index
            readonly property var rowData: modelData

            width: bindsListView.width
            height: item ? item.implicitHeight : (rowData && rowData.rowType === "groupFooter" ? (Constants.sizeMd + Tokens.cardShadowOffset) : 56)
            sourceComponent: {
                if (!rowData)
                    return null;
                if (rowData.rowType === "groupHeader")
                    return groupHeaderComponent;
                if (rowData.rowType === "groupFooter")
                    return groupFooterComponent;
                return bindRowComponent;
            }
            onLoaded: {
                if (item)
                    item.rowData = rowLoader.rowData;
            }
            onRowDataChanged: {
                if (item)
                    item.rowData = rowLoader.rowData;
            }
        }
    }
}
