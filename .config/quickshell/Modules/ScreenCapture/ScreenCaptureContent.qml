import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property var widget: null
    property var shotModel: {
        let items = [{
            "label": "Full Screen",
            "shortLabel": "Full",
            "icon": "pixel-camera",
            "shotMode": "full",
            "actionType": "shot"
        }, {
            "label": "Full (3s)",
            "shortLabel": "Full 3s",
            "icon": "pixel-camera-timer",
            "shotMode": "full_3s",
            "actionType": "shot"
        }, {
            "label": "Select Area",
            "shortLabel": "Area",
            "icon": "pixel-crop",
            "shotMode": "area",
            "actionType": "shot"
        }, {
            "label": "Area (3s)",
            "shortLabel": "Area 3s",
            "icon": "pixel-crop-timer",
            "shotMode": "area_3s",
            "actionType": "shot"
        }, {
            "label": "Current Window",
            "shortLabel": "Window",
            "icon": "pixel-window",
            "shotMode": "window",
            "actionType": "shot"
        }, {
            "label": "Extract Text",
            "shortLabel": "OCR",
            "icon": "pixel-ocr",
            "shotMode": "ocr",
            "actionType": "shot"
        }];
        if (RecorderService.running) {
            items.push({
                "label": "Stop Record",
                "shortLabel": "Stop",
                "icon": "pixel-stop",
                "shotMode": "stop_record",
                "actionType": "record"
            });
        } else {
            items.push({
                "label": "Record Area",
                "shortLabel": "Rec Area",
                "icon": "pixel-video-area",
                "shotMode": "record_area",
                "actionType": "record"
            });
            items.push({
                "label": "Record Full",
                "shortLabel": "Rec Full",
                "icon": "pixel-video-full",
                "shotMode": "record_full",
                "actionType": "record"
            });
        }
        return items;
    }
    property alias initialFocusItem: shotView
    readonly property int buttonWidth: 72
    readonly property int buttonHeight: 62

    function hideWidget() {
        if (root.widget && typeof root.widget.close === "function")
            root.widget.close();
        else if (root.widget && root.widget.close !== undefined)
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
        else
            AppState.closeWidget("screenshot");
    }

    function runShot(mode) {
        SettingsService.playUiSound("shutter");
        let scriptPath = Quickshell.shellDir + "/Modules/ScreenCapture/scripts/screenshot.sh";
        Quickshell.execDetached(["bash", scriptPath, mode]);
        root.hideWidget();
    }

    function resetScreenCapture() {
        shotView.currentIndex = 0;
        shotView.forceActiveFocus();
    }

    implicitWidth: Math.max(460, buttonWidth * root.shotModel.length + 36)
    implicitHeight: 164
    width: implicitWidth
    height: implicitHeight
    Keys.forwardTo: [shotView]
    Keys.onEscapePressed: {
        root.hideWidget();
    }
    Component.onCompleted: {
        resetScreenCapture();
    }

    Connections {
        function onRunningChanged() {
            if (RecorderService.running)
                root.hideWidget();
        }

        target: RecorderService
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Top Viewfinder Header
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 28
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                Layout.alignment: Qt.AlignVCenter
                radius: Tokens.radiusSm
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: RecorderService.running ? Tokens.danger : Tokens.outlineActive

                SvgIcon {
                    anchors.centerIn: parent
                    icon: RecorderService.running ? "pixel-video" : "pixel-camera"
                    crisp: true
                    iconSize: 13
                    flat: true
                    iconColor: RecorderService.running ? Tokens.danger : Tokens.accent
                }
            }

            ThemedText {
                text: "PHOTO MODE"
                customSize: 9
                font.family: Tokens.displayFontFamily
                font.bold: true
                font.letterSpacing: 1
                color: Tokens.textPrimary
            }

            Rectangle {
                implicitWidth: modeBadgeText.implicitWidth + 8
                implicitHeight: 15
                radius: Tokens.radiusXs
                color: RecorderService.running ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                border.width: 1
                border.color: RecorderService.running ? Tokens.danger : Tokens.outlineActive

                ThemedText {
                    id: modeBadgeText

                    anchors.centerIn: parent
                    text: RecorderService.running ? "REC ●" : "SNAP"
                    customSize: 8
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: RecorderService.running ? Tokens.danger : Tokens.accent
                }
            }

            Item { Layout.fillWidth: true }

            ThemedText {
                text: (shotView.currentIndex >= 0 && shotView.currentIndex < root.shotModel.length)
                    ? root.shotModel[shotView.currentIndex].label
                    : ""
                customSize: 10
                font.bold: true
                color: RecorderService.running ? Tokens.danger : Tokens.accent
            }
        }

        // Recessed Viewfinder Well
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Tokens.radiusMd
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: RecorderService.running ? Tokens.danger : Tokens.outlineStrong
            clip: true

            // 4-corner camera viewfinder brackets
            Item {
                anchors.fill: parent
                z: 5
                opacity: 0.7

                Rectangle { x: 4; y: 4; width: 8; height: 2; color: RecorderService.running ? Tokens.danger : Tokens.accent }
                Rectangle { x: 4; y: 4; width: 2; height: 8; color: RecorderService.running ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 8; height: 2; color: RecorderService.running ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 2; height: 8; color: RecorderService.running ? Tokens.danger : Tokens.accent }
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 8; height: 2; color: RecorderService.running ? Tokens.danger : Tokens.accent }
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 8; color: RecorderService.running ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 8; height: 2; color: RecorderService.running ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 8; color: RecorderService.running ? Tokens.danger : Tokens.accent }
            }

            ActionMenu {
                id: shotView

                anchors.centerIn: parent
                showLabels: true
                crispIcons: true
                itemWidth: root.buttonWidth
                itemHeight: root.buttonHeight
                actionModel: root.shotModel
                onActionTriggered: (index) => {
                    let item = root.shotModel[index];
                    if (item.actionType === "shot") {
                        root.runShot(item.shotMode);
                    } else if (item.actionType === "record") {
                        if (item.shotMode === "record_area")
                            RecorderService.toggle(["-s", "-r"]);
                        else if (item.shotMode === "record_full")
                            RecorderService.toggle(["-s"]);
                        else
                            RecorderService.toggle();
                        root.hideWidget();
                    }
                }
                onEscapePressed: root.hideWidget()
            }
        }

        // Compact Footer Strip
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 20
            spacing: 6

            ThemedText {
                text: "▸"
                customSize: 9
                font.bold: true
                color: Tokens.accent
            }

            KeycapBadge {
                text: "←→"
                compact: true
            }

            ThemedText {
                text: "mode"
                customSize: 9
                color: Tokens.textMuted
            }

            KeycapBadge {
                text: "Enter"
                compact: true
                accent: true
            }

            ThemedText {
                text: "capture"
                customSize: 9
                color: Tokens.textMuted
            }

            Item { Layout.fillWidth: true }

            KeycapBadge {
                text: "Esc"
                compact: true
            }

            ThemedText {
                text: "close"
                customSize: 9
                color: Tokens.textMuted
            }
        }
    }
}
