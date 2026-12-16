import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Core.Windows

Item {
    id: root

    property bool isOpen: false
    property string mode: "out"
    signal modeRequested(string requestedMode)
    property var devices: []
    property string defaultName: ""
    property var streams: []
    property string lastRaw: ""
    property real lastAction: 0
    property string pendingStream: ""
    property int pendingVolume: 0
    readonly property bool isOut: mode === "out"
    readonly property string script: Quickshell.shellDir + "/Modules/ControlCenter/scripts/audio.py"
    readonly property string streamKind: isOut ? "sink-input" : "source-output"
    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property int outVolume: (defaultSink && defaultSink.audio) ? Math.round(defaultSink.audio.volume * 100) : 0
    readonly property bool outMuted: (defaultSink && defaultSink.audio) ? defaultSink.audio.muted : false
    readonly property string currentDeviceDesc: (defaultIndex >= 0 && defaultIndex < devices.length) ? devices[defaultIndex].desc : ""
    readonly property var trackedPipewireStreams: Pipewire.nodes.values.filter((node) => node && node.isStream && node.audio !== null)
    readonly property var deviceLabels: {
        let l = [];
        for (let i = 0; i < devices.length; i++)
            l.push(devices[i].desc);

        return l;
    }
    readonly property int defaultIndex: {
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].name === defaultName)
                return i;

        }
        return -1;
    }

    function deviceIndexFor(id) {
        for (let i = 0; i < devices.length; i++) {
            if (devices[i].id === id)
                return i;

        }
        return -1;
    }

    function refresh() {
        if (stateProc.running)
            return ;
        // Do not launch the polling helper during an active audio interaction.
        if (Date.now() - root.lastAction < 900) {
            refreshSoon.restart();
            return;
        }
        stateProc.command = ["python3", root.script, "state", root.mode];
        stateProc.running = true;
    }

    function touch() {
        lastAction = Date.now();
        refreshSoon.restart();
    }

    function setDefault(i) {
        if (i < 0 || i >= devices.length)
            return ;

        defaultName = devices[i].name;
        touch();
        Quickshell.execDetached(["pactl", isOut ? "set-default-sink" : "set-default-source", devices[i].name]);
    }

    function moveStream(id, i) {
        if (i < 0 || i >= devices.length)
            return ;

        touch();
        Quickshell.execDetached(["pactl", "move-" + streamKind, String(id), String(devices[i].id)]);
    }

    function pipeNodeForStream(id) {
        const nodes = Pipewire.nodes.values;
        const wantedId = String(id);
        const wantedClass = root.isOut ? "Stream/Output/Audio" : "Stream/Input/Audio";
        for (let i = 0; i < nodes.length; i++) {
            const node = nodes[i];
            if (!node || !node.isStream || !node.audio)
                continue;
            const props = node.properties || {};
            const serial = props["object.serial"] !== undefined ? props["object.serial"] : props["pulse.id"];
            if (String(serial) === wantedId && String(props["media.class"] || "") === wantedClass)
                return node;
        }
        return null;
    }

    function sameStreamLayout(oldStreams, newStreams) {
        if (!oldStreams || oldStreams.length !== newStreams.length)
            return false;
        for (let i = 0; i < newStreams.length; i++) {
            const a = oldStreams[i];
            const b = newStreams[i];
            if (String(a.id) !== String(b.id) || a.app !== b.app || a.media !== b.media || a.device !== b.device || a.muted !== b.muted)
                return false;
        }
        return true;
    }

    function setStreamVolume(id, v) {
        const percent = Math.round(Math.max(0, Math.min(root.isOut ? 150 : 100, v)));
        const pipeNode = root.pipeNodeForStream(id);
        lastAction = Date.now();

        // Direct PipeWire property writes avoid launching pactl for every small slider movement.
        if (pipeNode && pipeNode.audio) {
            const targetVolume = percent / 100;
            if (Math.abs(pipeNode.audio.volume - targetVolume) > 0.004)
                pipeNode.audio.volume = targetVolume;
            refreshSoon.restart();
            return;
        }

        // Keep a pactl fallback for streams not exposed as a matching PipeWire node.
        pendingStream = String(id);
        pendingVolume = percent;
        if (!volTimer.running)
            volTimer.start();
        refreshSoon.restart();
    }

    function toggleMute(id) {
        const pipeNode = root.pipeNodeForStream(id);
        if (pipeNode && pipeNode.audio) {
            pipeNode.audio.muted = !pipeNode.audio.muted;
            lastAction = Date.now();
            refreshSoon.restart();
            return;
        }
        touch();
        Quickshell.execDetached(["pactl", "set-" + streamKind + "-mute", String(id), "toggle"]);
    }

    onModeChanged: {
        devices = [];
        streams = [];
        defaultName = "";
        lastRaw = "";
        refresh();
    }
    onIsOpenChanged: {
        if (isOpen) {
            lastRaw = "";
            refresh();
        }
    }

    PwObjectTracker {
        objects: [Pipewire.defaultAudioSink].concat(root.trackedPipewireStreams)
    }

    Timer {
        interval: 2500
        running: root.isOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        id: refreshSoon

        interval: 1000
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        id: volTimer

        interval: 80
        repeat: false
        onTriggered: Quickshell.execDetached(["pactl", "set-" + root.streamKind + "-volume", root.pendingStream, root.pendingVolume + "%"])
    }

    Process {
        id: stateProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return ;

                if (Date.now() - root.lastAction < 900)
                    return ;

                if (data === root.lastRaw)
                    return ;

                try {
                    let d = JSON.parse(data.trim());
                    root.lastRaw = data;
                    root.devices = d.devices || [];
                    root.defaultName = d["default"] || "";
                    const incomingStreams = d.streams || [];
                    if (!root.sameStreamLayout(root.streams, incomingStreams))
                        root.streams = incomingStreams;
                } catch (e) {
                }
            }
        }

    }

    ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        ScrollBar.vertical: VeyraScrollBar {}

        ColumnLayout {
            width: parent.width
            spacing: Constants.sizeSm

            AudioHeroCard {
                Layout.fillWidth: true
                isOut: root.isOut
                deviceAvailable: root.isOut ? !!(root.defaultSink && root.defaultSink.audio) : AudioService.hasPhysicalMic
                deviceName: root.currentDeviceDesc
                volumePercent: root.isOut ? root.outVolume : AudioService.micVolume
                muted: root.isOut ? root.outMuted : AudioService.micMuted
                streamCount: root.streams.length
                onMuteToggled: {
                    if (root.isOut) {
                        if (root.defaultSink && root.defaultSink.audio)
                            root.defaultSink.audio.muted = !root.defaultSink.audio.muted;
                    } else {
                        AudioService.setMicMuted(!AudioService.micMuted);
                    }
                }
            }

            // Segmented Output | Input navigation pills matching Neo-Cartoon controls
            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: false
                Layout.preferredHeight: 36
                Layout.maximumHeight: 36
                spacing: 8

                Repeater {
                    model: [
                        { "label": "Output", "value": "out", "icon": "pixel-volume" },
                        { "label": "Input", "value": "in", "icon": "pixel-mic" }
                    ]

                    delegate: Item {
                        id: modePill

                        required property var modelData
                        readonly property bool selected: root.mode === modelData.value

                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: 36
                        Layout.maximumHeight: 36

                        Rectangle {
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: modeMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: modePill.selected
                                ? Tokens.accent
                                : (modeMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: modePill.selected
                                ? Tokens.outlineContrast
                                : (modeMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                            Behavior on y {
                                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                            }

                            Behavior on color {
                                ColorAnimation { duration: Constants.animFast }
                            }

                            Behavior on border.color {
                                ColorAnimation { duration: Constants.animFast }
                            }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: Constants.sizeXs

                                SvgIcon {
                                    icon: modePill.modelData.icon
                                    crisp: true
                                    iconSize: 15
                                    iconColor: modePill.selected
                                        ? Tokens.surface0
                                        : (modeMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
                                    flat: true
                                }

                                ThemedText {
                                    text: modePill.modelData.label
                                    customSize: Constants.sizeXs + 2
                                    font.bold: true
                                    color: modePill.selected
                                        ? Tokens.surface0
                                        : (modeMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
                                }
                            }
                        }

                        MouseArea {
                            id: modeMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (!modePill.selected)
                                    root.modeRequested(modePill.modelData.value);
                            }
                        }
                    }
                }
            }

            // Master level & default device routing card
            Card {
                Layout.fillWidth: true
                cardRadius: Tokens.radiusLg
                backgroundColor: Tokens.surface1
                borderColor: Tokens.outlineSubtle
                contentPadding: 10

                ColumnLayout {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    spacing: Constants.sizeXs

                    ThemedText {
                        text: "MASTER & ROUTING"
                        customSize: Constants.sizeXs + 1
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: Tokens.textMuted
                    }

                    VolumeSlider {
                        id: masterOutputSlider
                        visible: root.isOut
                        Layout.fillWidth: true
                        label: "Master output"
                    }

                    Rectangle {
                        visible: root.isOut && masterOutputSlider.volume > 100
                        Layout.fillWidth: true
                        implicitHeight: boostRow.implicitHeight + Constants.sizeXs * 2
                        radius: Tokens.radiusSm
                        color: Tokens.dangerTint
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.danger

                        RowLayout {
                            id: boostRow
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Constants.sizeXs
                            spacing: Constants.sizeXs

                            SvgIcon {
                                icon: "pixel-warning"
                                crisp: true
                                iconSize: 14
                                flat: true
                                iconColor: Tokens.danger
                            }

                            ThemedText {
                                text: "Volume boost (>100%) is active and may clip audio."
                                customSize: Constants.sizeXs + 1
                                color: Tokens.textPrimary
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                        }
                    }

                    ThemedSlider {
                        visible: !root.isOut
                        Layout.fillWidth: true
                        label: "Microphone input"
                        enabled: AudioService.hasPhysicalMic
                        value: AudioService.micVolume
                        icon: AudioService.micMuted ? "pixel-mic-off" : "pixel-mic"
                        crispIcon: true
                        onMoved: (val) => AudioService.setMicVolume(val)
                        onIconClicked: AudioService.setMicMuted(!AudioService.micMuted)
                    }

                    ThemedText {
                        visible: !root.isOut && !AudioService.hasPhysicalMic
                        text: "No physical microphone detected"
                        customSize: Constants.sizeXs + 1
                        color: Tokens.textMuted
                    }

                    ThemedSelect {
                        id: devSelect

                        Layout.fillWidth: true
                        label: root.isOut ? "Output device" : "Input device"
                        description: root.devices.length === 0 ? "No devices found" : (root.isOut ? "Where new sound plays" : "What new apps record from")
                        comboWidth: 180
                        model: root.deviceLabels
                        onActivated: (index) => root.setDefault(index)

                        Binding {
                            target: devSelect
                            property: "currentIndex"
                            value: root.defaultIndex
                        }
                    }
                }
            }

            // Application Streams section header
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: Constants.size2Xs

                ThemedText {
                    text: root.isOut ? "APPLICATION VOLUME" : "APPLICATION INPUTS"
                    customSize: Constants.sizeXs + 1
                    font.weight: Font.Bold
                    font.letterSpacing: 0.7
                    color: Tokens.textMuted
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: Math.max(24, streamCntLbl.implicitWidth + Constants.sizeSm * 2)
                    implicitHeight: 20
                    radius: height / 2
                    color: root.streams.length > 0 ? Tokens.surfaceAccentWarm : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: root.streams.length > 0 ? Tokens.outlineActive : Tokens.outlineSubtle

                    ThemedText {
                        id: streamCntLbl
                        anchors.centerIn: parent
                        text: String(root.streams.length)
                        customSize: Constants.sizeXs
                        font.bold: true
                        font.features: ({ "tnum": 1 })
                        color: root.streams.length > 0 ? Tokens.accent : Tokens.textMuted
                    }
                }
            }

            Card {
                visible: root.streams.length === 0
                Layout.fillWidth: true
                cardRadius: Tokens.radiusLg
                backgroundColor: Tokens.surface1
                borderColor: Tokens.outlineSubtle
                contentPadding: Constants.sizeMd

                GhostEmptyState {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    iconSize: 36
                    spacing: Constants.sizeXs
                    crisp: true
                    icon: root.isOut ? "pixel-volume-off" : "pixel-mic-off"
                    text: root.isOut ? "No apps playing audio" : "No apps recording audio"
                }
            }

            GridLayout {
                visible: root.streams.length > 0
                Layout.fillWidth: true
                columns: width >= 480 ? 2 : 1
                columnSpacing: 8
                rowSpacing: 8

                Repeater {
                    model: root.streams

                    Card {
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        Layout.alignment: Qt.AlignTop
                        cardRadius: Tokens.radiusMd
                        useBorder: true
                        borderColor: Tokens.outlineSubtle
                        backgroundColor: Tokens.surface1
                        contentPadding: 10

                        ColumnLayout {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            spacing: Constants.sizeXs

                            ThemedSelect {
                                id: appSel

                                Layout.fillWidth: true
                                label: modelData.app
                                description: modelData.media
                                autoFitWidth: false
                                comboWidth: root.width >= 760 ? 180 : 120
                                model: root.deviceLabels
                                onActivated: (index) => root.moveStream(modelData.id, index)

                                Binding {
                                    target: appSel
                                    property: "currentIndex"
                                    value: root.deviceIndexFor(modelData.device)
                                }
                            }

                            ThemedSlider {
                                readonly property var pipeNode: root.pipeNodeForStream(modelData.id)
                                Layout.fillWidth: true
                                enabled: true
                                to: root.isOut ? 150 : 100
                                value: pipeNode && pipeNode.audio ? pipeNode.audio.volume * 100 : modelData.volume
                                icon: (pipeNode && pipeNode.audio ? pipeNode.audio.muted : modelData.muted) ? (root.isOut ? "pixel-volume-off" : "pixel-mic-off") : (root.isOut ? "pixel-volume" : "pixel-mic")
                                crispIcon: true
                                onMoved: (val) => root.setStreamVolume(modelData.id, val)
                                onIconClicked: root.toggleMute(modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }

}
