import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    default property alias content: contentLayout.data
    property alias stickyHeader: stickyHeaderSlot.data
    property string activeSubTab: ""
    property string pageTitle: ""
    property string pageDescription: ""
    property string pageIcon: ""
    property int contentPadding: Constants.sizeLg
    // Settings pages read better as one column of a bounded width: at a wide
    // window the old full-bleed cards put the label and its control hundreds of
    // pixels apart. The column stays centred and shrinks on narrow windows.
    property int maxContentWidth: 1080

    function resetScroll() {
        flickable.contentY = 0;
    }

    // Fold or unfold every AppGroup on this page (headers call this).
    function setAllCollapsed(collapsed) {
        _setGroupsCollapsed(contentLayout, collapsed);
    }

    function _setGroupsCollapsed(node, collapsed) {
        if (!node || !node.children)
            return;
        for (let i = 0; i < node.children.length; i++) {
            let child = node.children[i];
            if (!child)
                continue;
            if (child.collapsible !== undefined && child.expanded !== undefined && !child.flat) {
                if (child.collapsible)
                    child.expanded = !collapsed;
            } else {
                _setGroupsCollapsed(child, collapsed);
            }
        }
    }

    // A search result was clicked: scroll the row into view and flash it.
    // Pages are rebuilt when the tab changes, so this also runs from a poll
    // timer until the requested label exists on the page.
    function applyPendingFocus() {
        let label = AppState.pendingSettingLabel;
        if (label === "")
            return false;
        let subTab = AppState.pendingSettingSubTab;
        if (subTab !== "" && root.activeSubTab !== "" && root.activeSubTab !== subTab)
            root.activeSubTab = subTab;
        let target = root.findControl(label, AppState.pendingSettingGroup);
        if (!target)
            return false;
        AppState.pendingSettingLabel = "";
        AppState.pendingSettingGroup = "";
        AppState.pendingSettingSubTab = "";
        root.revealControl(target);
        return true;
    }

    function findControl(label, group) {
        let matches = [];
        root.collectControls(contentLayout, label, matches);
        if (matches.length === 0)
            return null;
        for (let i = 0; i < matches.length; i++) {
            let node = matches[i].parent;
            while (node && node !== flickable.contentItem) {
                if (node.title !== undefined && node.title === group)
                    return matches[i];
                node = node.parent;
            }
        }
        return matches[0];
    }

    function collectControls(item, label, found) {
        if (!item || item === highlightRing)
            return;
        if (item.label !== undefined && item.label === label)
            found.push(item);
        let kids = item.children || [];
        for (let i = 0; i < kids.length; i++)
            root.collectControls(kids[i], label, found);
    }

    function revealControl(target) {
        // Switch any parent sub-tab and open any folded group the row lives in.
        let node = target.parent;
        while (node && node !== flickable.contentItem) {
            if (node.subTabKey !== undefined && node.subTabKey !== "" && root.activeSubTab !== node.subTabKey)
                root.activeSubTab = node.subTabKey;
            if (node.collapsible !== undefined && node.expanded !== undefined)
                node.expanded = true;
            node = node.parent;
        }
        scrollTimer.target = target;
        scrollTimer.restart();
    }

    property int pendingAttempts: 0

    Connections {
        target: AppState

        function onPendingSettingLabelChanged() {
            root.pendingAttempts = 0;
        }
    }

    Timer {
        interval: 150
        repeat: true
        running: AppState.pendingSettingLabel !== "" && root.pendingAttempts < 20

        onTriggered: {
            if (root.applyPendingFocus())
                root.pendingAttempts = 0;
            else
                root.pendingAttempts += 1;
        }
    }

    Timer {
        id: scrollTimer

        property var target: null

        interval: 100

        onTriggered: {
            if (!target)
                return;
            // Content positions are only final after sub-tab visibility & group expand settle.
            let pos = target.mapToItem(flickable.contentItem, 0, 0);
            let maxY = Math.max(0, flickable.contentHeight - flickable.height);
            flickable.contentY = Math.max(0, Math.min(maxY, pos.y - flickable.height / 3));
            Qt.callLater(() => root.showHighlight(target));
        }
    }

    function showHighlight(target) {
        if (!target || target.height <= 0)
            return;
        // The ring lives in scrollHost, outside the Flickable, so coordinates
        // are clipped to the scrollable viewport rather than bleeding onto stickyHeader.
        let pos = target.mapToItem(scrollHost, 0, 0);
        const minX = flickable.x + 2;
        const maxRight = flickable.x + flickable.width - 2;
        const left = Math.max(minX, pos.x - 6);
        const right = Math.min(maxRight, pos.x + target.width + 6);
        highlightRing.x = left;
        highlightRing.y = pos.y - 3;
        highlightRing.width = Math.max(24, right - left);
        highlightRing.height = target.height + 6;
        highlightAnim.restart();
    }

    Layout.fillWidth: true
    Layout.fillHeight: true

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Optional sticky sub-tab header bar pinned above the scroll area
        Item {
            id: stickyHeaderWrap

            visible: stickyHeaderSlot.children.length > 0
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: visible ? (stickyHeaderSlot.implicitHeight + Constants.sizeMd + Constants.sizeSm + Tokens.outlineWidth) : 0

            Rectangle {
                anchors.fill: parent
                color: Tokens.surface0
            }

            ColumnLayout {
                id: stickyHeaderSlot

                width: Math.min(parent.width - root.contentPadding * 2, root.maxContentWidth)
                x: Math.round((parent.width - width) / 2)
                anchors.top: parent.top
                anchors.topMargin: Constants.sizeMd
                spacing: Tokens.spaceSm
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Tokens.outlineWidth
                color: Tokens.outlineSubtle
            }
        }

        Item {
            id: scrollHost

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Flickable {
                id: flickable

                anchors.fill: parent
                anchors.leftMargin: root.contentPadding
                anchors.rightMargin: root.contentPadding
                anchors.topMargin: stickyHeaderWrap.visible ? Constants.sizeMd : root.contentPadding
                anchors.bottomMargin: root.contentPadding
                clip: true
                interactive: true
                contentWidth: width
                contentHeight: mainCard.implicitHeight + Constants.sizeXl

                ColumnLayout {
                    id: mainCard

                    width: Math.min(flickable.width, root.maxContentWidth)
                    x: Math.round((flickable.width - width) / 2)
                    spacing: Constants.sizeLg

                    ColumnLayout {
                        id: contentLayout

                        Layout.fillWidth: true
                        spacing: Constants.sizeLg
                    }
                }

                ScrollBar.vertical: VeyraScrollBar {
                    parent: scrollHost
                    anchors.top: flickable.top
                    anchors.bottom: flickable.bottom
                    anchors.right: flickable.right
                }
            }

            // Flashes around the row a search result scrolled to.
            Rectangle {
                id: highlightRing

                visible: false
                color: "transparent"
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive
                radius: Tokens.radiusSm
                opacity: 0
                z: 100

                SequentialAnimation {
                    id: highlightAnim

                    PropertyAction { target: highlightRing; property: "opacity"; value: 0 }
                    PropertyAction { target: highlightRing; property: "visible"; value: true }
                    NumberAnimation { target: highlightRing; property: "opacity"; to: 1; duration: 150 }
                    PauseAnimation { duration: 1500 }
                    NumberAnimation { target: highlightRing; property: "opacity"; to: 0; duration: 450 }
                    PropertyAction { target: highlightRing; property: "visible"; value: false }
                }
            }
        }
    }
}
