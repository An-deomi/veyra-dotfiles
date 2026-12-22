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
            "icon": "pixel-camera",
            "shotMode": "full",
            "actionType": "shot"
        }, {
            "label": "Full (3s)",
            "icon": "pixel-timer",
            "shotMode": "full_3s",
            "actionType": "shot"
        }, {
            "label": "Select Area",
            "icon": "pixel-crop",
            "shotMode": "area",
            "actionType": "shot"
        }, {
            "label": "Area (3s)",
            "icon": "pixel-timer",
            "shotMode": "area_3s",
            "actionType": "shot"
        }, {
            "label": "Current Window",
            "icon": "pixel-window",
            "shotMode": "window",
            "actionType": "shot"
        }, {
            "label": "Extract Text",
            "icon": "pixel-ocr",
            "shotMode": "ocr",
            "actionType": "shot"
        }];
        if (RecorderService.running) {
            items.push({
                "label": "Stop Record",
                "icon": "pixel-stop",
                "shotMode": "stop_record",
                "actionType": "record"
            });
        } else {
            items.push({
                "label": "Record Area",
                "icon": "pixel-video",
                "shotMode": "record_area",
                "actionType": "record"
            });
            items.push({
                "label": "Record Full",
                "icon": "pixel-video",
                "shotMode": "record_full",
                "actionType": "record"
            });
        }
        return items;
    }
    property alias initialFocusItem: shotView
    readonly property int buttonWidth: 66
    readonly property int buttonHeight: 52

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

    implicitWidth: buttonWidth * root.shotModel.length
    implicitHeight: buttonHeight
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

    ActionMenu {
        id: shotView

        anchors.fill: parent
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
