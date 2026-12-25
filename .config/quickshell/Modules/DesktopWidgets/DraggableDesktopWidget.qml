import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Shared host wrapper for a single desktop widget instance.
// Handles plugin loading, error fallback, pluginApi injection, drag-to-move,
// corner scaling, dashed Neo-Cartoon edit chrome, and right-click menu requests.
Item {
    id: root

    required property string screenName
    required property int widgetIndex
    required property var instanceData
    required property var mediaApi
    required property var ecoApi
    required property var audioApi
    required property var todosApi
    required property var systemApi
    property var snapFn: null
    property var clearGuidesFn: null
    property var systemSubscribeFn: null
    property real screenWidth: 1920
    property real screenHeight: 1080

    readonly property bool editMode: DesktopWidgetRegistry.editMode
    readonly property string pluginId: instanceData && instanceData.pluginId ? String(instanceData.pluginId) : ""
    readonly property var pluginMeta: {
        const _list = PluginService.desktopWidgets;
        return _list ? PluginService.findDesktopWidget(root.pluginId) : null;
    }
    readonly property string pluginName: pluginMeta && pluginMeta.name ? String(pluginMeta.name) : root.pluginId
    readonly property string pluginDir: pluginMeta && pluginMeta.dir ? String(pluginMeta.dir) : ""
    readonly property string entryUrl: pluginMeta && pluginMeta.entryUrl ? String(pluginMeta.entryUrl) : ""
    readonly property real baseWidth: pluginMeta && pluginMeta.defaultWidth ? Number(pluginMeta.defaultWidth) : 240
    readonly property real baseHeight: pluginMeta && pluginMeta.defaultHeight ? Number(pluginMeta.defaultHeight) : 180
    readonly property var widgetData: (instanceData && instanceData.widgetData && typeof instanceData.widgetData === "object")
        ? instanceData.widgetData
        : ({})

    property real liveX: instanceData && instanceData.x !== undefined ? Number(instanceData.x) : 80
    property real liveY: instanceData && instanceData.y !== undefined ? Number(instanceData.y) : 96
    property real liveScale: instanceData && instanceData.scale !== undefined ? Number(instanceData.scale) : 1.0
    property real liveOpacity: instanceData && instanceData.opacity !== undefined
        ? DesktopWidgetRegistry.clampOpacity(instanceData.opacity)
        : 1.0
    property bool isDragging: false
    property bool isResizing: false
    property bool audioSubscribed: false
    property bool systemSubscribed: false

    Component.onDestruction: {
        if (root.audioSubscribed) {
            root.audioSubscribed = false;
            CavaService.pluginConsumerCount = Math.max(0, CavaService.pluginConsumerCount - 1);
        }
        if (root.systemSubscribed) {
            root.systemSubscribed = false;
            if (typeof root.systemSubscribeFn === "function")
                root.systemSubscribeFn(false);
        }
    }

    readonly property Region widgetRegion: Region {
        item: root
    }

    signal contextMenuRequested(int widgetIndex, real screenX, real screenY)

    function syncFromInstanceData() {
        if (isDragging || isResizing || !instanceData)
            return;
        if (instanceData.x !== undefined && Number.isFinite(Number(instanceData.x)))
            liveX = Number(instanceData.x);
        if (instanceData.y !== undefined && Number.isFinite(Number(instanceData.y)))
            liveY = Number(instanceData.y);
        if (instanceData.scale !== undefined && Number.isFinite(Number(instanceData.scale)))
            liveScale = DesktopWidgetRegistry.clampScale(instanceData.scale);
        if (instanceData.opacity !== undefined && Number.isFinite(Number(instanceData.opacity)))
            liveOpacity = DesktopWidgetRegistry.clampOpacity(instanceData.opacity);
        else
            liveOpacity = 1.0;
    }

    function clampX(val) {
        return Math.round(Math.max(0, Math.min(Math.max(0, screenWidth - width), val)));
    }

    function clampY(val) {
        return Math.round(Math.max(0, Math.min(Math.max(0, screenHeight - height), val)));
    }

    onInstanceDataChanged: syncFromInstanceData()

    width: Math.round(baseWidth * liveScale)
    height: Math.round(baseHeight * liveScale)
    x: Math.max(0, Math.min(Math.max(0, screenWidth - width), liveX))
    y: Math.max(0, Math.min(Math.max(0, screenHeight - height), liveY))
    z: ((instanceData && Number(instanceData.zIndex)) || 0) + ((isDragging || isResizing) ? 1000 : 0)

    QtObject {
        id: widgetAudioApi

        readonly property var bars: root.audioApi ? root.audioApi.bars : []
        readonly property bool active: Boolean(root.audioApi && root.audioApi.active)
        readonly property bool hasSignal: Boolean(root.audioApi && root.audioApi.hasSignal)
        readonly property bool isPlaying: Boolean(root.audioApi && root.audioApi.isPlaying)
        readonly property bool subscribed: root.audioSubscribed

        function setSubscribed(wantAudio) {
            const want = Boolean(wantAudio);
            if (want === root.audioSubscribed)
                return;
            root.audioSubscribed = want;
            if (want)
                CavaService.pluginConsumerCount += 1;
            else
                CavaService.pluginConsumerCount = Math.max(0, CavaService.pluginConsumerCount - 1);
        }
    }

    QtObject {
        id: widgetSystemApi

        readonly property int cpuPercent: root.systemApi ? Number(root.systemApi.cpuPercent || 0) : 0
        readonly property real memUsedGb: root.systemApi ? Number(root.systemApi.memUsedGb || 0) : 0
        readonly property real memTotalGb: root.systemApi ? Number(root.systemApi.memTotalGb || 0) : 0
        readonly property int memPercent: root.systemApi ? Number(root.systemApi.memPercent || 0) : 0
        readonly property int cpuTempC: root.systemApi ? Number(root.systemApi.cpuTempC !== undefined ? root.systemApi.cpuTempC : -1) : -1
        readonly property int batteryPercent: root.systemApi ? Number(root.systemApi.batteryPercent || 0) : 0
        readonly property bool hasBattery: Boolean(root.systemApi && root.systemApi.hasBattery)
        readonly property string batteryStatus: root.systemApi ? String(root.systemApi.batteryStatus || "") : ""
        readonly property string powerProfile: root.systemApi ? String(root.systemApi.powerProfile || "") : ""
        readonly property real downloadBps: root.systemApi ? Number(root.systemApi.downloadBps || 0) : 0
        readonly property real uploadBps: root.systemApi ? Number(root.systemApi.uploadBps || 0) : 0
        readonly property bool active: Boolean(root.systemApi && root.systemApi.active)
        readonly property var history: root.systemApi && root.systemApi.history ? root.systemApi.history : []
        readonly property bool subscribed: root.systemSubscribed

        function setSubscribed(wantSystem) {
            const want = Boolean(wantSystem);
            if (want === root.systemSubscribed)
                return;
            root.systemSubscribed = want;
            if (typeof root.systemSubscribeFn === "function")
                root.systemSubscribeFn(want);
        }
    }

    QtObject {
        id: widgetPluginApi

        readonly property string pluginId: root.pluginId
        readonly property string pluginDir: root.pluginDir
        readonly property string screenName: root.screenName
        readonly property int widgetIndex: root.widgetIndex
        readonly property var widgetData: root.widgetData
        readonly property bool editMode: root.editMode
        readonly property real widgetScale: root.liveScale
        readonly property var tokens: Tokens
        readonly property var theme: ThemeService
        readonly property var colors: Theme
        readonly property var media: root.mediaApi
        readonly property var eco: root.ecoApi
        readonly property var audio: widgetAudioApi
        readonly property var todos: root.todosApi
        readonly property var system: widgetSystemApi

        function updateWidgetData(props) {
            DesktopWidgetRegistry.updateWidgetData(root.screenName, root.widgetIndex, {
                "widgetData": props
            });
        }

        function playUiSound(kind) {
            SettingsService.playUiSound(kind);
        }
    }

    Item {
        id: scaledContent

        width: root.baseWidth
        height: root.baseHeight
        transformOrigin: Item.TopLeft
        scale: root.liveScale

        Loader {
            id: pluginLoader

            anchors.fill: parent
            active: root.entryUrl !== ""
            source: root.entryUrl
            opacity: root.liveOpacity
            onLoaded: {
                if (item && "pluginApi" in item)
                    item.pluginApi = widgetPluginApi;
            }
        }

        // Safe Neo-Cartoon error / missing-plugin fallback card
        Item {
            id: errorFallback

            anchors.fill: parent
            visible: pluginLoader.status === Loader.Error || (PluginService.loaded && root.entryUrl === "")

            Rectangle {
                x: 0
                y: Tokens.cardShadowOffset
                width: parent.width
                height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                radius: Tokens.radiusMd
                color: Tokens.hardShadowColor
            }

            Rectangle {
                anchors.fill: parent
                anchors.bottomMargin: Tokens.cardShadowOffset
                radius: Tokens.radiusMd
                color: Tokens.dangerTint
                border.width: Tokens.outlineWidth
                border.color: Tokens.danger

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Tokens.spaceMd
                    spacing: Tokens.spaceXs

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Tokens.spaceXs

                        SvgIcon {
                            icon: "pixel-warning"
                            crisp: true
                            iconSize: 18
                            iconColor: Tokens.danger
                            flat: true
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: "Widget Error"
                            customSize: Tokens.fontBody
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.danger
                            elide: Text.ElideRight
                        }
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: root.pluginId || "unknown-plugin"
                        customSize: Tokens.fontCaption
                        font.bold: true
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        text: root.entryUrl === ""
                            ? "Plugin not found in ~/.local/share/veyra/plugins/desktop/."
                            : "Could not load DesktopWidget.qml. Check shell logs for QML errors."
                        customSize: Tokens.fontMicro + 1
                        color: Tokens.textMuted
                        wrapMode: Text.WordWrap
                    }

                    VeyraButton {
                        Layout.alignment: Qt.AlignRight
                        variant: "danger"
                        implicitHeight: 28
                        text: "Remove"
                        onClicked: DesktopWidgetRegistry.removeWidget(root.screenName, root.widgetIndex)
                    }
                }
            }
        }
    }

    // ── Edit Mode Chrome (100% hidden & disabled when editMode is false) ────────
    Canvas {
        id: dashedOutline

        anchors.fill: parent
        anchors.margins: -3
        z: 15
        visible: root.editMode
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()

        Connections {
            target: Tokens
            function onOutlineActiveChanged() {
                if (dashedOutline.visible)
                    dashedOutline.requestPaint();
            }
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.save();
            ctx.strokeStyle = Tokens.outlineActive.toString();
            ctx.lineWidth = 2;
            if (typeof ctx.setLineDash === "function")
                ctx.setLineDash([7, 5]);
            ctx.strokeRect(1.5, 1.5, Math.max(1, width - 3), Math.max(1, height - 3));
            ctx.restore();
        }
    }

    // Subtle edit-mode pill label
    Rectangle {
        z: 25
        visible: root.editMode
        x: 0
        y: -height - 6
        implicitWidth: editLabel.implicitWidth + 12
        implicitHeight: 20
        radius: Tokens.radiusSm
        color: Tokens.surface0
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineActive

        ThemedText {
            id: editLabel

            anchors.centerIn: parent
            text: root.pluginName + " · " + Math.round(root.liveScale * 100) + "%"
                + (root.liveOpacity < 0.995 ? (" · " + Math.round(root.liveOpacity * 100) + "% op") : "")
            customSize: 10
            font.family: Tokens.displayFontFamily
            font.bold: true
            color: Tokens.accent
        }
    }

    // Drag & right-click area (active only in edit mode)
    MouseArea {
        id: dragArea

        property real startParentX: 0
        property real startParentY: 0
        property real originX: 0
        property real originY: 0

        anchors.fill: parent
        z: 20
        visible: root.editMode
        enabled: root.editMode
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

        onPressed: (mouse) => {
            const pt = dragArea.mapToItem(root.parent, mouse.x, mouse.y);
            if (mouse.button === Qt.RightButton) {
                root.contextMenuRequested(root.widgetIndex, pt.x, pt.y);
                mouse.accepted = true;
                return;
            }
            root.isDragging = true;
            startParentX = pt.x;
            startParentY = pt.y;
            originX = root.x;
            originY = root.y;
        }

        onPositionChanged: (mouse) => {
            if (!root.isDragging)
                return;
            const pt = dragArea.mapToItem(root.parent, mouse.x, mouse.y);
            const rawX = root.clampX(originX + (pt.x - startParentX));
            const rawY = root.clampY(originY + (pt.y - startParentY));
            if (typeof root.snapFn === "function") {
                const uid = root.instanceData && root.instanceData.uid ? String(root.instanceData.uid) : "";
                const skipSnap = Boolean(mouse.modifiers & Qt.ShiftModifier);
                const snapped = root.snapFn(uid, rawX, rawY, root.width, root.height, skipSnap);
                root.liveX = root.clampX(snapped.x);
                root.liveY = root.clampY(snapped.y);
            } else {
                root.liveX = rawX;
                root.liveY = rawY;
            }
        }

        onReleased: (mouse) => {
            if (!root.isDragging || mouse.button !== Qt.LeftButton)
                return;
            root.isDragging = false;
            if (typeof root.clearGuidesFn === "function")
                root.clearGuidesFn();
            DesktopWidgetRegistry.updateWidgetData(root.screenName, root.widgetIndex, {
                "x": root.clampX(root.liveX),
                "y": root.clampY(root.liveY)
            });
        }

        onCanceled: {
            root.isDragging = false;
            if (typeof root.clearGuidesFn === "function")
                root.clearGuidesFn();
            root.syncFromInstanceData();
        }
    }

    // Bottom-right Neo-Cartoon corner scale handle
    Item {
        id: scaleHandle

        width: 24
        height: 24
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -6
        anchors.bottomMargin: -6
        z: 30
        visible: root.editMode

        Rectangle {
            x: 0
            y: 2
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 0
            y: scaleMouse.pressed ? 2 : 0
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: scaleMouse.containsMouse || root.isResizing ? Tokens.accent : Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineActive

            // Pixel diagonal grip dots
            Rectangle {
                x: 13; y: 6; width: 3; height: 3
                color: scaleMouse.containsMouse || root.isResizing ? Tokens.surface0 : Tokens.accent
            }
            Rectangle {
                x: 9; y: 10; width: 3; height: 3
                color: scaleMouse.containsMouse || root.isResizing ? Tokens.surface0 : Tokens.accent
            }
            Rectangle {
                x: 13; y: 10; width: 3; height: 3
                color: scaleMouse.containsMouse || root.isResizing ? Tokens.surface0 : Tokens.accent
            }
            Rectangle {
                x: 5; y: 14; width: 3; height: 3
                color: scaleMouse.containsMouse || root.isResizing ? Tokens.surface0 : Tokens.accent
            }
            Rectangle {
                x: 9; y: 14; width: 3; height: 3
                color: scaleMouse.containsMouse || root.isResizing ? Tokens.surface0 : Tokens.accent
            }
            Rectangle {
                x: 13; y: 14; width: 3; height: 3
                color: scaleMouse.containsMouse || root.isResizing ? Tokens.surface0 : Tokens.accent
            }
        }

        MouseArea {
            id: scaleMouse

            property real startParentX: 0
            property real startParentY: 0
            property real startScale: 1.0

            anchors.fill: parent
            enabled: root.editMode
            hoverEnabled: true
            cursorShape: Qt.SizeFDiagCursor

            onPressed: (mouse) => {
                const pt = scaleMouse.mapToItem(root.parent, mouse.x, mouse.y);
                root.isResizing = true;
                startParentX = pt.x;
                startParentY = pt.y;
                startScale = root.liveScale;
                mouse.accepted = true;
            }

            onPositionChanged: (mouse) => {
                if (!root.isResizing)
                    return;
                const pt = scaleMouse.mapToItem(root.parent, mouse.x, mouse.y);
                const dx = pt.x - startParentX;
                const dy = pt.y - startParentY;
                const delta = Math.abs(dx) >= Math.abs(dy) ? (dx / root.baseWidth) : (dy / root.baseHeight);
                const rawScale = startScale + delta;
                const snapped = Math.round(rawScale * 20) / 20;
                root.liveScale = DesktopWidgetRegistry.clampScale(snapped);
            }

            onReleased: {
                if (!root.isResizing)
                    return;
                root.isResizing = false;
                DesktopWidgetRegistry.updateWidgetData(root.screenName, root.widgetIndex, {
                    "scale": root.liveScale,
                    "x": root.clampX(root.liveX),
                    "y": root.clampY(root.liveY)
                });
            }

            onCanceled: {
                root.isResizing = false;
                root.syncFromInstanceData();
            }
        }
    }
}
