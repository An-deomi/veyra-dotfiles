import QtQuick
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: delegateRoot

    property var selectorRoot: null
    property var targetView: null
    required property int index
    required property string name
    required property string filePath
    required property string thumbFilePath
    required property string rawPath
    required property string previewPath
    required property bool isVideo
    required property string videoExt
    required property bool isAnimated
    required property string mediaBadge
    readonly property bool isCurrent: ListView.isCurrentItem || (targetView && targetView.currentIndex === index)
    readonly property bool isApplied: {
        const cur = WallpaperManager.currentWallpaper ? WallpaperManager.currentWallpaper.trim() : "";
        const curPath = WallpaperManager.currentWallpaperPath ? WallpaperManager.currentWallpaperPath.trim() : "";
        return (cur !== "" && name === cur) || (curPath !== "" && rawPath === curPath);
    }
    readonly property bool isFav: selectorRoot ? selectorRoot.isFavorite(name) : false

    readonly property int cardW: selectorRoot ? selectorRoot.cardItemWidth : 260
    readonly property int cardH: selectorRoot ? selectorRoot.cardItemHeight : 164

    width: cardW
    height: targetView && targetView.height > 0 ? targetView.height : 206
    z: isCurrent ? 10 : (hoverHandler.hovered ? 5 : 1)

    Item {
        id: cardStage

        width: delegateRoot.cardW
        height: delegateRoot.cardH
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((parent.height - height) / 2) + (delegateRoot.isCurrent ? -4 : 4)
        scale: (cardMouse.pressed ? Tokens.pressScale : 1.0)
            * (delegateRoot.isCurrent ? 1.08 : (hoverHandler.hovered ? 0.98 : 0.92))
        opacity: delegateRoot.isCurrent ? 1.0 : (hoverHandler.hovered ? 0.88 : 0.62)
        transformOrigin: Item.Center

        Behavior on y {
            NumberAnimation { duration: Constants.animNormal; easing.type: Easing.OutCubic }
        }

        Behavior on scale {
            NumberAnimation { duration: Constants.animNormal; easing.type: Easing.OutBack }
        }

        Behavior on opacity {
            NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic }
        }

        // Hard-offset Neo-Cartoon shadow (zero shader/VRAM overhead)
        Rectangle {
            visible: delegateRoot.isCurrent || hoverHandler.hovered
            x: 0
            y: Tokens.cardShadowOffset
            width: cardBg.width
            height: cardBg.height
            radius: cardBg.radius
            color: Tokens.hardShadowColor
        }

        Rectangle {
            id: cardBg

            anchors.fill: parent
            radius: Tokens.radiusLg
            color: Tokens.surface1

            ClippingRectangle {
                id: imageMaskContainer

                anchors.fill: parent
                anchors.margins: Tokens.outlineWidth
                radius: Math.max(0, Tokens.radiusLg - Tokens.outlineWidth)
                color: "transparent"

                Image {
                    id: thumbImg

                    anchors.fill: parent
                    source: (delegateRoot.selectorRoot && !delegateRoot.selectorRoot.viewportSettled)
                        ? ""
                        : (delegateRoot.thumbFilePath !== "" ? delegateRoot.thumbFilePath : delegateRoot.filePath)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize: Qt.size(420, 264)
                    mipmap: true
                    opacity: status === Image.Ready ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: parent.height * 0.52

                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.4; color: Qt.rgba(0, 0, 0, 0.35) }
                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.86) }
                    }
                }
            }

            // Card tap & double-click area (placed under badge/star)
            MouseArea {
                id: cardMouse

                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (!delegateRoot.selectorRoot)
                        return;
                    if (delegateRoot.isCurrent) {
                        delegateRoot.selectorRoot.setWallpaper(delegateRoot.rawPath, delegateRoot.previewPath, delegateRoot.isAnimated);
                    } else {
                        delegateRoot.selectorRoot.selectIndex(delegateRoot.index);
                    }
                }
                onDoubleClicked: {
                    if (delegateRoot.selectorRoot)
                        delegateRoot.selectorRoot.setWallpaper(delegateRoot.rawPath, delegateRoot.previewPath, delegateRoot.isAnimated);
                }
            }

            // Top-left status badges (Active + Video format)
            Row {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.margins: 8
                spacing: 5
                z: 14

                Rectangle {
                    visible: delegateRoot.isApplied
                    width: appliedLbl.implicitWidth + 12
                    height: 20
                    radius: Tokens.radiusPill
                    color: Tokens.accent
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.surface0

                    ThemedText {
                        id: appliedLbl

                        anchors.centerIn: parent
                        text: "ACTIVE"
                        customSize: 9
                        font.bold: true
                        font.letterSpacing: 0.6
                        color: Tokens.surface0
                    }
                }

                Rectangle {
                    visible: delegateRoot.isAnimated && delegateRoot.mediaBadge !== ""
                    width: videoLbl.implicitWidth + 12
                    height: 20
                    radius: Tokens.radiusPill
                    color: Qt.rgba(Tokens.surface0.r, Tokens.surface0.g, Tokens.surface0.b, 0.88)
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineStrong

                    ThemedText {
                        id: videoLbl

                        anchors.centerIn: parent
                        text: delegateRoot.mediaBadge
                        customSize: 9
                        font.bold: true
                        font.letterSpacing: 0.6
                        color: Tokens.accent
                    }
                }
            }

            // Pixel-art Star favorite toggle
            Item {
                id: favBtn

                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 8
                width: 28
                height: 30
                z: 15
                opacity: (delegateRoot.isFav || delegateRoot.isCurrent || hoverHandler.hovered) ? 1.0 : 0.72

                MouseArea {
                    id: favMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (delegateRoot.selectorRoot)
                            delegateRoot.selectorRoot.toggleFavorite(delegateRoot.name);
                    }
                }

                Rectangle {
                    x: 0
                    y: 2
                    width: 28
                    height: 28
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: favMouse.pressed ? 2 : 0
                    width: 28
                    height: 28
                    radius: Tokens.radiusSm
                    color: delegateRoot.isFav
                        ? Tokens.accent
                        : (favMouse.containsMouse ? Tokens.surfaceAccentWarm : Qt.rgba(Tokens.surface0.r, Tokens.surface0.g, Tokens.surface0.b, 0.88))
                    border.width: Tokens.outlineWidth
                    border.color: delegateRoot.isFav
                        ? Tokens.outlineContrast
                        : (favMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong)

                    Behavior on y {
                        NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: delegateRoot.isFav ? "pixel-star-filled" : "pixel-star"
                        crisp: true
                        iconSize: 14
                        flat: true
                        iconColor: delegateRoot.isFav ? Tokens.surface0 : Tokens.textPrimary
                    }
                }
            }

            ThemedText {
                id: nameText

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 10
                text: delegateRoot.name
                customSize: Constants.sizeSm
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                color: delegateRoot.isCurrent ? Tokens.accent : "#ffffff"
                font.bold: delegateRoot.isCurrent
                z: 11

                Behavior on color {
                    ColorAnimation { duration: Constants.animFast }
                }
            }

            // Crisp 2px Neo-Cartoon border
            Rectangle {
                id: cardBorder

                anchors.fill: parent
                radius: Tokens.radiusLg
                color: "transparent"
                border.color: delegateRoot.isCurrent
                    ? Tokens.outlineActive
                    : (hoverHandler.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)
                border.width: Tokens.outlineWidth
                z: 12

                Behavior on border.color {
                    ColorAnimation { duration: Constants.animFast }
                }
            }
        }
    }

    HoverHandler {
        id: hoverHandler

        cursorShape: Qt.PointingHandCursor
    }
}
