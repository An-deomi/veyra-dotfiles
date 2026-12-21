import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: delegateRoot

    property string itemText: ""
    property string itemId: ""
    property string itemFullLine: ""
    property bool isImg: false
    property bool isCurrent: false
    property bool isDeletingAnim: false
    property bool isPinned: false
    property bool isPinnedSnapshot: false
    property string pinnedText: ""
    readonly property string parsedColorHex: {
        if (isImg)
            return "";
        const raw = String(itemText || "").trim();
        if (/^#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(raw))
            return raw;
        const m = /^rgba?\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})(?:\s*,\s*[0-9.]+)?\s*\)$/i.exec(raw);
        if (m) {
            const r = Math.max(0, Math.min(255, parseInt(m[1], 10)));
            const g = Math.max(0, Math.min(255, parseInt(m[2], 10)));
            const b = Math.max(0, Math.min(255, parseInt(m[3], 10)));
            const h = function(n) { return n.toString(16).padStart(2, "0"); };
            return "#" + h(r) + h(g) + h(b);
        }
        return "";
    }
    readonly property real baseHeight: isImg ? 112 : 48

    signal copyRequested(string itemId, string pinnedText, bool isPinnedSnapshot)
    signal pinRequested(string itemId, string itemText, string itemFullLine, bool isImage)
    signal deleteRequested(string fullLine)

    function startDeleteAnimation() {
        if (isDeletingAnim)
            return ;

        isDeletingAnim = true;
    }

    width: ListView.view ? ListView.view.width : 400
    height: isDeletingAnim ? 0 : baseHeight
    z: isDeletingAnim ? 1 : 2
    clip: true
    opacity: isDeletingAnim ? 0 : 1

    Item {
        id: delegateContent

        anchors.fill: parent
        x: delegateRoot.isDeletingAnim ? 36 : 0
        scale: delegateRoot.isDeletingAnim ? 0.94 : 1
        transformOrigin: Item.Center

        Rectangle {
            x: 0
            y: Tokens.buttonShadowOffset
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
            visible: hoverHandler.hovered && !delegateRoot.isCurrent && !delegateRoot.isDeletingAnim
        }

        Rectangle {
            x: 0
            y: cardTap.pressed ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.surface1
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong
            visible: hoverHandler.hovered && !delegateRoot.isCurrent && !delegateRoot.isDeletingAnim

            Behavior on y {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }
        }

        RowLayout {
            readonly property int _rowPressShift: (hoverHandler.hovered && !delegateRoot.isCurrent && !delegateRoot.isDeletingAnim && cardTap.pressed) ? Tokens.pressShiftY : 0

            anchors.fill: parent
            anchors.leftMargin: Constants.sizeLg
            anchors.rightMargin: Constants.sizeLg
            anchors.topMargin: _rowPressShift
            anchors.bottomMargin: Tokens.buttonShadowOffset - _rowPressShift
            spacing: Constants.sizeLg

            Behavior on anchors.topMargin {
                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
            }

            Behavior on anchors.bottomMargin {
                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
            }

            // Live hex / rgb color swatch preview
            Item {
                visible: !delegateRoot.isImg && delegateRoot.parsedColorHex !== ""
                Layout.preferredWidth: 22
                Layout.preferredHeight: 22
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    x: 2
                    y: 2
                    width: 20
                    height: 20
                    radius: Tokens.radiusXs
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    width: 20
                    height: 20
                    radius: Tokens.radiusXs
                    color: delegateRoot.parsedColorHex !== "" ? delegateRoot.parsedColorHex : "transparent"
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineStrong
                }
            }

            ThemedText {
                text: delegateRoot.itemText
                color: delegateRoot.isCurrent ? Theme.accent : Theme.fg
                font.bold: delegateRoot.isCurrent
                customSize: Constants.sizeMd
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                elide: Text.ElideRight
                visible: !delegateRoot.isImg
                scale: delegateRoot.isCurrent ? 1.02 : 1
                transformOrigin: Item.Left

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animNormal
                    }

                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutQuint
                    }

                }

            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 90
                Layout.alignment: Qt.AlignVCenter
                visible: delegateRoot.isImg
                radius: Tokens.radiusSm
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle
                clip: true

                Image {
                    id: clipThumb

                    anchors.fill: parent
                    anchors.margins: Constants.size2Xs
                    fillMode: Image.PreserveAspectFit
                    horizontalAlignment: Image.AlignLeft
                    source: delegateRoot.isImg && delegateRoot.itemId ? ("file://" + XdgPaths.cacheDir + "/clipboard-images/" + delegateRoot.itemId + ".png") : ""
                    asynchronous: true
                    cache: true
                    smooth: true
                    mipmap: true
                }

            }

            SvgIconButton {
                icon: delegateRoot.isPinned ? "pixel-star-filled" : "pixel-star"
                crisp: true
                iconColor: delegateRoot.isPinned ? Tokens.accent : Tokens.textMuted
                hoverColor: Tokens.accent
                iconSize: Constants.sizeMd
                flat: true
                visible: !delegateRoot.isImg
                Layout.alignment: Qt.AlignVCenter
                enabled: !delegateRoot.isDeletingAnim
                onClicked: delegateRoot.pinRequested(delegateRoot.itemId, delegateRoot.itemText, delegateRoot.itemFullLine, delegateRoot.isImg)
            }

            SvgIconButton {
                icon: "pixel-trash"
                crisp: true
                iconColor: Tokens.textMuted
                hoverColor: Tokens.danger
                iconSize: Constants.sizeMd
                flat: true
                visible: !delegateRoot.isPinnedSnapshot
                Layout.alignment: Qt.AlignVCenter
                enabled: !delegateRoot.isDeletingAnim
                onClicked: delegateRoot.startDeleteAnimation()
            }

        }

        HoverHandler {
            id: hoverHandler

            enabled: !delegateRoot.isDeletingAnim
        }

        TapHandler {
            id: cardTap

            enabled: !delegateRoot.isDeletingAnim
            onTapped: delegateRoot.copyRequested(delegateRoot.itemId, delegateRoot.pinnedText, delegateRoot.isPinnedSnapshot)
        }

        Behavior on x {
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }

        }

        Behavior on scale {
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }

        }

    }

    Behavior on height {
        NumberAnimation {
            duration: Constants.animFast + 30
            easing.type: Easing.InOutCubic
            onRunningChanged: {
                if (!running && delegateRoot.isDeletingAnim)
                    delegateRoot.deleteRequested(delegateRoot.itemFullLine);

            }
        }

    }

    Behavior on opacity {
        NumberAnimation {
            duration: Constants.animFast
            easing.type: Easing.OutQuad
        }

    }

}
