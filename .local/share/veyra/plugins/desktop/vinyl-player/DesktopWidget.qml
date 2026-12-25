import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// Self-contained Neo-Cartoon + Pixel Art Vinyl Turntable desktop widget.
// Uses only injected pluginApi (no relative imports into Veyra core, no
// Qt5Compat.GraphicalEffects, and no duplicate playerctl processes).
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var theme: pluginApi ? pluginApi.theme : null
    readonly property var media: pluginApi ? pluginApi.media : null
    readonly property var eco: pluginApi ? pluginApi.eco : null
    readonly property bool editMode: Boolean(pluginApi && pluginApi.editMode)

    // Live Matugen/Veyra palette with safe initial defaults before injection
    readonly property bool isDark: theme ? Boolean(theme.isDark) : true
    readonly property color colSurface0: tokens ? tokens.surface0 : "#111018"
    readonly property color colSurface1: tokens ? tokens.surface1 : "#1b1826"
    readonly property color colSurface2: tokens ? tokens.surface2 : "#252136"
    readonly property color colSurfaceAccent: tokens ? tokens.surfaceAccentWarm : "#31244a"
    readonly property color colText: tokens ? tokens.textPrimary : "#e8e3f5"
    readonly property color colMuted: tokens ? tokens.textMuted : "#9c95b0"
    readonly property color colAccent: tokens ? tokens.accent : "#a77ef5"
    readonly property color colAccentAlt: tokens ? tokens.accentComplementary : "#f57eb6"
    readonly property color colOutline: tokens ? tokens.outlineStrong : "#5c5375"
    readonly property color colOutlineContrast: tokens ? tokens.outlineContrast : "#0b0910"
    readonly property color colShadow: tokens ? tokens.hardShadowColor : "#b8000000"
    readonly property string fontDisplay: tokens ? tokens.displayFontFamily : "monospace"
    readonly property string fontBody: tokens ? tokens.fontFamily : "sans-serif"

    // Shared MPRIS playback state
    readonly property bool hasPlayer: Boolean(media && media.hasPlayer)
    readonly property bool isPlaying: Boolean(media && media.isPlaying)
    readonly property bool ecoMax: Boolean(eco && eco.isMax)
    readonly property bool desktopCovered: Boolean(eco && eco.desktopCovered)
    readonly property bool spinning: root.isPlaying && !root.ecoMax && !root.desktopCovered
    readonly property string playerName: media && media.playerName ? String(media.playerName) : "VINYL"
    readonly property string trackTitle: media && media.trackTitle ? String(media.trackTitle).trim() : ""
    readonly property string trackArtist: media && media.trackArtist ? String(media.trackArtist).trim() : ""
    readonly property string trackArtUrl: media && media.trackArtUrl ? String(media.trackArtUrl) : ""
    readonly property real position: media ? Number(media.position || 0) : 0
    readonly property real length: media ? Number(media.length || 0) : 0
    readonly property real progress: media ? Number(media.progress || 0) : 0
    readonly property bool canSeek: Boolean(media && media.canSeek)
    readonly property bool canGoPrevious: Boolean(media && media.canGoPrevious)
    readonly property bool canGoNext: Boolean(media && media.canGoNext)
    readonly property bool canTogglePlaying: Boolean(media && media.canTogglePlaying)
    readonly property bool controlsInteractive: !root.editMode && root.hasPlayer

    property real discAngle: 0

    function formatTime(sec) {
        if (media && typeof media.formatTime === "function")
            return media.formatTime(sec);
        const s = Number(sec);
        if (!Number.isFinite(s) || s < 0)
            return "0:00";
        const m = Math.floor(s / 60);
        const rem = Math.floor(s % 60);
        return m + ":" + (rem < 10 ? "0" : "") + rem;
    }

    function playTick() {
        if (pluginApi && typeof pluginApi.playUiSound === "function")
            pluginApi.playUiSound("ui-tick");
    }

    implicitWidth: 264
    implicitHeight: 336

    // Battery-friendly stepped rotation (20° every 180 ms).
    // Strictly halted when paused or when Eco Visuals Max is active.
    Timer {
        id: spinTimer

        interval: 180
        repeat: true
        running: root.spinning
        onTriggered: {
            root.discAngle = (root.discAngle + 20) % 360;
        }
    }

    // Hard-offset Neo-Cartoon shadow kept inside bounding box
    Rectangle {
        x: 4
        y: 4
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colShadow
    }

    // Main turntable deck chassis
    Rectangle {
        id: chassis

        x: 0
        y: 0
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colSurface1
        border.width: 2
        border.color: root.isPlaying ? root.colAccent : root.colOutline

        // Pixel corner rivets
        Rectangle { x: 6; y: 6; width: 4; height: 4; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; y: 6; width: 4; height: 4; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { x: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; width: 4; height: 4; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; width: 4; height: 4; color: root.colSurface2; border.width: 1; border.color: root.colOutlineContrast }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Top status bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: 8
                    Layout.preferredHeight: 8
                    radius: 0
                    color: root.spinning
                        ? root.colAccent
                        : (root.ecoMax && root.isPlaying ? root.colAccentAlt : root.colMuted)
                    border.width: 1
                    border.color: root.colOutlineContrast
                }

                Text {
                    text: root.ecoMax && root.isPlaying
                        ? "ECO · PAUSED"
                        : (root.isPlaying ? "SPIN · 33⅓" : "DECK · IDLE")
                    font.family: root.fontDisplay
                    font.pixelSize: 10
                    font.bold: true
                    color: root.isPlaying ? root.colText : root.colMuted
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: Math.min(96, sourceLbl.implicitWidth + 10)
                    implicitHeight: 16
                    radius: 0
                    color: root.isPlaying ? root.colSurfaceAccent : root.colSurface0
                    border.width: 1
                    border.color: root.isPlaying ? root.colAccent : root.colOutline

                    Text {
                        id: sourceLbl

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 8)
                        text: root.hasPlayer ? root.playerName.toUpperCase() : "NO DISC"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.isPlaying ? root.colAccent : root.colMuted
                        elide: Text.ElideRight
                    }
                }
            }

            // Recessed turntable platter bay
            Rectangle {
                id: platterBay

                Layout.fillWidth: true
                Layout.preferredHeight: 156
                radius: 0
                color: root.colSurface0
                border.width: 2
                border.color: root.colOutlineContrast

                // Inner subtle pixel grid corners
                Rectangle { x: 4; y: 4; width: 6; height: 2; color: root.colSurface2 }
                Rectangle { x: 4; y: 4; width: 2; height: 6; color: root.colSurface2 }
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: root.colSurface2 }
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: root.colSurface2 }

                // Pitch / strobe tick strip on left edge
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 5

                    Repeater {
                        model: 8

                        delegate: Rectangle {
                            required property int index

                            width: index % 2 === 0 ? 6 : 4
                            height: 2
                            color: (root.spinning && ((Math.floor(root.discAngle / 20) + index) % 8 === 0))
                                ? root.colAccent
                                : root.colSurface2
                        }
                    }
                }

                // Rotating vinyl disc assembly
                Item {
                    id: vinylAssembly

                    width: 132
                    height: 132
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: -12
                    rotation: root.discAngle

                    // Pixel-art vinyl disc painted once (or on color changes)
                    Canvas {
                        id: discCanvas

                        anchors.fill: parent
                        antialiasing: false
                        onWidthChanged: requestPaint()
                        onHeightChanged: requestPaint()

                        Connections {
                            target: root
                            function onColAccentChanged() { discCanvas.requestPaint(); }
                            function onColAccentAltChanged() { discCanvas.requestPaint(); }
                            function onColSurface2Changed() { discCanvas.requestPaint(); }
                            function onColOutlineContrastChanged() { discCanvas.requestPaint(); }
                        }

                        onPaint: {
                            const ctx = getContext("2d");
                            const size = Math.min(width, height);
                            const cell = 4;
                            const cells = Math.floor(size / cell);
                            const center = (cells - 1) / 2;
                            const outerR = cells * 0.49;
                            const rimR = cells * 0.455;
                            const grooveOuter = cells * 0.41;
                            const grooveMid = cells * 0.34;
                            const grooveInner = cells * 0.27;
                            const labelR = cells * 0.22;

                            ctx.clearRect(0, 0, width, height);

                            for (let gy = 0; gy < cells; gy++) {
                                for (let gx = 0; gx < cells; gx++) {
                                    const dx = gx - center;
                                    const dy = gy - center;
                                    const dist = Math.sqrt(dx * dx + dy * dy);
                                    if (dist > outerR)
                                        continue;

                                    let fill = "";
                                    if (dist > rimR) {
                                        fill = root.colOutlineContrast.toString();
                                    } else if (dist > labelR) {
                                        // Subtle stepped groove bands and dual specular glints
                                        const isGlint = (dx < -1 && dy < -1 && Math.abs(dx - dy) < 3.6)
                                            || (dx > 1 && dy > 1 && Math.abs(dx - dy) < 3.2);
                                        if (isGlint && dist > grooveInner && dist < grooveOuter) {
                                            fill = root.colAccent.toString();
                                        } else if (Math.abs(dist - grooveOuter) < 0.55 || Math.abs(dist - grooveMid) < 0.55 || Math.abs(dist - grooveInner) < 0.55) {
                                            fill = root.colSurface2.toString();
                                        } else {
                                            fill = "#181520";
                                        }
                                    } else {
                                        fill = root.colAccentAlt.toString();
                                    }

                                    ctx.fillStyle = fill;
                                    ctx.fillRect(gx * cell, gy * cell, cell, cell);
                                }
                            }

                            // Tiny pixel marker dot near groove edge so stepped ticks read crisply
                            ctx.fillStyle = root.colAccentAlt.toString();
                            ctx.fillRect(Math.floor(cells * 0.5 - 1) * cell, Math.floor(cells * 0.14) * cell, cell, cell);
                        }
                    }

                    // Circular album-art center label
                    ClippingRectangle {
                        width: 54
                        height: 54
                        radius: 27
                        anchors.centerIn: parent
                        color: root.colSurfaceAccent

                        Image {
                            id: artImage

                            anchors.fill: parent
                            source: root.trackArtUrl
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: false
                            visible: status === Image.Ready && root.trackArtUrl !== ""
                        }

                        // Pixel center-label fallback when no album art is available
                        Item {
                            anchors.fill: parent
                            visible: artImage.status !== Image.Ready || root.trackArtUrl === ""

                            Rectangle {
                                anchors.fill: parent
                                color: root.colAccentAlt
                            }

                            Rectangle {
                                anchors.centerIn: parent
                                width: 38
                                height: 38
                                radius: 19
                                color: root.colAccent
                                border.width: 2
                                border.color: root.colOutlineContrast
                            }

                            Rectangle {
                                x: 12; y: 12; width: 6; height: 6; color: root.colSurface0
                            }
                            Rectangle {
                                anchors.right: parent.right; anchors.rightMargin: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 12; width: 6; height: 6; color: root.colSurface0
                            }
                        }
                    }

                    // Ring outline around album label
                    Rectangle {
                        width: 56
                        height: 56
                        radius: 28
                        anchors.centerIn: parent
                        color: "transparent"
                        border.width: 2
                        border.color: root.colOutlineContrast
                    }

                    // Center spindle hole
                    Rectangle {
                        width: 10
                        height: 10
                        radius: 5
                        anchors.centerIn: parent
                        color: root.colSurface0
                        border.width: 2
                        border.color: root.colOutlineContrast
                    }
                }

                // Pixel-art tonearm mounted at top-right pivot
                Item {
                    id: tonearmPivot

                    width: 26
                    height: 26
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 12
                    anchors.rightMargin: 14
                    rotation: root.isPlaying ? 24 : 0
                    transformOrigin: Item.Center

                    Behavior on rotation {
                        enabled: !root.ecoMax
                        NumberAnimation {
                            duration: 280
                            easing.type: Easing.OutCubic
                        }
                    }

                    // Arm shaft extending downward toward the vinyl rim when rotated
                    Rectangle {
                        x: 11
                        y: 12
                        width: 4
                        height: 68
                        color: root.colText
                        border.width: 1
                        border.color: root.colOutlineContrast
                    }

                    // Angled pixel headshell bend
                    Rectangle {
                        x: 5
                        y: 74
                        width: 10
                        height: 6
                        color: root.colText
                        border.width: 1
                        border.color: root.colOutlineContrast
                    }

                    // Cartridge head
                    Rectangle {
                        x: 2
                        y: 78
                        width: 12
                        height: 18
                        color: root.colSurface2
                        border.width: 2
                        border.color: root.colOutlineContrast

                        Rectangle {
                            x: 3
                            y: 11
                            width: 4
                            height: 3
                            color: root.isPlaying ? root.colAccent : root.colAccentAlt
                        }
                    }

                    // Counterweight block above pivot
                    Rectangle {
                        x: 8
                        y: -6
                        width: 10
                        height: 10
                        color: root.colMuted
                        border.width: 2
                        border.color: root.colOutlineContrast
                    }

                    // Pivot cap
                    Rectangle {
                        anchors.fill: parent
                        radius: 0
                        color: root.colSurface2
                        border.width: 2
                        border.color: root.colOutlineContrast

                        Rectangle {
                            anchors.centerIn: parent
                            width: 10
                            height: 10
                            color: root.isPlaying ? root.colAccent : root.colMuted
                            border.width: 1
                            border.color: root.colOutlineContrast
                        }
                    }
                }
            }

            // Track title & artist
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    Layout.fillWidth: true
                    text: root.trackTitle !== "" ? root.trackTitle : (root.hasPlayer ? "Ready to play" : "No Track Playing")
                    font.family: root.fontBody
                    font.pixelSize: 13
                    font.bold: true
                    color: root.colText
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: root.trackArtist !== "" ? root.trackArtist : (root.hasPlayer ? root.playerName : "Start a media player")
                    font.family: root.fontBody
                    font.pixelSize: 11
                    color: root.colMuted
                    elide: Text.ElideRight
                }
            }

            // Stepped pixel progress bar (click to seek when !editMode && canSeek)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                Item {
                    id: progressBarTrack

                    readonly property int segmentCount: 14
                    readonly property int litSegments: root.progress <= 0.001
                        ? 0
                        : Math.max(1, Math.min(segmentCount, Math.round(root.progress * segmentCount)))

                    Layout.fillWidth: true
                    Layout.preferredHeight: 14

                    Rectangle {
                        anchors.fill: parent
                        radius: 0
                        color: root.colSurface0
                        border.width: 2
                        border.color: root.hasPlayer ? root.colOutline : root.colOutlineContrast

                        Row {
                            id: segRow

                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 2

                            Repeater {
                                model: progressBarTrack.segmentCount

                                delegate: Rectangle {
                                    required property int index
                                    readonly property bool lit: index < progressBarTrack.litSegments

                                    width: Math.max(2, Math.floor((segRow.width - (progressBarTrack.segmentCount - 1) * segRow.spacing) / progressBarTrack.segmentCount))
                                    height: segRow.height
                                    radius: 0
                                    color: lit ? root.colAccent : root.colSurface2

                                    Rectangle {
                                        visible: lit
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        height: 2
                                        color: Qt.lighter(root.colAccent, 1.25)
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.editMode && root.canSeek
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: (mouse) => {
                            if (root.media && root.length > 0 && width > 0) {
                                const ratio = Math.max(0, Math.min(1, mouse.x / width));
                                root.media.seek(ratio * root.length);
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true

                    Text {
                        text: root.formatTime(root.position)
                        font.family: root.fontDisplay
                        font.pixelSize: 9
                        color: root.colMuted
                    }

                    Item { Layout.fillWidth: true }

                    Text {
                        text: root.length > 0 ? root.formatTime(root.length) : "--:--"
                        font.family: root.fontDisplay
                        font.pixelSize: 9
                        color: root.colMuted
                    }
                }
            }

            // Direct-click transport controls (Prev / Play-Pause / Next)
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 8

                // Previous
                Item {
                    id: prevBtn

                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 34
                    opacity: root.hasPlayer && root.canGoPrevious ? 1 : 0.45

                    Rectangle {
                        x: 0; y: 3
                        width: parent.width; height: 31
                        color: root.colShadow
                    }

                    Rectangle {
                        x: 0; y: prevMouse.pressed ? 2 : 0
                        width: parent.width; height: 31
                        color: prevMouse.containsMouse ? root.colSurfaceAccent : root.colSurface2
                        border.width: 2
                        border.color: prevMouse.containsMouse ? root.colAccent : root.colOutline

                        // Pixel |<< glyph
                        Row {
                            anchors.centerIn: parent
                            spacing: 2

                            Rectangle { width: 3; height: 12; color: root.colText }
                            Canvas {
                                id: prevGlyphCanvas

                                width: 9; height: 12
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.fillStyle = root.colText.toString();
                                    ctx.fillRect(6, 0, 3, 12);
                                    ctx.fillRect(3, 2, 3, 8);
                                    ctx.fillRect(0, 4, 3, 4);
                                }
                                Connections {
                                    target: root
                                    function onColTextChanged() { prevGlyphCanvas.requestPaint(); }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: prevMouse

                        anchors.fill: parent
                        enabled: root.controlsInteractive && root.canGoPrevious
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.playTick();
                            if (root.media)
                                root.media.previous();
                        }
                    }
                }

                // Play / Pause
                Item {
                    id: playBtn

                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    opacity: root.hasPlayer ? 1 : 0.45

                    Rectangle {
                        x: 0; y: 3
                        width: parent.width; height: 31
                        color: root.colShadow
                    }

                    Rectangle {
                        x: 0; y: playMouse.pressed ? 2 : 0
                        width: parent.width; height: 31
                        color: root.isPlaying ? root.colAccent : (playMouse.containsMouse ? root.colSurfaceAccent : root.colSurface2)
                        border.width: 2
                        border.color: root.isPlaying ? root.colOutlineContrast : root.colAccent

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            // Pixel pause bars
                            Row {
                                visible: root.isPlaying
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Rectangle { width: 4; height: 12; color: root.colSurface0 }
                                Rectangle { width: 4; height: 12; color: root.colSurface0 }
                            }

                            // Pixel play triangle
                            Canvas {
                                id: playGlyphCanvas

                                visible: !root.isPlaying
                                width: 10
                                height: 12
                                anchors.verticalCenter: parent.verticalCenter
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.fillStyle = root.colAccent.toString();
                                    ctx.fillRect(0, 0, 3, 12);
                                    ctx.fillRect(3, 2, 3, 8);
                                    ctx.fillRect(6, 4, 3, 4);
                                }
                                Connections {
                                    target: root
                                    function onColAccentChanged() { playGlyphCanvas.requestPaint(); }
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.isPlaying ? "PAUSE" : "PLAY"
                                font.family: root.fontDisplay
                                font.pixelSize: 11
                                font.bold: true
                                color: root.isPlaying ? root.colSurface0 : root.colText
                            }
                        }
                    }

                    MouseArea {
                        id: playMouse

                        anchors.fill: parent
                        enabled: root.controlsInteractive
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.playTick();
                            if (root.media)
                                root.media.togglePlaying();
                        }
                    }
                }

                // Next
                Item {
                    id: nextBtn

                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 34
                    opacity: root.hasPlayer && root.canGoNext ? 1 : 0.45

                    Rectangle {
                        x: 0; y: 3
                        width: parent.width; height: 31
                        color: root.colShadow
                    }

                    Rectangle {
                        x: 0; y: nextMouse.pressed ? 2 : 0
                        width: parent.width; height: 31
                        color: nextMouse.containsMouse ? root.colSurfaceAccent : root.colSurface2
                        border.width: 2
                        border.color: nextMouse.containsMouse ? root.colAccent : root.colOutline

                        // Pixel >>| glyph
                        Row {
                            anchors.centerIn: parent
                            spacing: 2

                            Canvas {
                                id: nextGlyphCanvas

                                width: 9; height: 12
                                onPaint: {
                                    const ctx = getContext("2d");
                                    ctx.clearRect(0, 0, width, height);
                                    ctx.fillStyle = root.colText.toString();
                                    ctx.fillRect(0, 0, 3, 12);
                                    ctx.fillRect(3, 2, 3, 8);
                                    ctx.fillRect(6, 4, 3, 4);
                                }
                                Connections {
                                    target: root
                                    function onColTextChanged() { nextGlyphCanvas.requestPaint(); }
                                }
                            }
                            Rectangle { width: 3; height: 12; color: root.colText }
                        }
                    }

                    MouseArea {
                        id: nextMouse

                        anchors.fill: parent
                        enabled: root.controlsInteractive && root.canGoNext
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.playTick();
                            if (root.media)
                                root.media.next();
                        }
                    }
                }
            }
        }
    }
}
