import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

PanelWindow {
    id: root

    signal dismissed()

    property bool scanningCatalog: false
    property bool installingTemplates: false
    property var detectedTemplates: []
    property var installQueue: []
    property int installedCount: 0
    property string catalogStatus: ""
    property bool catalogScanned: false

    readonly property bool isPixel: SettingsService.pixelModeEnabled
    readonly property int cardRadius: isPixel ? 4 : 18
    readonly property int pillRadius: isPixel ? 2 : 10
    readonly property color scrimColor: Qt.rgba(0, 0, 0, Theme.isDark ? 0.52 : 0.32)

    function finishWelcome(openWidgetId: string) {
        SettingsService.playUiSound("ui-tick");
        SettingsService.firstRunCompleted = true;
        SettingsService.saveSettings();
        root.dismissed();
        if (openWidgetId !== "")
            Qt.callLater(function() { AppState.openWidget(openWidgetId); });
    }

    function scanDetectedTemplates() {
        if (root.scanningCatalog || root.installingTemplates)
            return;
        root.scanningCatalog = true;
        root.catalogStatus = "Checking veyra-templates catalog...";
        listCollector.reset();
        listProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/theme/template_catalog.py",
            "list"
        ];
        listProc.running = true;
    }

    function installNextQueued() {
        if (root.installQueue.length === 0) {
            root.installingTemplates = false;
            if (root.installedCount > 0) {
                root.catalogStatus = "Installed " + root.installedCount + " app template(s) and synced palette.";
                root.detectedTemplates = [];
                Theme.reapplyExternalThemes();
            }
            return;
        }
        const nextItem = root.installQueue[0];
        root.installQueue = root.installQueue.slice(1);
        root.catalogStatus = "Installing " + nextItem.name + "...";
        installCollector.reset();
        installProc.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/theme/template_catalog.py",
            "install",
            nextItem.id
        ];
        installProc.running = true;
    }

    function installAllDetected() {
        if (root.installingTemplates || root.detectedTemplates.length === 0)
            return;
        SettingsService.playUiSound("ui-tick");
        root.installingTemplates = true;
        root.installedCount = 0;
        root.installQueue = root.detectedTemplates.slice();
        root.installNextQueued();
    }

    Process {
        id: listProc

        stdout: StdioCollector {
            id: listCollector

            function reset() {
                // StdioCollector resets automatically per run; helper kept for readability.
            }

            onStreamFinished: {
                root.scanningCatalog = false;
                root.catalogScanned = true;
                try {
                    const parsed = JSON.parse(text || "{}");
                    if (!parsed.ok) {
                        root.catalogStatus = parsed.error || "Could not load catalog.";
                        root.detectedTemplates = [];
                        return;
                    }
                    const all = Array.isArray(parsed.templates) ? parsed.templates : [];
                    const matches = [];
                    for (let i = 0; i < all.length; i++) {
                        const item = all[i];
                        if (item && item.appDetected && !item.installed)
                            matches.push({ id: String(item.id), name: String(item.name || item.id) });
                    }
                    root.detectedTemplates = matches;
                    if (matches.length === 0)
                        root.catalogStatus = "All detected catalog apps are already themed (or none found).";
                    else
                        root.catalogStatus = "Found " + matches.length + " installed app(s) ready to theme.";
                } catch (e) {
                    root.catalogStatus = "Failed to parse catalog output.";
                    root.detectedTemplates = [];
                }
            }
        }
    }

    Process {
        id: installProc

        stdout: StdioCollector {
            id: installCollector

            function reset() {
            }

            onStreamFinished: {
                try {
                    const parsed = JSON.parse(text || "{}");
                    if (parsed.ok)
                        root.installedCount += 1;
                } catch (e) {
                }
                root.installNextQueued();
            }
        }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    surfaceFormat.opaque: false
    visible: true
    focusable: true
    color: "transparent"

    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "veyra-welcome"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    FocusScope {
        id: modalFocus

        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: root.finishWelcome("")

        Rectangle {
            anchors.fill: parent
            color: root.scrimColor

            MouseArea {
                anchors.fill: parent
                onClicked: root.finishWelcome("")
            }
        }

        // Neo-cartoon offset shadow behind the card
        Rectangle {
            x: card.x + (root.isPixel ? 5 : 4)
            y: card.y + (root.isPixel ? 5 : 6)
            width: card.width
            height: card.height
            radius: root.cardRadius
            color: Qt.rgba(0, 0, 0, Theme.isDark ? 0.55 : 0.22)
        }

        Rectangle {
            id: card

            anchors.centerIn: parent
            width: Math.min(parent.width - 48, 560)
            implicitHeight: contentCol.implicitHeight + 44
            height: Math.min(parent.height - 48, implicitHeight)
            radius: root.cardRadius
            color: Theme.opaqueBg
            border.width: 2
            border.color: Theme.border

            MouseArea {
                anchors.fill: parent
                // Eat clicks inside the card so they do not dismiss via backdrop.
            }

            ColumnLayout {
                id: contentCol

                anchors {
                    fill: parent
                    margins: 22
                }
                spacing: 16

                // Header with Pixel Ren mascot
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 14

                    Rectangle {
                        width: 58
                        height: 58
                        radius: root.pillRadius
                        color: Theme.bgSecondary
                        border.width: 2
                        border.color: Theme.border

                        AnimatedVeyra {
                            anchors.centerIn: parent
                            iconSize: 42
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: "Welcome to Veyra"
                            color: Theme.fg
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(20 * SettingsService.fontScale)
                            font.weight: Font.Bold
                        }

                        Text {
                            Layout.fillWidth: true
                            text: "Quick first-run setup — customize anything later in Settings Studio (SUPER + Z)."
                            color: Theme.muted
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(12 * SettingsService.fontScale)
                            wrapMode: Text.WordWrap
                        }
                    }
                }

                // Step 1: Shell Style (Smooth vs Pixel, Island vs Convex)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: styleCol.implicitHeight + 24
                    radius: root.pillRadius
                    color: Theme.bgSecondary
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: styleCol

                        anchors {
                            fill: parent
                            margins: 12
                        }
                        spacing: 10

                        Text {
                            text: "1. Choose Your Vibe"
                            color: Theme.fg
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(13 * SettingsService.fontScale)
                            font.weight: Font.DemiBold
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    { label: "Smooth Mode", pixel: false },
                                    { label: "Pixel Mode", pixel: true }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: SettingsService.pixelModeEnabled === modelData.pixel

                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: root.pillRadius
                                    color: active ? Theme.accent : Theme.bgTertiary
                                    border.width: active ? 2 : 1
                                    border.color: active ? Theme.fg : Theme.border

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: parent.active ? Theme.opaqueBg : Theme.fg
                                        font.family: Constants.fontFamily
                                        font.pixelSize: Math.round(12 * SettingsService.fontScale)
                                        font.weight: parent.active ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            SettingsService.playUiSound("ui-tick");
                                            SettingsService.pixelModeEnabled = modelData.pixel;
                                        }
                                    }
                                }
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Repeater {
                                model: [
                                    { label: "Island Bar", style: "island" },
                                    { label: "Convex Bar", style: "convex" }
                                ]

                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool active: SettingsService.barStyle === modelData.style

                                    Layout.fillWidth: true
                                    implicitHeight: 34
                                    radius: root.pillRadius
                                    color: active ? Theme.accentComplementary : Theme.bgTertiary
                                    border.width: active ? 2 : 1
                                    border.color: active ? Theme.fg : Theme.border

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.label
                                        color: parent.active ? Theme.opaqueBg : Theme.fg
                                        font.family: Constants.fontFamily
                                        font.pixelSize: Math.round(12 * SettingsService.fontScale)
                                        font.weight: parent.active ? Font.Bold : Font.Medium
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            SettingsService.playUiSound("ui-tick");
                                            SettingsService.barStyle = modelData.style;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Step 2: Optional App Templates from veyra-templates
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: tplCol.implicitHeight + 24
                    radius: root.pillRadius
                    color: Theme.bgSecondary
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: tplCol

                        anchors {
                            fill: parent
                            margins: 12
                        }
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Text {
                                    text: "2. Theme Your Installed Apps"
                                    color: Theme.fg
                                    font.family: Constants.fontFamily
                                    font.pixelSize: Math.round(13 * SettingsService.fontScale)
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: root.catalogStatus !== ""
                                        ? root.catalogStatus
                                        : "Optional: scan An-deomi/veyra-templates for apps installed on this PC."
                                    color: Theme.muted
                                    font.family: Constants.fontFamily
                                    font.pixelSize: Math.round(11 * SettingsService.fontScale)
                                    wrapMode: Text.WordWrap
                                }
                            }

                            Rectangle {
                                implicitWidth: scanLabel.implicitWidth + 20
                                implicitHeight: 32
                                radius: root.pillRadius
                                color: root.detectedTemplates.length > 0 ? Theme.accent : Theme.bgTertiary
                                border.width: 1
                                border.color: Theme.border
                                opacity: (root.scanningCatalog || root.installingTemplates) ? 0.6 : 1.0

                                Text {
                                    id: scanLabel

                                    anchors.centerIn: parent
                                    text: root.scanningCatalog
                                        ? "Scanning..."
                                        : (root.installingTemplates
                                            ? "Installing..."
                                            : (root.detectedTemplates.length > 0
                                                ? ("Install (" + root.detectedTemplates.length + ")")
                                                : "Scan Apps"))
                                    color: root.detectedTemplates.length > 0 ? Theme.opaqueBg : Theme.fg
                                    font.family: Constants.fontFamily
                                    font.pixelSize: Math.round(12 * SettingsService.fontScale)
                                    font.weight: Font.DemiBold
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: !root.scanningCatalog && !root.installingTemplates
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (root.detectedTemplates.length > 0)
                                            root.installAllDetected();
                                        else
                                            root.scanDetectedTemplates();
                                    }
                                }
                            }
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            visible: root.detectedTemplates.length > 0

                            Repeater {
                                model: root.detectedTemplates

                                delegate: Rectangle {
                                    required property var modelData

                                    implicitWidth: chipTxt.implicitWidth + 14
                                    implicitHeight: 24
                                    radius: root.pillRadius
                                    color: Theme.bgTertiary
                                    border.width: 1
                                    border.color: Theme.border

                                    Text {
                                        id: chipTxt

                                        anchors.centerIn: parent
                                        text: modelData.name
                                        color: Theme.fg
                                        font.family: Constants.fontFamily
                                        font.pixelSize: Math.round(11 * SettingsService.fontScale)
                                    }
                                }
                            }
                        }
                    }
                }

                // Step 3: Essential Shortcuts
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: keysCol.implicitHeight + 24
                    radius: root.pillRadius
                    color: Theme.bgSecondary
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: keysCol

                        anchors {
                            fill: parent
                            margins: 12
                        }
                        spacing: 8

                        Text {
                            text: "3. Essential Shortcuts"
                            color: Theme.fg
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(13 * SettingsService.fontScale)
                            font.weight: Font.DemiBold
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 10
                            rowSpacing: 6

                            Repeater {
                                model: [
                                    { key: "SUPER + Space", desc: "App Launcher" },
                                    { key: "SUPER + Z", desc: "Settings Studio" },
                                    { key: "SUPER + K", desc: "Keybinds Manager" },
                                    { key: "SUPER + Tab", desc: "Island Overview" }
                                ]

                                delegate: RowLayout {
                                    required property var modelData

                                    Layout.fillWidth: true
                                    spacing: 8

                                    Rectangle {
                                        implicitWidth: keyLbl.implicitWidth + 12
                                        implicitHeight: 22
                                        radius: root.isPixel ? 2 : 6
                                        color: Theme.bgTertiary
                                        border.width: 1
                                        border.color: Theme.border

                                        Text {
                                            id: keyLbl

                                            anchors.centerIn: parent
                                            text: modelData.key
                                            color: Theme.accent
                                            font.family: Constants.fontFamily
                                            font.pixelSize: Math.round(11 * SettingsService.fontScale)
                                            font.weight: Font.Bold
                                        }
                                    }

                                    Text {
                                        text: modelData.desc
                                        color: Theme.muted
                                        font.family: Constants.fontFamily
                                        font.pixelSize: Math.round(11 * SettingsService.fontScale)
                                    }
                                }
                            }
                        }
                    }
                }

                // Footer Buttons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        implicitWidth: wallLbl.implicitWidth + 20
                        implicitHeight: 36
                        radius: root.pillRadius
                        color: Theme.bgSecondary
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: wallLbl

                            anchors.centerIn: parent
                            text: "Pick Wallpaper"
                            color: Theme.fg
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(12 * SettingsService.fontScale)
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.finishWelcome("wallpaper")
                        }
                    }

                    Rectangle {
                        implicitWidth: setLbl.implicitWidth + 20
                        implicitHeight: 36
                        radius: root.pillRadius
                        color: Theme.bgSecondary
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: setLbl

                            anchors.centerIn: parent
                            text: "Open Settings"
                            color: Theme.fg
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(12 * SettingsService.fontScale)
                            font.weight: Font.Medium
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.finishWelcome("veyra_settings")
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        implicitWidth: doneLbl.implicitWidth + 28
                        implicitHeight: 36
                        radius: root.pillRadius
                        color: Theme.accent
                        border.width: 2
                        border.color: Theme.fg

                        Text {
                            id: doneLbl

                            anchors.centerIn: parent
                            text: "Get Started"
                            color: Theme.opaqueBg
                            font.family: Constants.fontFamily
                            font.pixelSize: Math.round(13 * SettingsService.fontScale)
                            font.weight: Font.Bold
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.finishWelcome("")
                        }
                    }
                }
            }
        }
    }
}
