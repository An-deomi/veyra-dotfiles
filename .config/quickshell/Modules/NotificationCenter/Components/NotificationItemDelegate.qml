import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Utils
import qs.Modules.Notifications.Components

Rectangle {
    id: delegateRoot

    property var notifData
    property var notificationService
    property int itemIndex: -1
    property var currentTime
    property bool expanded: false
    property bool isDeletingAnim: false
    property bool showAppBadge: false
    readonly property bool isCritical: Boolean(notifData && notifData.urgency === 2)
    readonly property bool isHovered: delegateMouseArea.containsMouse && !delegateRoot.isDeletingAnim
    readonly property real targetHeight: isDeletingAnim ? 0 : (delegateLayout.implicitHeight + Constants.sizeMd * 2 + Tokens.buttonShadowOffset)
    readonly property var parsedNotif: {
        if (!notifData)
            return {
            "app": "",
            "title": "",
            "message": ""
        };

        let app = (notifData.appName || "").trim();
        let sum = (notifData.summary || "").trim();
        let body = (notifData.body || "").trim();
        // Case 1: summary is generic (e.g. "WhatsApp Web", "WhatsApp") and body contains sender + message separated by newline
        if ((sum.toLowerCase().includes("whatsapp") || (app !== "" && sum.toLowerCase() === app.toLowerCase())) && body.includes("\n")) {
            let lines = body.split("\n").filter(function(l) {
                return l.trim().length > 0;
            });
            if (lines.length >= 2)
                return {
                "app": sum !== "" ? sum : app,
                "title": lines[0].trim(),
                "message": lines.slice(1).join("\n").trim()
            };

        }
        // Case 2: summary is generic and body has "Sender: Message"
        if ((sum.toLowerCase().includes("whatsapp") || (app !== "" && sum.toLowerCase() === app.toLowerCase())) && body.includes(": ")) {
            let colonIdx = body.indexOf(": ");
            let sender = body.substring(0, colonIdx).trim();
            let msg = body.substring(colonIdx + 2).trim();
            if (sender.length > 0 && msg.length > 0)
                return {
                "app": sum !== "" ? sum : app,
                "title": sender,
                "message": msg
            };

        }
        // Case 3: We have a valid appName distinct from summary and System
        let hasDistinctApp = app !== "" && app !== "System" && app.toLowerCase() !== sum.toLowerCase();
        return {
            "app": hasDistinctApp ? app : (sum.toLowerCase().includes("whatsapp") ? sum : ""),
            "title": sum,
            "message": body
        };
    }

    function timeAgo(date, now) {
        if (!date || isNaN(date.getTime()) || !now || isNaN(now.getTime()))
            return "...";

        let diff = Math.floor((now.getTime() - date.getTime()) / 1000);
        if (diff < 60)
            return "Just now";

        if (diff < 3600)
            return Math.floor(diff / 60) + "m ago";

        if (diff < 86400)
            return Math.floor(diff / 3600) + "h ago";

        return Math.floor(diff / 86400) + "d ago";
    }

    function startDeleteAnimation() {
        if (isDeletingAnim)
            return ;

        isDeletingAnim = true;
    }

    width: ListView.view ? ListView.view.width : 400
    height: targetHeight
    color: "transparent"
    radius: Tokens.radiusSm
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
        }

        Rectangle {
            x: 0
            y: 0
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusSm
            color: delegateRoot.isCritical
                ? (delegateRoot.isHovered ? Tokens.dangerTint : Tokens.surface1)
                : (delegateRoot.isHovered ? Tokens.surfaceAccentWarm : Tokens.surface1)
            border.width: Tokens.outlineWidth
            border.color: delegateRoot.isCritical
                ? Tokens.danger
                : (delegateRoot.isHovered ? Tokens.outlineActive : Tokens.outlineSubtle)

            Behavior on color { ColorAnimation { duration: Constants.animFast } }
            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
        }

        MouseArea {
            id: delegateMouseArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: !delegateRoot.isDeletingAnim
            onClicked: delegateRoot.startDeleteAnimation()
        }

        // Left-edge RPG selection cursor on hover
        ThemedText {
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -Math.round(Tokens.buttonShadowOffset / 2)
            text: "▸"
            customSize: 9
            font.bold: true
            color: delegateRoot.isCritical ? Tokens.danger : Tokens.accent
            opacity: delegateRoot.isHovered ? 1 : 0

            Behavior on opacity {
                NumberAnimation { duration: Constants.animFast }
            }
        }

        RowLayout {
            id: delegateLayout

            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Constants.sizeMd
            spacing: Constants.sizeSm

            // Framed RPG Item Slot
            Rectangle {
                Layout.alignment: Qt.AlignTop | Qt.AlignLeft
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: Tokens.radiusSm
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: delegateRoot.isCritical
                    ? Tokens.danger
                    : (delegateRoot.isHovered ? Tokens.outlineActive : Tokens.outlineSubtle)

                Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                NotificationIcon {
                    id: iconContainer

                    anchors.centerIn: parent
                    width: iconContainer.isUrgencyIcon ? 20 : 28
                    height: iconContainer.isUrgencyIcon ? 20 : 28
                    notifData: delegateRoot.notifData
                    bgColor: "transparent"
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: Constants.size3Xs + 1

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 5

                    Rectangle {
                        visible: delegateRoot.isCritical
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: critTagText.implicitWidth + 8
                        implicitHeight: 15
                        radius: Tokens.radiusXs
                        color: Tokens.dangerTint
                        border.width: 1
                        border.color: Tokens.danger

                        ThemedText {
                            id: critTagText

                            anchors.centerIn: parent
                            text: "CRIT"
                            customSize: 8
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.danger
                        }
                    }

                    Rectangle {
                        visible: delegateRoot.showAppBadge && delegateRoot.parsedNotif.app !== ""
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: Math.min(88, appTagText.implicitWidth + 8)
                        implicitHeight: 15
                        radius: Tokens.radiusXs
                        color: Tokens.surface0
                        border.width: 1
                        border.color: Tokens.outlineSubtle

                        ThemedText {
                            id: appTagText

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, 80)
                            text: delegateRoot.parsedNotif.app
                            customSize: 8
                            font.bold: true
                            color: Tokens.textMuted
                            elide: Text.ElideRight
                        }
                    }

                    ThemedText {
                        id: summaryText

                        text: delegateRoot.parsedNotif.title
                        horizontalAlignment: TextUtils.isRtl(text) ? Text.AlignRight : Text.AlignLeft
                        color: Tokens.textPrimary
                        font.weight: Font.Bold
                        customSize: Constants.sizeSm
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        maximumLineCount: delegateRoot.expanded ? 100 : 1
                        wrapMode: Text.Wrap
                    }

                    ThemedText {
                        Layout.alignment: Qt.AlignVCenter
                        text: {
                            if (!delegateRoot.notifData)
                                return "";

                            let ts = delegateRoot.notifData.timestamp;
                            if (!ts)
                                return "Just now";

                            let n = Number(ts);
                            let d = new Date(n < 1e+10 ? n * 1000 : n);
                            return delegateRoot.timeAgo(d, delegateRoot.currentTime);
                        }
                        color: Tokens.textMuted
                        customSize: Constants.sizeXs + 1
                        font.features: ({ "tnum": 1 })
                    }

                    SvgIconButton {
                        id: expandButton

                        Layout.alignment: Qt.AlignVCenter
                        padding: Constants.size2Xs
                        iconSize: Constants.sizeXs + 2
                        icon: "pixel-chevron-down"
                        crisp: true
                        iconColor: Tokens.textMuted
                        rotation: delegateRoot.expanded ? 180 : 0
                        visible: bodyText.truncated || summaryText.truncated || delegateRoot.expanded
                        enabled: !delegateRoot.isDeletingAnim
                        flat: true
                        onClicked: {
                            delegateRoot.expanded = !delegateRoot.expanded;
                        }

                        Behavior on rotation {
                            NumberAnimation {
                                duration: Constants.animNormal
                                easing.type: Easing.OutQuint
                            }
                        }
                    }

                    SvgIconButton {
                        Layout.alignment: Qt.AlignVCenter
                        padding: Constants.size2Xs
                        iconSize: Constants.sizeXs + 3
                        icon: "pixel-close"
                        crisp: true
                        iconColor: Tokens.textMuted
                        hoverColor: Tokens.danger
                        opacity: delegateMouseArea.containsMouse || hovered ? 1 : 0.4
                        enabled: !delegateRoot.isDeletingAnim
                        flat: true
                        onClicked: delegateRoot.startDeleteAnimation()

                        Behavior on opacity {
                            NumberAnimation { duration: Constants.animFast }
                        }
                    }
                }

                ThemedText {
                    id: bodyText

                    text: delegateRoot.parsedNotif.message
                    horizontalAlignment: TextUtils.isRtl(text) ? Text.AlignRight : Text.AlignLeft
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 2
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    maximumLineCount: delegateRoot.expanded ? 100 : 2
                    elide: Text.ElideRight
                    visible: text !== ""
                }
            }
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

    Behavior on color {
        ColorAnimation {
            duration: Constants.animFast
        }
    }

    Behavior on height {
        NumberAnimation {
            duration: delegateRoot.isDeletingAnim ? 180 : Constants.animNormal
            easing.type: delegateRoot.isDeletingAnim ? Easing.InOutCubic : Easing.OutQuint
            onRunningChanged: {
                if (!running && delegateRoot.isDeletingAnim) {
                    if (delegateRoot.notificationService) {
                        if (delegateRoot.notifData && delegateRoot.notifData.notificationId)
                            delegateRoot.notificationService.removeNotification(delegateRoot.notifData.notificationId);
                        else if (delegateRoot.itemIndex >= 0)
                            delegateRoot.notificationService.removeHistoryItem(delegateRoot.itemIndex);
                    }
                }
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
