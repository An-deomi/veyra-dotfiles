import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar
import qs.Modules.Bar.Components

Item {
    id: root

    property var notificationService: null
    property var gpuStats: null
    readonly property string gpuBadgeText: {
        if (!gpuStats || !gpuStats.gpu)
            return "GPU IDLE";
        if (gpuStats.gpu.state !== "on")
            return "GPU IDLE";
        const util = Math.round(Number(gpuStats.gpu.util) || 0);
        const temp = gpuStats.gpu.temp !== undefined && gpuStats.gpu.temp !== null
            ? (" · " + Math.round(Number(gpuStats.gpu.temp)) + "°C")
            : "";
        return "GPU " + util + "%" + temp;
    }

    Process {
        id: gamingGpuProc

        command: [
            "sh",
            "-c",
            "if [ -x \"$HOME/.local/bin/veyra-sysmon\" ]; then exec \"$HOME/.local/bin/veyra-sysmon\" --gpu-only; else exec python3 \"$1\"; fi",
            "_",
            Quickshell.shellDir + "/Scripts/system/island_stats.py"
        ]
        running: root.visible && SettingsService.gamingBarTelemetryEnabled

        stdout: SplitParser {
            onRead: (data) => {
                try {
                    root.gpuStats = JSON.parse(data);
                } catch (e) {
                }
            }
        }
    }

    Process {
        id: sinkCycleProc

        command: ["python3", Quickshell.shellDir + "/Modules/ControlCenter/scripts/audio.py", "cycle", "out"]

        stdout: StdioCollector {
            id: sinkCycleOut
        }

        onExited: (code) => {
            if (code !== 0)
                return;
            try {
                const res = JSON.parse((sinkCycleOut.text || "").trim());
                if (res && res.ok)
                    IslandEventService.showEvent("volume", "Audio Output", res.desc || res.default || "Switched", "volume", -1, 1600);
            } catch (e) {
            }
        }
    }

    Component.onDestruction: gamingGpuProc.running = false

    Rectangle {
        anchors.fill: parent
        color: Tokens.surface0
        radius: 0

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Tokens.outlineWidth
            color: Tokens.outlineStrong
        }

    }

    Row {
        id: leftSection

        anchors.left: parent.left
        anchors.leftMargin: Constants.sizeXs
        anchors.verticalCenter: parent.verticalCenter
        height: Constants.size2Xl + 4
        spacing: Constants.sizeXs

        // Badge Gaming Mode
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: Constants.size2Xl
            width: badgeContent.implicitWidth + Constants.sizeLg
            color: Tokens.accent
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineContrast
            radius: 0

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    DisplayProfileService.autoActivatedByDaemon = false;
                    DisplayProfileService.gameModeActive = false;
                }
            }

            Row {
                id: badgeContent

                anchors.centerIn: parent
                spacing: 6

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "pixel-gamepad"
                    iconSize: Constants.sizeMd
                    iconColor: Tokens.surface0
                    flat: true
                }

                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "GAMING"
                    font.bold: true
                    customSize: 11
                    color: Tokens.surface0
                }

            }

        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.outlineWidth
            height: Constants.sizeLg + 2
            color: Tokens.outlineSubtle
        }

        Workspaces {
            anchors.verticalCenter: parent.verticalCenter
            compact: true
            bgColor: "transparent"
        }

    }

    Rectangle {
        id: centerSection

        anchors.centerIn: parent
        height: Constants.size2Xl + 4
        width: Math.max(70, clockContent.implicitWidth + 24)
        color: AppState.isWidgetOpen("quicknote") ? Tokens.surfaceAccentWarm : (clockMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
        radius: 0
        border.width: Tokens.outlineWidth
        border.color: AppState.isWidgetOpen("quicknote") ? Tokens.outlineActive : Tokens.outlineStrong

        MouseArea {
            id: clockMouse

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: {
                AppState.toggleWidget("quicknote");
            }
        }

        ClockButton {
            id: clockContent

            anchors.centerIn: parent
        }

    }

    Row {
        id: rightSection

        anchors.right: parent.right
        anchors.rightMargin: Constants.sizeXs
        anchors.verticalCenter: parent.verticalCenter
        height: Constants.size2Xl + 4
        spacing: Constants.sizeXs

        MediaButton {
            anchors.verticalCenter: parent.verticalCenter
        }

        // Compact optional GPU telemetry chip while GamingBar is visible
        Rectangle {
            visible: SettingsService.gamingBarTelemetryEnabled
            anchors.verticalCenter: parent.verticalCenter
            height: Constants.size2Xl + 4
            width: gpuBadgeLbl.implicitWidth + 16
            color: Tokens.surface1
            radius: 0
            border.width: Tokens.outlineWidth
            border.color: (root.gpuStats && root.gpuStats.gpu && root.gpuStats.gpu.state === "on")
                ? Tokens.outlineActive
                : Tokens.outlineStrong

            ThemedText {
                id: gpuBadgeLbl

                anchors.centerIn: parent
                text: root.gpuBadgeText
                customSize: 10
                font.family: Tokens.displayFontFamily
                font.bold: true
                font.features: ({ "tnum": 1 })
                color: (root.gpuStats && root.gpuStats.gpu && root.gpuStats.gpu.state === "on")
                    ? Tokens.accent
                    : Tokens.textMuted
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: Constants.size2Xl + 4
            width: Math.max(64, statusControlsRow.implicitWidth + 12)
            color: Tokens.surface1
            radius: 0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong

            Row {
                id: statusControlsRow

                anchors.centerIn: parent
                spacing: Constants.size2Xs

                SvgIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "pixel-sparkles"
                    crisp: true
                    flat: true
                    iconSize: Constants.sizeMd
                    iconColor: SettingsService.hyprScreenShader !== "none" ? Tokens.accent : Tokens.textMuted
                    tooltipText: "Cycle Screen Shader"
                    onClicked: {
                        SettingsService.playUiSound("ui-tick");
                        SettingsService.cycleScreenShader();
                    }
                }

                SvgIconButton {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "pixel-volume"
                    crisp: true
                    flat: true
                    iconSize: Constants.sizeMd
                    iconColor: Tokens.textPrimary
                    tooltipText: "Cycle Audio Output"
                    onClicked: {
                        SettingsService.playUiSound("ui-tick");
                        sinkCycleProc.running = false;
                        sinkCycleProc.running = true;
                    }
                }

                ControlCenterButton {
                    anchors.verticalCenter: parent.verticalCenter
                    notificationService: root.notificationService
                }

                NotificationsButton {
                    anchors.verticalCenter: parent.verticalCenter
                    notificationService: root.notificationService
                }

                SystemTrayGroup {
                    anchors.verticalCenter: parent.verticalCenter
                    hasBackground: false
                    compact: true
                }

            }

        }

        PowerButton {
            anchors.verticalCenter: parent.verticalCenter
            widgetId: "powerMenu"
        }

    }

}
