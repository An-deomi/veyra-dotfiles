import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Utils

Item {
    id: root

    property var notifData
    property var parsedNotif
    property bool isConvex: false
    property bool animateTyping: true

    property bool primaryImageFailed: false
    property bool appIconFailed: false

    readonly property bool isCritical: Boolean(notifData && notifData.urgency === 2)
    readonly property string speakerName: {
        if (parsedNotif && parsedNotif.app)
            return parsedNotif.app;
        if (notifData && notifData.appName && String(notifData.appName).trim() !== "")
            return String(notifData.appName).trim();
        return "System";
    }
    readonly property string titleText: parsedNotif ? (parsedNotif.title || "") : ""
    readonly property string messageText: parsedNotif ? (parsedNotif.message || "") : ""

    readonly property string primaryImageSource: (notifData && notifData.image && !primaryImageFailed) ? String(notifData.image) : ""
    readonly property string fallbackAppIconSource: {
        if (appIconFailed || !notifData || !notifData.appIcon || notifData.appIcon === "")
            return "";
        if (notifData.appIcon.startsWith("file://"))
            return notifData.appIcon;
        if (notifData.appIcon.startsWith("/"))
            return "file://" + notifData.appIcon;
        return "image://icon/" + notifData.appIcon;
    }
    readonly property string resolvedImageSource: primaryImageSource !== "" ? primaryImageSource : fallbackAppIconSource
    readonly property bool showShieroFallback: resolvedImageSource === "" || portraitImage.status === Image.Error

    onNotifDataChanged: {
        primaryImageFailed = false;
        appIconFailed = false;
    }

    Connections {
        target: root.notifData ? root.notifData : null
        ignoreUnknownSignals: true
        function onImageChanged() {
            root.primaryImageFailed = false;
            root.appIconFailed = false;
        }
    }

    implicitHeight: vnLayout.implicitHeight

    RowLayout {
        id: vnLayout

        anchors.fill: parent
        anchors.margins: Constants.sizeSm
        spacing: Constants.sizeSm

        // Portrait frame on the left (image/icon with Shiero pixel fallback)
        Rectangle {
            id: portraitBox

            Layout.preferredWidth: 56
            Layout.preferredHeight: 56
            Layout.alignment: Qt.AlignBottom
            radius: Tokens.radiusXs
            color: root.isCritical ? Tokens.dangerTint : Tokens.surface1
            border.width: Tokens.outlineWidth
            border.color: root.isCritical ? Tokens.danger : Tokens.outlineActive

            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: Tokens.outlineWidth
                color: "transparent"
                radius: Math.max(0, Tokens.radiusXs - Tokens.outlineWidth)
                visible: !root.showShieroFallback

                Image {
                    id: portraitImage

                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: root.resolvedImageSource
                    sourceSize: Qt.size(56, 56)
                    onStatusChanged: {
                        if (status === Image.Error) {
                            if (root.primaryImageSource !== "")
                                root.primaryImageFailed = true;
                            else if (root.fallbackAppIconSource !== "")
                                root.appIconFailed = true;
                        }
                    }
                }
            }

            Item {
                visible: root.showShieroFallback
                width: 48
                height: 48
                anchors.centerIn: parent
                clip: true

                Image {
                    source: "file://" + Quickshell.shellDir + "/assets/pixel/" + (SettingsService.companionType === "kuro" ? "kuro.png" : "shiero.png")
                    width: 768
                    height: 48
                    x: 0
                    y: 0
                    smooth: false
                    mipmap: false
                    cache: false
                    asynchronous: false
                }
            }
        }

        // Speaker name tag overlapping the top border of the dialogue box
        ColumnLayout {
            id: dialogueStack

            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 0

            Rectangle {
                id: nameTag

                z: 2
                Layout.leftMargin: 6
                Layout.bottomMargin: -Tokens.outlineWidth
                Layout.preferredWidth: Math.min(nameTagText.implicitWidth + 14, Math.max(40, dialogueStack.width - 12))
                Layout.preferredHeight: 20
                radius: Tokens.radiusXs
                color: root.isCritical ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                border.width: Tokens.outlineWidth
                border.color: root.isCritical ? Tokens.danger : Tokens.outlineActive

                ThemedText {
                    id: nameTagText

                    anchors.fill: parent
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    verticalAlignment: Text.AlignVCenter
                    text: root.speakerName
                    textFormat: Text.PlainText
                    horizontalAlignment: TextUtils.isRtl(text) ? Text.AlignRight : Text.AlignLeft
                    color: root.isCritical ? Tokens.danger : Tokens.accent
                    customSize: 10
                    font.bold: true
                    maximumLineCount: 1
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                id: dialogueBox

                Layout.fillWidth: true
                implicitHeight: Math.max(42, dialogueInner.implicitHeight + 12)
                radius: Tokens.radiusSm
                color: Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: root.isCritical ? Tokens.danger : Tokens.outlineSubtle

                ColumnLayout {
                    id: dialogueInner

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 2

                    ThemedText {
                        id: titleLabel

                        Layout.fillWidth: true
                        text: root.titleText
                        textFormat: Text.PlainText
                        horizontalAlignment: TextUtils.isRtl(text) ? Text.AlignRight : Text.AlignLeft
                        color: Tokens.textPrimary
                        customSize: Constants.sizeSm
                        font.weight: Font.Bold
                        maximumLineCount: 1
                        elide: Text.ElideRight
                        visible: root.titleText !== ""
                    }

                    TypewriterText {
                        id: messageLabel

                        Layout.fillWidth: true
                        text: root.messageText
                        horizontalAlignment: TextUtils.isRtl(text) ? Text.AlignRight : Text.AlignLeft
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        color: Tokens.textMuted
                        customSize: Constants.sizeXs + 2
                        typeInterval: 22
                        maxTypedSteps: 180
                        animate: root.animateTyping
                        restartKey: root.notifData ? root.notifData.notificationId : 0
                        visible: root.messageText !== ""
                    }
                }
            }
        }
    }
}
