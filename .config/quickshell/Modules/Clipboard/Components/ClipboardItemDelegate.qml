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
    property int slotIndex: -1
    property bool isImg: false
    property bool isCurrent: false
    property bool isDeletingAnim: false
    property bool isPinned: false
    property bool isPinnedSnapshot: false
    property string pinnedText: ""
    readonly property string slotLabel: slotIndex >= 0 ? ("#" + String(slotIndex + 1).padStart(2, "0")) : "--"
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
    readonly property real baseHeight: isImg ? 96 : 42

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
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
            visible: hoverHandler.hovered && !delegateRoot.isCurrent && !delegateRoot.isDeletingAnim
        }

        Rectangle {
            x: 0
            y: cardTap.pressed ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusSm
            color: Tokens.surface1
            border.width: Tokens.outlineWidth
            border.color: hoverHandler.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle
            visible: !delegateRoot.isCurrent && !delegateRoot.isDeletingAnim

            Behavior on y {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on border.color {
                ColorAnimation { duration: Constants.animFast }
            }
        }

        RowLayout {
            readonly property int _rowPressShift: (hoverHandler.hovered && !delegateRoot.isCurrent && !delegateRoot.isDeletingAnim && cardTap.pressed) ? Tokens.pressShiftY : 0

            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.topMargin: _rowPressShift
            anchors.bottomMargin: Tokens.buttonShadowOffset - _rowPressShift
            spacing: 6

            Behavior on anchors.topMargin {
                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
            }

            Behavior on anchors.bottomMargin {
                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
            }

            // Left RPG / Deck cursor
            ThemedText {
                text: "▸"
                customSize: 9
                font.bold: true
                color: Tokens.accent
                opacity: (delegateRoot.isCurrent || hoverHandler.hovered) ? 1 : 0
                Layout.alignment: Qt.AlignVCenter

                Behavior on opacity {
                    NumberAnimation { duration: Constants.animFast }
                }
            }

            // Framed Slot Number Chip
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: Math.max(28, slotNumText.implicitWidth + 6)
                implicitHeight: 18
                radius: Tokens.radiusXs
                color: Tokens.surface0
                border.width: 1
                border.color: delegateRoot.isCurrent ? Tokens.outlineActive : Tokens.outlineSubtle

                ThemedText {
                    id: slotNumText

                    anchors.centerIn: parent
                    text: delegateRoot.slotLabel
                    customSize: 9
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    font.features: ({ "tnum": 1 })
                    color: delegateRoot.isCurrent ? Tokens.accent : Tokens.textMuted
                }
            }

            // SAV badge when pinned
            Rectangle {
                visible: delegateRoot.isPinned
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: savTagText.implicitWidth + 8
                implicitHeight: 17
                radius: Tokens.radiusXs
                color: Tokens.surfaceAccentWarm
                border.width: 1
                border.color: Tokens.outlineActive

                ThemedText {
                    id: savTagText

                    anchors.centerIn: parent
                    text: "SAV"
                    customSize: 8
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Tokens.accent
                }
            }

            // Live hex / rgb color swatch + HEX tag
            RowLayout {
                visible: !delegateRoot.isImg && delegateRoot.parsedColorHex !== ""
                Layout.alignment: Qt.AlignVCenter
                spacing: 5

                Item {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20

                    Rectangle {
                        x: 2
                        y: 2
                        width: 18
                        height: 18
                        radius: Tokens.radiusXs
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        width: 18
                        height: 18
                        radius: Tokens.radiusXs
                        color: delegateRoot.parsedColorHex !== "" ? delegateRoot.parsedColorHex : "transparent"
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineStrong
                    }
                }

                Rectangle {
                    implicitWidth: hexTagText.implicitWidth + 8
                    implicitHeight: 17
                    radius: Tokens.radiusXs
                    color: Tokens.surface0
                    border.width: 1
                    border.color: Tokens.outlineSubtle

                    ThemedText {
                        id: hexTagText

                        anchors.centerIn: parent
                        text: "HEX"
                        customSize: 8
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        color: Tokens.textMuted
                    }
                }
            }

            // IMG tag for image clips
            Rectangle {
                visible: delegateRoot.isImg
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: imgTagText.implicitWidth + 8
                implicitHeight: 17
                radius: Tokens.radiusXs
                color: Tokens.surface0
                border.width: 1
                border.color: Tokens.outlineSubtle

                ThemedText {
                    id: imgTagText

                    anchors.centerIn: parent
                    text: "IMG"
                    customSize: 8
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Tokens.textMuted
                }
            }

            // Text Clip Preview
            ThemedText {
                text: delegateRoot.itemText
                color: Tokens.textPrimary
                font.bold: delegateRoot.isCurrent
                customSize: Constants.sizeSm
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                elide: Text.ElideRight
                visible: !delegateRoot.isImg
            }

            // Framed Image Thumbnail Preview
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 74
                Layout.alignment: Qt.AlignVCenter
                visible: delegateRoot.isImg
                radius: Tokens.radiusSm
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: delegateRoot.isCurrent ? Tokens.outlineActive : Tokens.outlineSubtle
                clip: true

                Image {
                    id: clipThumb

                    anchors.fill: parent
                    anchors.margins: Constants.size2Xs
                    fillMode: Image.PreserveAspectFit
                    horizontalAlignment: Image.AlignLeft
                    source: delegateRoot.isImg && delegateRoot.itemId ? ("file://" + XdgPaths.cacheDir + "/clipboard-images/" + delegateRoot.itemId + ".png") : ""
                    sourceSize: Qt.size(320, 180)
                    asynchronous: true
                    cache: false
                    smooth: true
                    mipmap: true
                }
            }

            SvgIconButton {
                icon: delegateRoot.isPinned ? "pixel-star-filled" : "pixel-star"
                crisp: true
                iconColor: delegateRoot.isPinned ? Tokens.accent : Tokens.textMuted
                hoverColor: Tokens.accent
                iconSize: 13
                padding: 4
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
                iconSize: 13
                padding: 4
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
