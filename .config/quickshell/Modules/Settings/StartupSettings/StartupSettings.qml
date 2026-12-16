import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Startup Applications"
    pageDescription: "Choose which desktop applications launch automatically when you sign in."
    pageIcon: "pixel-rocket"

    property string listOutput: ""
    property string actionOutput: ""
    property string statusText: "Reading your autostart entries…"
    property int enabledCount: 0
    property bool busy: false

    function reloadEntries() {
        if (listProcess.running)
            return;
        root.listOutput = "";
        root.statusText = "Scanning ~/.config/autostart & /etc/xdg/autostart…";
        listProcess.running = true;
    }

    function parseEntries() {
        try {
            const entries = JSON.parse(root.listOutput || "[]");
            startupModel.clear();
            let active = 0;
            for (let i = 0; i < entries.length; i++) {
                const entry = entries[i];
                const isEnabled = Boolean(entry.enabled);
                if (isEnabled)
                    active += 1;
                startupModel.append({
                    appId: String(entry.id || ""),
                    appName: String(entry.name || entry.id || "Startup application"),
                    appComment: String(entry.comment || ""),
                    appExec: String(entry.exec || ""),
                    appSource: String(entry.source || "user"),
                    appEnabled: isEnabled
                });
            }
            root.enabledCount = active;
            root.statusText = entries.length === 0
                ? "No XDG autostart entries were found."
                : active + " active of " + entries.length + " startup entries";
        } catch (error) {
            root.statusText = "Could not parse startup applications: " + error;
        }
    }

    function setEntryEnabled(entryId, enabled) {
        if (root.busy)
            return;
        root.busy = true;
        root.actionOutput = "";
        actionProcess.command = ["python3", Quickshell.shellDir + "/Scripts/system/startup_apps.py", "set", entryId, enabled ? "true" : "false"];
        actionProcess.running = true;
    }

    ListModel {
        id: startupModel
    }

    Process {
        id: listProcess
        command: ["python3", Quickshell.shellDir + "/Scripts/system/startup_apps.py", "list"]

        stdout: SplitParser {
            onRead: (data) => root.listOutput += data
        }
        stderr: SplitParser {
            onRead: (data) => root.statusText = data.trim()
        }
        onExited: function(exitCode, exitStatus) {
            if (exitCode === 0)
                root.parseEntries();
            else
                root.statusText = "Could not inspect startup applications. Check the Quickshell log.";
        }
    }

    Process {
        id: actionProcess
        command: []

        stdout: SplitParser {
            onRead: (data) => root.actionOutput += data
        }
        stderr: SplitParser {
            onRead: (data) => root.actionOutput += data
        }
        onExited: function(exitCode, exitStatus) {
            root.busy = false;
            try {
                const result = JSON.parse(root.actionOutput || "{}");
                root.statusText = result.message || (exitCode === 0 ? "Startup preference updated." : "Could not update startup preference.");
            } catch (error) {
                root.statusText = exitCode === 0 ? "Startup preference updated." : "Could not update startup preference.";
            }
            root.actionOutput = "";
            root.reloadEntries();
        }
    }

    Component.onCompleted: reloadEntries()

    AppGroup {
        title: "Login Applications"
        icon: "pixel-rocket"
        summary: root.enabledCount + " active · " + startupModel.count + " total"
        showBadge: true
        badge: startupModel.count + " entries"

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            ThemedText {
                Layout.fillWidth: true
                text: root.statusText
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }

            VeyraButton {
                text: "Refresh"
                enabled: !root.busy && !listProcess.running
                onClicked: root.reloadEntries()
            }
        }

        GridLayout {
            visible: startupModel.count > 0
            Layout.fillWidth: true
            columns: width >= 700 ? 2 : 1
            columnSpacing: Constants.sizeSm
            rowSpacing: Constants.sizeSm

            Repeater {
                model: startupModel

                delegate: Item {
                    id: entryRoot
                    required property string appId
                    required property string appName
                    required property string appComment
                    required property string appExec
                    required property string appSource
                    required property bool appEnabled

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.alignment: Qt.AlignTop
                    implicitHeight: 92

                    Card {
                        anchors.fill: parent
                        contentPadding: 10
                        cardRadius: Tokens.radiusMd
                        useBorder: true
                        borderColor: entryRoot.appEnabled ? Tokens.outlineActive : Tokens.outlineSubtle
                        backgroundColor: entryRoot.appEnabled ? Tokens.surfaceAccentWarm : Tokens.surface1

                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Constants.sizeSm

                                Rectangle {
                                    Layout.preferredWidth: 34
                                    Layout.preferredHeight: 34
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Tokens.radiusSm
                                    color: entryRoot.appEnabled ? Tokens.accent : Tokens.surface2
                                    border.width: Tokens.outlineWidth
                                    border.color: entryRoot.appEnabled ? Tokens.outlineContrast : Tokens.outlineSubtle

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: "pixel-apps"
                                        crisp: true
                                        iconSize: 16
                                        iconColor: entryRoot.appEnabled ? Tokens.surface0 : Tokens.textMuted
                                        flat: true
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: entryRoot.appName
                                        customSize: Constants.sizeSm
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: entryRoot.appComment || entryRoot.appExec || entryRoot.appId
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textMuted
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Rectangle {
                                    implicitWidth: sourcePillLbl.implicitWidth + Constants.sizeSm * 2
                                    implicitHeight: 20
                                    radius: height / 2
                                    color: Tokens.surface2
                                    border.width: 1
                                    border.color: Tokens.outlineSubtle

                                    ThemedText {
                                        id: sourcePillLbl
                                        anchors.centerIn: parent
                                        text: entryRoot.appSource === "system" ? "System"
                                            : (entryRoot.appSource === "override" ? "Override" : "User")
                                        customSize: Constants.sizeXs
                                        color: Tokens.textMuted
                                    }
                                }

                                Rectangle {
                                    implicitWidth: statusPillLbl.implicitWidth + Constants.sizeSm * 2
                                    implicitHeight: 20
                                    radius: height / 2
                                    color: entryRoot.appEnabled ? Tokens.surfaceAccentStrong : Tokens.surface2
                                    border.width: 1
                                    border.color: entryRoot.appEnabled ? Tokens.outlineActive : Tokens.outlineSubtle

                                    ThemedText {
                                        id: statusPillLbl
                                        anchors.centerIn: parent
                                        text: entryRoot.appEnabled ? "Enabled" : "Disabled"
                                        customSize: Constants.sizeXs
                                        font.weight: Font.Bold
                                        color: entryRoot.appEnabled ? Tokens.accent : Tokens.textMuted
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                VeyraButton {
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitHeight: 28
                                    variant: entryRoot.appEnabled ? "secondary" : "primary"
                                    text: entryRoot.appEnabled ? "Disable" : "Enable"
                                    enabled: !root.busy
                                    onClicked: root.setEntryEnabled(entryRoot.appId, !entryRoot.appEnabled)
                                }
                            }
                        }
                    }
                }
            }
        }

        GhostEmptyState {
            Layout.fillWidth: true
            visible: startupModel.count === 0 && !listProcess.running
            crisp: true
            icon: "pixel-rocket"
            text: "No startup applications"
            isAnimating: false
        }
    }

    AppGroup {
        title: "How this works"
        icon: "pixel-info"
        summary: "XDG Autostart"

        ThemedText {
            Layout.fillWidth: true
            text: "This page lists both your user autostart files (~/.config/autostart) and system-wide XDG autostart apps (/etc/xdg/autostart) relevant to Hyprland. Toggling any system app writes a safe user-level override in ~/.config/autostart without modifying system files in /etc or touching Hyprland Lua startup commands."
            customSize: Constants.sizeXs + 1
            color: Theme.muted
            wrapMode: Text.WordWrap
        }
    }
}
