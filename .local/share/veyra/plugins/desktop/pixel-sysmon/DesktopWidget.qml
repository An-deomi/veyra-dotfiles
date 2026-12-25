import QtQuick
import QtQuick.Layouts

// Native Veyra v2 Desktop Widget: Pixel Cyber-Deck (Zero-Daemon System Monitor).
// Pure QtQuick + QtQuick.Layouts + Canvas; zero qs.Core imports, zero
// Qt5Compat.GraphicalEffects, zero extra daemons (uses pluginApi.system).
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var colors: pluginApi ? pluginApi.colors : null
    readonly property var eco: pluginApi ? pluginApi.eco : null
    readonly property var sys: pluginApi ? pluginApi.system : null
    readonly property bool editMode: Boolean(pluginApi && pluginApi.editMode)
    readonly property bool ecoMax: Boolean(eco && eco.isMax)
    readonly property bool desktopCovered: Boolean(eco && eco.desktopCovered)
    readonly property var widgetData: (pluginApi && pluginApi.widgetData && typeof pluginApi.widgetData === "object")
        ? pluginApi.widgetData
        : ({})

    // Persisted preferences
    readonly property string frameMode: String(widgetData.frameMode || "card") === "float" ? "float" : "card"
    readonly property bool showNet: widgetData.showNet !== false
    readonly property bool isCard: frameMode === "card"

    // Live Matugen / Veyra palette with safe pre-injection defaults
    readonly property color colSurface0: tokens ? tokens.surface0 : (colors ? colors.opaqueBg : "#111018")
    readonly property color colSurface1: tokens ? tokens.surface1 : (colors ? colors.bgSecondary : "#1b1826")
    readonly property color colSurface2: tokens ? tokens.surface2 : (colors ? colors.bgTertiary : "#252136")
    readonly property color colSurfaceAccent: tokens ? tokens.surfaceAccentWarm : (colors ? colors.bgAccent : "#31244a")
    readonly property color colText: tokens ? tokens.textPrimary : (colors ? colors.fg : "#e8e3f5")
    readonly property color colMuted: tokens ? tokens.textMuted : (colors ? colors.muted : "#9c95b0")
    readonly property color colAccent: tokens ? tokens.accent : (colors ? colors.accent : "#a77ef5")
    readonly property color colAccentAlt: tokens ? tokens.accentComplementary : (colors ? colors.accentComplementary : "#f57eb6")
    readonly property color colDanger: tokens ? tokens.danger : "#f38ba8"
    readonly property color colOutline: tokens ? tokens.outlineStrong : (colors ? colors.border : "#5c5375")
    readonly property color colShadow: tokens ? tokens.hardShadowColor : "#b8000000"
    readonly property string fontDisplay: tokens ? tokens.displayFontFamily : "monospace"

    // Live metrics from shared ref-counted pluginApi.system
    readonly property int cpuPct: sys ? Math.max(0, Math.min(100, Number(sys.cpuPercent || 0))) : 0
    readonly property int memPct: sys ? Math.max(0, Math.min(100, Number(sys.memPercent || 0))) : 0
    readonly property real memUsedGb: sys ? Number(sys.memUsedGb || 0) : 0
    readonly property real memTotalGb: sys ? Number(sys.memTotalGb || 0) : 0
    readonly property int cpuTempC: sys && sys.cpuTempC !== undefined ? Number(sys.cpuTempC) : -1
    readonly property bool hasTemp: cpuTempC >= 0
    readonly property int batPct: sys ? Math.max(0, Math.min(100, Number(sys.batteryPercent || 0))) : 0
    readonly property bool hasBattery: Boolean(sys && sys.hasBattery)
    readonly property string batStatus: sys ? String(sys.batteryStatus || "") : ""
    readonly property real downBps: sys ? Number(sys.downloadBps || 0) : 0
    readonly property real upBps: sys ? Number(sys.uploadBps || 0) : 0
    readonly property var cpuHistory: (sys && Array.isArray(sys.history)) ? sys.history : []

    readonly property int shadowOffset: 4
    readonly property bool wantSubscribed: Boolean(root.sys && !root.desktopCovered)

    implicitWidth: 268
    implicitHeight: 196

    function syncSubscription() {
        if (root.sys && typeof root.sys.setSubscribed === "function")
            root.sys.setSubscribed(root.wantSubscribed);
    }

    function formatSpeed(bps) {
        const v = Math.max(0, Number(bps) || 0);
        if (v < 1024)
            return Math.round(v) + "B";
        if (v < 1024 * 1024)
            return (v / 1024).toFixed(v < 10240 ? 1 : 0) + "K";
        return (v / (1024 * 1024)).toFixed(1) + "M";
    }

    function persistData(patch) {
        if (pluginApi && typeof pluginApi.updateWidgetData === "function")
            pluginApi.updateWidgetData(patch);
    }

    function playSound(kind) {
        if (pluginApi && typeof pluginApi.playUiSound === "function")
            pluginApi.playUiSound(kind);
    }

    function requestCanvasPaint() {
        if (barsCanvas.available)
            barsCanvas.requestPaint();
        if (sparkCanvas.available)
            sparkCanvas.requestPaint();
    }

    onPluginApiChanged: syncSubscription()
    onWantSubscribedChanged: syncSubscription()
    onCpuPctChanged: requestCanvasPaint()
    onMemPctChanged: requestCanvasPaint()
    onCpuTempCChanged: requestCanvasPaint()
    onBatPctChanged: requestCanvasPaint()
    onCpuHistoryChanged: {
        if (sparkCanvas.available)
            sparkCanvas.requestPaint();
    }
    onIsCardChanged: requestCanvasPaint()
    onColAccentChanged: requestCanvasPaint()
    onColAccentAltChanged: requestCanvasPaint()
    onColDangerChanged: requestCanvasPaint()
    onColSurface2Changed: requestCanvasPaint()

    Component.onCompleted: {
        syncSubscription();
        requestCanvasPaint();
    }

    Component.onDestruction: {
        if (root.sys && typeof root.sys.setSubscribed === "function")
            root.sys.setSubscribed(false);
    }

    HoverHandler {
        id: cardHover
    }

    // Hard-offset shadow (strictly inside bounds)
    Rectangle {
        visible: root.isCard
        x: root.shadowOffset
        y: root.shadowOffset
        width: Math.max(0, root.width - root.shadowOffset)
        height: Math.max(0, root.height - root.shadowOffset)
        radius: 6
        color: root.colShadow
    }

    // Main Neo-Cartoon frame
    Rectangle {
        id: cardBody

        x: 0
        y: 0
        width: root.isCard ? Math.max(0, root.width - root.shadowOffset) : root.width
        height: root.isCard ? Math.max(0, root.height - root.shadowOffset) : root.height
        radius: 6
        color: root.isCard ? root.colSurface0 : "transparent"
        border.width: root.isCard ? 2 : 0
        border.color: root.colOutline

        // Tiny pixel corner screws in Card mode
        Rectangle { visible: root.isCard; x: 5; y: 5; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }
        Rectangle { visible: root.isCard; x: parent.width - 8; y: 5; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }
        Rectangle { visible: root.isCard; x: 5; y: parent.height - 8; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }
        Rectangle { visible: root.isCard; x: parent.width - 8; y: parent.height - 8; width: 3; height: 3; color: root.colOutline; opacity: 0.65 }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.topMargin: 10
            anchors.bottomMargin: 10
            spacing: 7

            // Header bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    width: 6
                    height: 6
                    color: root.cpuPct >= 85 ? root.colDanger : root.colAccent
                    Layout.alignment: Qt.AlignVCenter
                }

                Text {
                    text: "CYBER-DECK"
                    font.family: root.fontDisplay
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 0.9
                    color: root.isCard ? root.colMuted : root.colText
                    style: root.isCard ? Text.Normal : Text.Outline
                    styleColor: root.colShadow
                    Layout.alignment: Qt.AlignVCenter
                }

                Item { Layout.fillWidth: true }

                // Hover-only quick pills (hidden in Edit Mode)
                Row {
                    visible: cardHover.hovered && !root.editMode
                    spacing: 4
                    Layout.alignment: Qt.AlignVCenter

                    Rectangle {
                        implicitWidth: netPillTxt.implicitWidth + 8
                        implicitHeight: 17
                        radius: 3
                        color: root.showNet ? root.colSurfaceAccent : root.colSurface1
                        border.width: 1
                        border.color: root.showNet ? root.colAccent : root.colOutline

                        Text {
                            id: netPillTxt
                            anchors.centerIn: parent
                            text: "NET"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.showNet ? root.colAccent : root.colMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playSound("ui-tick");
                                root.persistData({ "showNet": !root.showNet });
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: framePillTxt.implicitWidth + 8
                        implicitHeight: 17
                        radius: 3
                        color: root.colSurface1
                        border.width: 1
                        border.color: root.colOutline

                        Text {
                            id: framePillTxt
                            anchors.centerIn: parent
                            text: root.isCard ? "CARD" : "FLOAT"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.colText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playSound("ui-tick");
                                root.persistData({ "frameMode": root.isCard ? "float" : "card" });
                            }
                        }
                    }
                }

                Text {
                    visible: !(cardHover.hovered && !root.editMode)
                    text: root.ecoMax ? "ECO" : "LIVE"
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: root.ecoMax ? root.colAccentAlt : root.colAccent
                    style: root.isCard ? Text.Normal : Text.Outline
                    styleColor: root.colShadow
                    Layout.alignment: Qt.AlignVCenter
                }
            }

            // Readout labels + discrete segmented LED Canvas
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 68
                spacing: 8

                ColumnLayout {
                    Layout.preferredWidth: 52
                    Layout.fillHeight: true
                    spacing: 4

                    Text {
                        Layout.fillWidth: true
                        text: "CPU " + root.cpuPct + "%"
                        font.family: root.fontDisplay
                        font.pixelSize: 9
                        font.bold: true
                        color: root.colText
                        style: root.isCard ? Text.Normal : Text.Outline
                        styleColor: root.colShadow
                        Layout.fillHeight: true
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: "RAM " + root.memPct + "%"
                        font.family: root.fontDisplay
                        font.pixelSize: 9
                        font.bold: true
                        color: root.colText
                        style: root.isCard ? Text.Normal : Text.Outline
                        styleColor: root.colShadow
                        Layout.fillHeight: true
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.hasTemp
                            ? ("TMP " + root.cpuTempC + "°")
                            : ("BAT " + root.batPct + "%")
                        font.family: root.fontDisplay
                        font.pixelSize: 9
                        font.bold: true
                        color: (root.hasTemp && root.cpuTempC >= 80) ? root.colDanger : root.colText
                        style: root.isCard ? Text.Normal : Text.Outline
                        styleColor: root.colShadow
                        Layout.fillHeight: true
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                Canvas {
                    id: barsCanvas

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    smooth: false
                    onAvailableChanged: if (available) requestPaint()
                    onWidthChanged: if (available) requestPaint()
                    onHeightChanged: if (available) requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        const rows = [
                            { frac: root.cpuPct / 100.0, col: root.colAccent, warn: root.cpuPct >= 85 },
                            { frac: root.memPct / 100.0, col: root.colAccentAlt, warn: root.memPct >= 88 },
                            {
                                frac: root.hasTemp
                                    ? Math.max(0, Math.min(1, (root.cpuTempC - 25) / 70.0))
                                    : (root.batPct / 100.0),
                                col: root.hasTemp ? root.colAccent : root.colAccentAlt,
                                warn: root.hasTemp ? (root.cpuTempC >= 80) : (root.batPct <= 15)
                            }
                        ];

                        const segs = 16;
                        const gapX = 2;
                        const gapY = 4;
                        const rowH = Math.max(8, Math.floor((height - gapY * (rows.length - 1)) / rows.length));
                        const segW = Math.max(3, Math.floor((width - gapX * (segs - 1)) / segs));
                        const usedW = segs * segW + (segs - 1) * gapX;
                        const startX = Math.floor((width - usedW) / 2);

                        for (let r = 0; r < rows.length; r++) {
                            const info = rows[r];
                            const y = r * (rowH + gapY);
                            const lit = Math.round(Math.max(0, Math.min(1, info.frac)) * segs);
                            for (let s = 0; s < segs; s++) {
                                const x = startX + s * (segW + gapX);
                                if (s < lit) {
                                    ctx.fillStyle = (info.warn && s >= segs - 3)
                                        ? root.colDanger.toString()
                                        : info.col.toString();
                                    ctx.fillRect(x, y, segW, rowH);
                                    // Crisp 1px top highlight edge
                                    ctx.fillStyle = "rgba(255,255,255,0.22)";
                                    ctx.fillRect(x, y, segW, 2);
                                } else {
                                    ctx.fillStyle = root.isCard
                                        ? root.colSurface2.toString()
                                        : "rgba(0,0,0,0.38)";
                                    ctx.fillRect(x, y, segW, rowH);
                                }
                            }
                        }
                    }
                }
            }

            // 24-bar stepped pixel CPU history sparkline
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 42
                radius: 3
                color: root.isCard ? root.colSurface1 : Qt.rgba(0, 0, 0, 0.35)
                border.width: root.isCard ? 2 : 1
                border.color: root.colOutline

                Canvas {
                    id: sparkCanvas

                    anchors.fill: parent
                    anchors.margins: 5
                    smooth: false
                    onAvailableChanged: if (available) requestPaint()
                    onWidthChanged: if (available) requestPaint()
                    onHeightChanged: if (available) requestPaint()

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);

                        const maxBars = 24;
                        const gap = 2;
                        const barW = Math.max(2, Math.floor((width - gap * (maxBars - 1)) / maxBars));
                        const totalW = maxBars * barW + (maxBars - 1) * gap;
                        const startX = Math.floor((width - totalW) / 2);
                        const hist = root.cpuHistory;
                        const pad = Math.max(0, maxBars - hist.length);

                        // Subtle pixel baseline
                        ctx.fillStyle = root.colSurface2.toString();
                        ctx.fillRect(startX, height - 2, totalW, 2);

                        for (let i = 0; i < maxBars; i++) {
                            const x = startX + i * (barW + gap);
                            if (i < pad) {
                                ctx.fillStyle = root.colSurface2.toString();
                                ctx.fillRect(x, height - 3, barW, 3);
                                continue;
                            }
                            const val = Math.max(0, Math.min(100, Number(hist[i - pad] || 0)));
                            const snappedH = Math.max(3, Math.round(((val / 100.0) * height) / 3) * 3);
                            const y = Math.max(0, height - snappedH);
                            ctx.fillStyle = val >= 85
                                ? root.colDanger.toString()
                                : (i === maxBars - 1 ? root.colAccentAlt.toString() : root.colAccent.toString());
                            ctx.fillRect(x, y, barW, height - y);
                        }
                    }
                }
            }

            // Compact footer readout strip
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: root.memTotalGb > 0
                        ? (root.memUsedGb.toFixed(1) + "/" + root.memTotalGb.toFixed(0) + "G")
                        : "RAM --"
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: root.isCard ? root.colMuted : root.colText
                    style: root.isCard ? Text.Normal : Text.Outline
                    styleColor: root.colShadow
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.hasBattery
                    text: (root.batStatus === "Charging" ? "CHG " : "BAT ") + root.batPct + "%"
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: (!root.hasTemp || root.batPct <= 20) ? root.colAccentAlt : (root.isCard ? root.colMuted : root.colText)
                    style: root.isCard ? Text.Normal : Text.Outline
                    styleColor: root.colShadow
                }

                Text {
                    visible: root.showNet
                    text: "↓" + root.formatSpeed(root.downBps) + " ↑" + root.formatSpeed(root.upBps)
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: root.colAccent
                    style: root.isCard ? Text.Normal : Text.Outline
                    styleColor: root.colShadow
                }
            }
        }
    }
}
