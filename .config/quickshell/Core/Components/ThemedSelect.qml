import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

SettingRowTemplate {
    id: root

    property alias customSize: root.labelSize
    property var model: []
    property int currentIndex: 0
    property int comboWidth: 160
    property bool autoFitWidth: true
    property string fallbackText: "Auto"
    property var iconMap: ({
    })
    property var textMap: ({
    })
    property bool searchable: false
    property int defaultIndex: -1
    property var _filteredModel: root.model

    readonly property int computedComboWidth: {
        if (!root.autoFitWidth || !root.model || root.model.length === 0)
            return root.comboWidth;
        let maxChars = 0;
        for (let i = 0; i < root.model.length; i++) {
            const raw = String(root.model[i]);
            const label = (root.textMap && root.textMap[raw]) ? String(root.textMap[raw]) : raw;
            if (label.length > maxChars)
                maxChars = label.length;
        }
        const estimated = Math.round(maxChars * 7.6 * SettingsService.fontScale) + 46;
        return Math.max(root.comboWidth, Math.min(250, estimated));
    }

    signal activated(int index)

    function resetToDefault() {
        if (root.defaultIndex >= 0 && root.currentIndex !== root.defaultIndex)
            root.activated(root.defaultIndex);
    }

    function closePopup() {
        if (internalCombo && internalCombo.popup && internalCombo.popup.visible)
            internalCombo.popup.close();

    }

    onVisibleChanged: {
        if (!visible)
            closePopup();

    }

    ComboBox {
        id: internalCombo

        function updateIndex() {
            if (root.searchable && root.model) {
                let activeStr = root.model[root.currentIndex];
                let idx = root._filteredModel.indexOf(activeStr);
                internalCombo.currentIndex = Math.max(0, idx);
            } else {
                internalCombo.currentIndex = root.currentIndex;
            }
        }

        z: 10
        opacity: root.enabled ? 1 : 0.5
        activeFocusOnTab: root.enabled
        Accessible.role: Accessible.ComboBox
        Accessible.name: root.label || root.fallbackText
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        implicitWidth: root.computedComboWidth
        width: (root.isStacked || !root.hasText)
            ? Math.max(0, root.width)
            : (root.width > 0 ? Math.min(root.computedComboWidth, Math.max(110, root.availableControlWidth)) : root.computedComboWidth)
        implicitHeight: Math.max(36, Constants.size3Xl)

        ToolTip.text: internalCombo.displayText
        ToolTip.visible: internalCombo.hovered && !internalCombo.popup.visible && internalCombo.displayText !== ""
        ToolTip.delay: 450

        model: root.searchable ? root._filteredModel : root.model
        onActivated: (index) => {
            if (root.searchable) {
                let selectedItem = root._filteredModel[index];
                let originalIndex = root.model.indexOf(selectedItem);
                if (originalIndex !== -1)
                    root.activated(originalIndex);

            } else {
                root.activated(index);
            }
        }
        Keys.onUpPressed: (event) => {
            event.accepted = true;
        }
        Keys.onDownPressed: (event) => {
            event.accepted = true;
        }
        Component.onCompleted: {
            internalCombo.updateIndex();
        }

        Connections {
            function onCurrentIndexChanged() {
                Qt.callLater(internalCombo.updateIndex);
            }

            function onModelChanged() {
                Qt.callLater(internalCombo.updateIndex);
            }

            function on_FilteredModelChanged() {
                if (root.searchable)
                    Qt.callLater(internalCombo.updateIndex);

            }

            target: root
        }

        Connections {
            function onModelChanged() {
                Qt.callLater(internalCombo.updateIndex);
            }

            target: internalCombo
        }

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        indicator: SvgIcon {
            x: internalCombo.width - width - 10
            y: Math.round((Math.max(0, internalCombo.height - 2) - height) / 2) + (internalCombo.down ? Tokens.pressShiftY : 0)
            flat: true
            icon: "pixel-chevron-down"
            crisp: true
            iconSize: 13
            iconColor: internalCombo.popup.visible ? Tokens.accent : Tokens.textMuted
            rotation: internalCombo.popup.visible ? 180 : 0

            Behavior on y {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }

            }

            Behavior on rotation {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutBack
                }

            }

            Behavior on iconColor {
                ColorAnimation {
                    duration: Constants.animFast
                }

            }

        }

        contentItem: RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 30
            anchors.bottomMargin: 2
            spacing: Constants.sizeXs

            transform: Translate {
                y: internalCombo.down ? Tokens.pressShiftY : 0

                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.pressDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }

            ThemedText {
                Layout.fillWidth: true
                text: {
                    let txt = root.searchable && root.model ? root.model[root.currentIndex] : internalCombo.displayText;
                    if (!txt)
                        return root.fallbackText;

                    if (root.textMap && typeof txt === "string" && root.textMap[txt] !== undefined)
                        return root.textMap[txt];

                    return txt.split('-').map((word) => {
                        return word.charAt(0).toUpperCase() + word.slice(1);
                    }).join('-');
                }
                font.weight: Font.DemiBold
                customSize: root.customSize
                color: internalCombo.popup.visible ? Tokens.accent : Tokens.textPrimary
                elide: Text.ElideRight
                verticalAlignment: Text.AlignVCenter

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }

                }

            }

        }

        background: Item {
            // Hard-offset Neo-Cartoon shadow (contained within ComboBox height)
            Rectangle {
                visible: root.enabled
                x: 0
                y: 2
                width: parent.width
                height: Math.max(0, parent.height - 2)
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                x: 0
                y: internalCombo.down ? Tokens.pressShiftY : 0
                width: parent.width
                height: Math.max(0, parent.height - 2)
                color: internalCombo.down || internalCombo.popup.visible
                    ? Tokens.surfaceAccentWarm
                    : (internalCombo.hovered ? Tokens.surface2 : Tokens.surface1)
                radius: Tokens.radiusMd
                border.width: Tokens.outlineWidth
                border.color: (internalCombo.popup.visible || internalCombo.activeFocus)
                    ? Tokens.focusRing
                    : (internalCombo.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.pressDuration
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }
                }
            }

        }

        popup: Popup {
            width: internalCombo.width
            implicitHeight: Math.min(contentItem.implicitHeight + topPadding + bottomPadding, 204)
            topPadding: Constants.sizeXs
            leftPadding: Constants.sizeXs
            rightPadding: Constants.sizeXs + 4
            bottomPadding: Constants.sizeXs + 4
            onAboutToShow: {
                if (root.searchable) {
                    popupSearchInput.text = "";
                    popupSearchInput.forceActiveFocus();
                }
                popupListView.updateCurrentIndex();
            }
            onClosed: {
                if (root.searchable)
                    root._filteredModel = root.model;

            }
            transformOrigin: Item.Top

            enter: Transition {
                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Constants.animFast
                }

                NumberAnimation {
                    property: "scale"
                    from: 0.95
                    to: 1
                    duration: Constants.animNormal
                    easing.type: Easing.OutBack
                }

            }

            exit: Transition {
                NumberAnimation {
                    property: "opacity"
                    from: 1
                    to: 0
                    duration: Constants.animFast
                }

                NumberAnimation {
                    property: "scale"
                    from: 1
                    to: 0.95
                    duration: Constants.animFast
                    easing.type: Easing.InCubic
                }

            }

            contentItem: ColumnLayout {
                spacing: Constants.sizeXs

                VeyraTextField {
                    id: popupSearchInput

                    Layout.fillWidth: true
                    Layout.preferredHeight: Constants.size3Xl
                    visible: root.searchable
                    placeholderText: "Search..."
                    customSize: Constants.sizeSm
                    onTextEdited: {
                        if (root.searchable) {
                            let query = text.toLowerCase();
                            if (query === "")
                                root._filteredModel = root.model;
                            else
                                root._filteredModel = root.model.filter((item) => {
                                return typeof item === "string" && item.toLowerCase().includes(query);
                            });
                            popupListView.currentIndex = 0;
                        }
                    }
                    Keys.onUpPressed: (event) => {
                        if (popupListView.currentIndex > 0)
                            popupListView.currentIndex--;

                        event.accepted = true;
                    }
                    Keys.onDownPressed: (event) => {
                        if (popupListView.currentIndex < popupListView.count - 1)
                            popupListView.currentIndex++;

                        event.accepted = true;
                    }
                    Keys.onReturnPressed: (event) => {
                        if (popupListView.currentIndex >= 0 && popupListView.currentIndex < root._filteredModel.length) {
                            let selectedItem = root._filteredModel[popupListView.currentIndex];
                            let originalIndex = root.model.indexOf(selectedItem);
                            if (originalIndex !== -1)
                                root.activated(originalIndex);

                            internalCombo.popup.close();
                        }
                        event.accepted = true;
                    }
                }

                ListView {
                    id: popupListView

                    function updateCurrentIndex() {
                        if (root.searchable && root._filteredModel) {
                            let activeStr = root.model[root.currentIndex];
                            let idx = root._filteredModel.indexOf(activeStr);
                            popupListView.currentIndex = idx !== -1 ? idx : 0;
                        } else {
                            popupListView.currentIndex = internalCombo.currentIndex;
                        }
                    }

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredHeight: contentHeight
                    clip: true
                    spacing: Constants.size3Xs
                    model: internalCombo.delegateModel

                    ScrollIndicator.vertical: ScrollIndicator {
                    }

                }

            }

            background: Item {
                Rectangle {
                    x: Tokens.cardShadowOffset
                    y: Tokens.cardShadowOffset
                    width: Math.max(0, parent.width - Tokens.cardShadowOffset)
                    height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.rightMargin: Tokens.cardShadowOffset
                    anchors.bottomMargin: Tokens.cardShadowOffset
                    color: Tokens.surface0
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineStrong
                    radius: Tokens.radiusMd
                }
            }

        }

        delegate: ItemDelegate {
            id: delegateItem

            width: ListView.view.width
            height: Constants.size3Xl

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            background: Rectangle {
                anchors.fill: parent
                radius: Tokens.radiusSm
                color: popupListView.currentIndex === index
                    ? Tokens.surfaceAccentWarm
                    : (delegateItem.hovered || delegateItem.down ? Tokens.surface2 : "transparent")
                border.width: popupListView.currentIndex === index ? Tokens.outlineWidth : 0
                border.color: Tokens.outlineActive

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }

                }

            }

            contentItem: RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Constants.sizeMd
                anchors.rightMargin: Constants.sizeMd
                spacing: Constants.sizeXs

                ThemedText {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.fillHeight: true
                    elide: Text.ElideRight
                    text: {
                        if (typeof modelData !== "string")
                            return "";

                        if (root.textMap && root.textMap[modelData] !== undefined)
                            return root.textMap[modelData];

                        return modelData.split('-').map((word) => {
                            return word.charAt(0).toUpperCase() + word.slice(1);
                        }).join('-');
                    }
                    font.bold: popupListView.currentIndex === index
                    customSize: root.customSize
                    color: popupListView.currentIndex === index || delegateItem.hovered ? Theme.accent : Theme.fg
                    verticalAlignment: Text.AlignVCenter
                }

            }

        }

    }

}
