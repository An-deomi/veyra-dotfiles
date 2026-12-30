import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property int totalCount: 0
    property int currentIndex: 0
    property var favoriteEntries: []
    property var modelRef: null

    signal seekRequested(int index)

    readonly property bool usePixelShiero: Tokens.pixelMode || SettingsService.pixelShieroEnabled
    readonly property real trackPad: 24
    readonly property real usableWidth: Math.max(1, width - trackPad * 2)
    readonly property real progress: totalCount > 1 ? Math.max(0, Math.min(1, currentIndex / (totalCount - 1))) : 0
    readonly property real markerX: trackPad + progress * usableWidth

    property int _lastIdx: -1
    property bool facingLeft: false
    property bool moving: false
    property int runToggle: 0
    property real hopOffset: 0
    property real heartPulse: 0
    property bool dragging: false
    property real hoverX: 0

    readonly property bool isOnFavorite: {
        const entries = root.favoriteEntries || [];
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].index === root.currentIndex)
                return true;
        }
        return false;
    }

    readonly property var clusteredFavoriteXs: {
        const entries = root.favoriteEntries || [];
        if (entries.length === 0 || totalCount <= 1)
            return [];
        const xs = [];
        for (let i = 0; i < entries.length; i++) {
            if (!entries[i])
                continue;
            const frac = Math.max(0, Math.min(1, entries[i].index / (totalCount - 1)));
            xs.push(root.trackPad + frac * root.usableWidth);
        }
        xs.sort((a, b) => a - b);
        const merged = [];
        for (let i = 0; i < xs.length; i++) {
            if (merged.length === 0 || xs[i] - merged[merged.length - 1] >= 8)
                merged.push(xs[i]);
        }
        return merged;
    }

    readonly property int hoveredIndex: indexForX(hoverX)
    readonly property string hoveredName: {
        if (!modelRef || hoveredIndex < 0 || hoveredIndex >= modelRef.count)
            return "";
        const item = modelRef.get(hoveredIndex);
        return (item && item.name) ? String(item.name) : "";
    }
    readonly property bool hoveredIsFav: {
        const entries = root.favoriteEntries || [];
        for (let i = 0; i < entries.length; i++) {
            if (entries[i] && entries[i].index === root.hoveredIndex)
                return true;
        }
        return false;
    }

    function indexForX(mx) {
        if (totalCount <= 1)
            return 0;
        const frac = Math.max(0, Math.min(1, (mx - trackPad) / usableWidth));
        return Math.round(frac * (totalCount - 1));
    }

    Component.onCompleted: {
        _lastIdx = currentIndex;
    }

    onCurrentIndexChanged: {
        if (_lastIdx >= 0 && currentIndex !== _lastIdx) {
            facingLeft = (currentIndex < _lastIdx);
            runToggle = (runToggle + 1) % 2;
            moving = true;
            settleTimer.restart();
            if (!dragging)
                hopAnim.restart();
        }
        _lastIdx = currentIndex;
    }

    Timer {
        id: settleTimer

        interval: 260
        repeat: false
        onTriggered: root.moving = false
    }

    onIsOnFavoriteChanged: {
        if (!isOnFavorite)
            heartPulse = 0;
    }

    SequentialAnimation {
        id: heartPulseAnim

        loops: Animation.Infinite
        running: root.visible && root.isOnFavorite

        NumberAnimation {
            target: root
            property: "heartPulse"
            to: 1
            duration: 900
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            target: root
            property: "heartPulse"
            to: 0
            duration: 900
            easing.type: Easing.InOutSine
        }
    }

    SequentialAnimation {
        id: hopAnim

        NumberAnimation {
            target: root
            property: "hopOffset"
            to: -6
            duration: 70
            easing.type: Easing.OutQuad
        }

        NumberAnimation {
            target: root
            property: "hopOffset"
            to: 0
            duration: 85
            easing.type: Easing.InQuad
        }
    }

    // 1. Pixel ground rail
    Rectangle {
        id: railBg

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        height: Tokens.pixelMode ? 8 : 6
        radius: Tokens.pixelMode ? 0 : height / 2
        color: Tokens.surface1
        border.width: Tokens.outlineWidth
        border.color: (root.dragging || trackMouse.containsMouse) ? Tokens.outlineActive : Tokens.outlineSubtle

        Behavior on border.color {
            ColorAnimation { duration: Constants.animFast }
        }

        // Filled accent progress trail
        Rectangle {
            id: railFill

            x: 0
            y: 0
            height: parent.height
            width: Math.max(0, Math.min(parent.width, root.markerX))
            radius: Tokens.pixelMode ? 0 : height / 2
            color: Tokens.accent

            Behavior on width {
                NumberAnimation {
                    duration: root.dragging ? 45 : 130
                    easing.type: Easing.OutCubic
                }
            }

            // Crisp 2px top sheen strip in pixel mode
            Rectangle {
                visible: Tokens.pixelMode && parent.width > 4
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 1
                anchors.rightMargin: 1
                anchors.topMargin: 1
                height: 2
                color: Tokens.surface0
                opacity: 0.22
            }
        }

        // Subtle pixel step ticks along the rail
        Repeater {
            model: Tokens.pixelMode ? 16 : 0

            delegate: Rectangle {
                required property int index

                width: 2
                height: 2
                color: Tokens.outlineSubtle
                opacity: 0.45
                x: Math.round(root.trackPad + (index / 15) * root.usableWidth - 1)
                y: Math.round((railBg.height - height) / 2)
            }
        }

        // 2. Deduplicated favorite pixel pips inside the rail
        Repeater {
            model: root.clusteredFavoriteXs

            delegate: Rectangle {
                required property real modelData

                width: 3
                height: Math.max(2, railBg.height - 2)
                x: Math.round(modelData - 1)
                y: 1
                color: "#ff5c93"

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: 1
                    color: "#ffd6e7"
                }
            }
        }
    }

    // 3. 2x integer-scaled Pixel Shiero runner with glowing heart eyes on favorites
    Item {
        id: shieroAnchor

        readonly property int frameIdx: root.dragging ? (6 + root.runToggle) : (root.moving ? (4 + root.runToggle) : 0)

        visible: root.usePixelShiero
        width: 48
        height: 48
        x: Math.round(root.markerX - width / 2)
        y: Math.round(railBg.y - 42 + 1 + root.hopOffset)
        z: 10
        clip: false

        Behavior on x {
            NumberAnimation {
                duration: root.dragging ? 45 : 130
                easing.type: Easing.OutCubic
            }
        }

        transform: Scale {
            origin.x: shieroAnchor.width / 2
            xScale: root.facingLeft ? -1 : 1
        }

        Item {
            id: shieroSpriteClip

            anchors.fill: parent
            clip: true

            Image {
                source: "file://" + Quickshell.shellDir + "/assets/pixel/" + (SettingsService.companionType === "kuro" ? "kuro.png" : "shiero.png")
                width: 768
                height: 48
                x: -shieroAnchor.frameIdx * 48
                y: 0
                smooth: false
                mipmap: false
                cache: true
                asynchronous: false
            }
        }

        // Glowing 5x5 pixel heart eyes (2px per cell) at verified eye centers (12,20) and (30,20)
        Repeater {
            model: root.isOnFavorite ? [{ cx: 12, cy: 20 }, { cx: 30, cy: 20 }] : []

            delegate: Item {
                required property var modelData

                width: 10
                height: 10
                x: modelData.cx - 5
                y: modelData.cy - 5

                Rectangle {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    radius: 8
                    color: "#ff3b82"
                    opacity: 0.35 + root.heartPulse * 0.4
                    scale: 0.92 + root.heartPulse * 0.22
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 12
                    height: 12
                    radius: 6
                    color: "#ff7ab0"
                    opacity: 0.45 + root.heartPulse * 0.35
                }

                Rectangle { x: 2; y: 0; width: 2; height: 2; color: "#ff2474" }
                Rectangle { x: 6; y: 0; width: 2; height: 2; color: "#ff2474" }
                Rectangle { x: 0; y: 2; width: 10; height: 4; color: "#ff2474" }
                Rectangle { x: 2; y: 6; width: 6; height: 2; color: "#ff2474" }
                Rectangle { x: 4; y: 8; width: 2; height: 2; color: "#ff2474" }
                Rectangle { x: 2; y: 2; width: 2; height: 2; color: "#ffe4f0" }
            }
        }

        // Tiny floating 7x6 pixel heart bobbing above Shiero's ears on favorite wallpapers
        Item {
            visible: root.isOnFavorite
            width: 7
            height: 6
            x: 20
            y: Math.round(-6 - root.heartPulse * 4)
            opacity: 0.75 + root.heartPulse * 0.25

            Rectangle { x: 1; y: 0; width: 2; height: 1; color: "#ff4d8d" }
            Rectangle { x: 4; y: 0; width: 2; height: 1; color: "#ff4d8d" }
            Rectangle { x: 0; y: 1; width: 7; height: 2; color: "#ff4d8d" }
            Rectangle { x: 1; y: 3; width: 5; height: 1; color: "#ff4d8d" }
            Rectangle { x: 2; y: 4; width: 3; height: 1; color: "#ff4d8d" }
            Rectangle { x: 3; y: 5; width: 1; height: 1; color: "#ff4d8d" }
        }
    }

    // 4. Fallback scrubber thumb when Pixel Mode and Shiero are both disabled
    Rectangle {
        visible: !root.usePixelShiero
        width: 14
        height: 14
        radius: height / 2
        color: Tokens.accent
        border.width: 2
        border.color: Tokens.surface0
        x: Math.round(root.markerX - width / 2)
        y: Math.round(railBg.y + (railBg.height - height) / 2)
        z: 10

        Behavior on x {
            NumberAnimation {
                duration: root.dragging ? 45 : 130
                easing.type: Easing.OutCubic
            }
        }
    }

    // 5. Click & drag scrubber area
    MouseArea {
        id: trackMouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        z: 20

        onPressed: (mouse) => {
            root.dragging = true;
            root.hoverX = mouse.x;
            root.seekRequested(root.indexForX(mouse.x));
        }

        onPositionChanged: (mouse) => {
            root.hoverX = mouse.x;
            if (root.dragging) {
                const idx = root.indexForX(mouse.x);
                if (idx !== root.currentIndex)
                    root.seekRequested(idx);
            }
        }

        onReleased: {
            root.dragging = false;
        }

        onCanceled: {
            root.dragging = false;
        }
    }

    // 6. Floating hover / drag preview pill
    Rectangle {
        id: previewPill

        visible: (trackMouse.containsMouse || root.dragging) && root.totalCount > 1 && root.hoveredName !== ""
        z: 30
        width: previewRow.implicitWidth + 16
        height: previewRow.implicitHeight + 8
        radius: Tokens.radiusSm
        color: Tokens.surface0
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineActive
        x: Math.round(Math.max(0, Math.min(root.width - width, root.hoverX - width / 2)))
        y: Math.round(-height - 14)

        RowLayout {
            id: previewRow

            anchors.centerIn: parent
            spacing: 5

            SvgIcon {
                visible: root.hoveredIsFav
                icon: "pixel-star-filled"
                crisp: true
                iconSize: 11
                flat: true
                iconColor: Tokens.accent
            }

            ThemedText {
                text: "#" + (root.hoveredIndex + 1) + " · " + root.hoveredName
                customSize: Constants.sizeXs + 1
                font.bold: true
                font.features: ({ "tnum": 1 })
                color: Tokens.textPrimary
                elide: Text.ElideMiddle
                Layout.maximumWidth: 210
            }
        }
    }
}
