import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool arenaActive: false
    property bool _wsGaming: false
    readonly property bool effectiveArenaActive: root.arenaActive || root._wsGaming
    property bool _initialized: false
    property bool _wasActive: false
    property double sessionStartMs: 0
    property string activeGameName: ""
    readonly property int enterDurationMs: Math.max(400, Math.round((SettingsService.bossArenaBannerDuration > 0 ? SettingsService.bossArenaBannerDuration : 2.0) * 1000))
    property bool overlayVisible: false
    property string bannerMode: "enter"
    property string bannerText: ""
    property real bannerOpacity: 1.0

    function formatDuration(totalSeconds) {
        const s = Math.max(1, Math.round(totalSeconds));
        if (s >= 3600) {
            const h = Math.floor(s / 3600);
            const m = Math.floor((s % 3600) / 60);
            return m > 0 ? (h + "h " + m + "m") : (h + "h");
        }
        if (s >= 60) {
            const m = Math.floor(s / 60);
            const rem = s % 60;
            return rem > 0 ? (m + "m " + rem + "s") : (m + "m");
        }
        return s + "s";
    }

    function triggerEnter() {
        root.sessionStartMs = Date.now();
        root.activeGameName = "";
        SettingsService.playUiSound("arena-chime");
        root.bannerMode = "enter";
        root.bannerText = "ENTERING ARENA — HUD HIDDEN";
        exitTimer.stop();
        enterFadeOutTimer.stop();
        enterFinishTimer.stop();
        root.bannerOpacity = 1.0;
        root.overlayVisible = true;
        enterFadeOutTimer.start();
        enterFinishTimer.start();
        detectGameProc.running = false;
        detectGameProc.command = ["python3", Quickshell.shellDir + "/Scripts/system/game_library.py", "detect-active"];
        detectGameProc.running = true;
    }

    function triggerExit(overrideSeconds) {
        const elapsedSec = (overrideSeconds !== undefined && overrideSeconds > 0)
            ? overrideSeconds
            : Math.max(1, Math.round((Date.now() - (root.sessionStartMs > 0 ? root.sessionStartMs : Date.now())) / 1000));
        const game = root.activeGameName;
        SettingsService.playUiSound("arena-exit");
        AppState.lastArenaGame = game;
        AppState.lastArenaDurationSec = elapsedSec;
        AppState.lastArenaExitMs = Date.now();
        root.bannerMode = "exit";
        root.bannerText = "Survived " + root.formatDuration(elapsedSec) + (game !== "" ? (" in " + game) : "") + ". Back to civilization.";
        if (!XdgPaths.safeTestMode) {
            logSessionProc.running = false;
            logSessionProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/system/game_library.py",
                "log-session",
                game !== "" ? game : "Gaming Session",
                String(elapsedSec)
            ];
            logSessionProc.running = true;
        }
        enterFadeOutTimer.stop();
        enterFinishTimer.stop();
        root.bannerOpacity = 1.0;
        root.overlayVisible = true;
        exitTimer.restart();
    }

    Component.onCompleted: {
        root._wasActive = root.effectiveArenaActive;
        if (root.effectiveArenaActive)
            root.sessionStartMs = Date.now();
        root._initialized = true;
    }

    onEffectiveArenaActiveChanged: {
        if (!root._initialized) {
            root._wasActive = root.effectiveArenaActive;
            return;
        }
        if (root.effectiveArenaActive === root._wasActive)
            return;
        root._wasActive = root.effectiveArenaActive;
        if (root.effectiveArenaActive)
            root.triggerEnter();
        else
            root.triggerExit();
    }

    Connections {
        target: Hyprland
        ignoreUnknownSignals: true

        function onRawEvent(event) {
            if (!event || !event.name)
                return;
            if (event.name === "workspace") {
                root._wsGaming = String(event.data || "").trim() === "gaming";
            } else if (event.name === "workspacev2") {
                const raw = String(event.data || "");
                const commaIdx = raw.indexOf(",");
                const wsName = (commaIdx >= 0 ? raw.slice(commaIdx + 1) : raw).trim();
                root._wsGaming = (wsName === "gaming");
            } else if (event.name === "openwindow" && root.effectiveArenaActive && root.activeGameName === "") {
                const raw = String(event.data || "");
                const parts = raw.split(",");
                if (parts.length >= 4 && parts[1].trim() === "gaming") {
                    detectGameProc.running = false;
                    detectGameProc.command = [
                        "python3",
                        Quickshell.shellDir + "/Scripts/system/game_library.py",
                        "detect-active",
                        parts[2].trim(),
                        parts.slice(3).join(",").trim()
                    ];
                    detectGameProc.running = true;
                }
            }
        }
    }

    Process {
        id: detectGameProc

        stdout: StdioCollector {
            id: detectGameOut
        }

        onExited: (code) => {
            if (code !== 0)
                return;
            try {
                const parsed = JSON.parse((detectGameOut.text || "").trim());
                const game = parsed && parsed.game ? String(parsed.game).trim() : "";
                if (game !== "") {
                    root.activeGameName = game;
                    if (root.overlayVisible && root.bannerMode === "enter")
                        root.bannerText = "ENTERING ARENA — " + game.toUpperCase();
                }
            } catch (e) {
            }
        }
    }

    Process {
        id: logSessionProc
    }

    IpcHandler {
        target: "bossArena"

        function previewEnter() {
            root.triggerEnter();
        }

        function previewExit(seconds: int) {
            root.triggerExit(seconds > 0 ? seconds : 42);
        }
    }

    Timer {
        id: enterFadeOutTimer

        interval: Math.max(200, root.enterDurationMs - 80)
        repeat: false
        onTriggered: root.bannerOpacity = 0.0
    }

    Timer {
        id: enterFinishTimer

        interval: root.enterDurationMs
        repeat: false
        onTriggered: {
            root.overlayVisible = false;
            root.bannerOpacity = 1.0;
        }
    }

    Timer {
        id: exitTimer

        interval: 3200
        repeat: false
        onTriggered: {
            root.overlayVisible = false;
            root.bannerOpacity = 1.0;
        }
    }

    LazyLoader {
        id: windowLoader

        active: root.overlayVisible

        component: Component {
            PanelWindow {
                id: bannerWindow

                readonly property bool isEnter: root.bannerMode === "enter"

                WlrLayershell.namespace: "veyra-boss-arena"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.exclusionMode: ExclusionMode.Ignore
                focusable: false
                surfaceFormat.opaque: false
                color: "transparent"
                visible: root.overlayVisible
                implicitHeight: bannerFrame.y + bannerFrame.height + 24

                anchors {
                    top: true
                    left: true
                    right: true
                }

                // 100% non-interactive click-through HUD banner
                mask: Region {
                }

                Item {
                    id: bannerFrame

                    anchors.horizontalCenter: parent.horizontalCenter
                    y: bannerWindow.isEnter ? 88 : 52
                    width: Math.min(parent.width - 48, contentRow.implicitWidth + (bannerWindow.isEnter ? 36 : 28))
                    height: bannerWindow.isEnter ? 46 : 38
                    opacity: root.bannerOpacity

                    Behavior on opacity {
                        NumberAnimation {
                            duration: 80
                            easing.type: Easing.OutQuad
                        }
                    }

                    // Hard pixel drop shadow
                    Rectangle {
                        x: 4
                        y: 4
                        width: parent.width
                        height: parent.height
                        radius: 0
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        id: plaque

                        anchors.fill: parent
                        radius: 0
                        color: Theme.opaqueBg
                        border.width: 2
                        border.color: Theme.accent

                        // Inner pixel accent corner ticks for retro HUD look
                        Rectangle { x: 4; y: 4; width: 4; height: 2; color: Theme.accent; visible: bannerWindow.isEnter }
                        Rectangle { x: 4; y: 4; width: 2; height: 4; color: Theme.accent; visible: bannerWindow.isEnter }
                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 4; height: 2; color: Theme.accent; visible: bannerWindow.isEnter }
                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 2; height: 4; color: Theme.accent; visible: bannerWindow.isEnter }

                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 2
                            height: 2
                            color: Theme.accent
                            visible: bannerWindow.isEnter
                        }

                        RowLayout {
                            id: contentRow

                            anchors.centerIn: parent
                            spacing: 10

                            SvgIcon {
                                icon: "pixel-gamepad"
                                crisp: true
                                iconSize: bannerWindow.isEnter ? 18 : 16
                                iconColor: Theme.accent
                                flat: true
                                Layout.alignment: Qt.AlignVCenter
                            }

                            ThemedText {
                                text: root.bannerText
                                customSize: bannerWindow.isEnter ? 13 : 12
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: bannerWindow.isEnter ? 1.1 : 0.2
                                color: bannerWindow.isEnter ? Theme.accent : Tokens.textPrimary
                                Layout.alignment: Qt.AlignVCenter
                            }
                        }
                    }
                }
            }
        }
    }
}
