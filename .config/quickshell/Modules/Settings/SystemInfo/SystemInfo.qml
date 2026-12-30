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

    pageTitle: "About System"
    pageDescription: "A quick overview of your system, hardware and Veyra session."
    pageIcon: "pixel-info"
    property string osName: SystemStats.osName
    property string hostModel: SystemStats.hostModel
    property string kernel: SystemStats.kernel
    property string hostname: SystemStats.hostname
    property string username: SystemStats.username
    property string shell: SystemStats.shell
    property string wm: SystemStats.wm
    property string packages: SystemStats.packages
    property string display: SystemStats.display
    property string cpuModel: SystemStats.cpuModel
    property string cpuCores: SystemStats.cpuCores
    property string memTotal: SystemStats.memTotal
    property string diskTotal: SystemStats.diskTotal
    property string gpuName: SystemStats.gpuName

    property bool maintenanceBusy: false
    property string maintenanceBadge: "READY"
    property string maintenanceSummary: "Run Veyra Doctor to verify configs, fonts, binaries, and theme pipelines, or pull the latest dotfiles update without touching your personal preferences."
    property string maintenanceOutput: ""

    readonly property string repoLookupSnippet: "REPO=\"${VEYRA_DIR:-$HOME/dotfiles}\"; [ -d \"$REPO\" ] || REPO=\"$HOME/.local/share/veyra-dotfiles\"; [ -d \"$REPO\" ] || REPO=\"$HOME/veyra-dotfiles\""

    function runDoctor() {
        if (root.maintenanceBusy)
            return;
        root.maintenanceBusy = true;
        root.maintenanceBadge = "CHECKING…";
        root.maintenanceSummary = "Running Veyra Doctor diagnostics…";
        root.maintenanceOutput = "";
        doctorProc.running = false;
        doctorProc.running = true;
    }

    function checkHyprErrors() {
        if (root.maintenanceBusy)
            return;
        root.maintenanceBusy = true;
        root.maintenanceBadge = "CHECKING…";
        root.maintenanceSummary = "Checking Hyprland configuration errors…";
        root.maintenanceOutput = "";
        hyprErrorsProc.running = false;
        hyprErrorsProc.running = true;
    }

    function runVeyraUpdate() {
        if (root.maintenanceBusy)
            return;
        root.maintenanceBusy = true;
        root.maintenanceBadge = "UPDATING…";
        root.maintenanceSummary = "Pulling latest Veyra updates and syncing configs…";
        root.maintenanceOutput = "";
        updateProc.running = false;
        updateProc.running = true;
    }

    function openWelcomeWizard() {
        welcomeProc.running = false;
        welcomeProc.running = true;
    }

    // System Overview Hero Card
    Card {
        Layout.fillWidth: true
        contentPadding: Constants.sizeLg
        cardRadius: Tokens.radiusXl
        useBorder: true
        backgroundColor: Tokens.surfaceAccentWarm
        borderColor: Tokens.outlineActive

        RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeLg

            AnimatedVeyra {
                iconSize: Constants.size5Xl
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 3

                ThemedText {
                    text: root.username + "@" + root.hostname
                    font.weight: Font.Bold
                    customSize: Constants.sizeLg + 2
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                ThemedText {
                    text: root.osName + (root.hostModel !== "" ? (" · " + root.hostModel) : "")
                    customSize: Constants.sizeSm
                    color: Tokens.textMuted
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            RowLayout {
                spacing: Constants.sizeXs
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    visible: root.wm !== ""
                    implicitWidth: wmLbl.implicitWidth + Constants.sizeSm * 2 + 2
                    implicitHeight: 24
                    radius: height / 2
                    color: Tokens.surfaceAccentStrong
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    ThemedText {
                        id: wmLbl
                        anchors.centerIn: parent
                        text: root.wm
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.Bold
                        color: Tokens.accent
                    }
                }

                Rectangle {
                    visible: root.kernel !== ""
                    implicitWidth: kernLbl.implicitWidth + Constants.sizeSm * 2 + 2
                    implicitHeight: 24
                    radius: height / 2
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle

                    ThemedText {
                        id: kernLbl
                        anchors.centerIn: parent
                        text: root.kernel
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: Tokens.textPrimary
                    }
                }
            }
        }
    }

    SettingsBentoGrid {
        id: sysGrid

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "System Information"
            icon: "pixel-info"
            showBadge: true
            badge: root.osName

            InfoRow {
                icon: "pixel-monitor"
                label: "Host Model"
                value: root.hostModel
                visible: root.hostModel !== ""
            }

            InfoRow {
                icon: "pixel-layers"
                label: "OS"
                value: root.osName
            }

            InfoRow {
                icon: "pixel-settings"
                label: "Kernel"
                value: root.kernel
            }

            InfoRow {
                icon: "pixel-window"
                label: "Desktop / WM"
                value: root.wm
            }

            InfoRow {
                icon: "pixel-terminal"
                label: "Shell"
                value: root.shell
            }

            InfoRow {
                icon: "pixel-box"
                label: "Packages"
                value: root.packages
            }

            InfoRow {
                icon: "pixel-monitor"
                label: "Display"
                value: root.display
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Hardware Specifications"
            icon: "pixel-cpu"
            showBadge: true
            badge: root.memTotal

            InfoRow {
                icon: "pixel-cpu"
                label: "Processor"
                value: root.cpuModel
            }

            InfoRow {
                icon: "pixel-sliders"
                label: "Cores & Threads"
                value: root.cpuCores
            }

            InfoRow {
                icon: "pixel-layers"
                label: "Installed Memory"
                value: root.memTotal
            }

            InfoRow {
                icon: "pixel-folder"
                label: "Storage (/)"
                value: root.diskTotal
            }

            InfoRow {
                icon: "pixel-monitor"
                label: "Graphics"
                value: root.gpuName
                visible: root.gpuName !== "" && root.gpuName !== "None"
            }
        }

        AppGroup {
            Layout.columnSpan: sysGrid.columns
            Layout.fillWidth: true
            title: "Veyra Health & Maintenance"
            icon: "pixel-settings"
            showBadge: true
            badge: root.maintenanceBadge

            ThemedText {
                Layout.fillWidth: true
                text: root.maintenanceSummary
                customSize: Constants.sizeSm
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }

            Flow {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraButton {
                    variant: "primary"
                    text: "Run Health Check"
                    enabled: !root.maintenanceBusy
                    onClicked: root.runDoctor()
                }

                VeyraButton {
                    text: "Check Hyprland Config"
                    enabled: !root.maintenanceBusy
                    onClicked: root.checkHyprErrors()
                }

                VeyraButton {
                    text: "Update Veyra"
                    enabled: !root.maintenanceBusy
                    onClicked: confirmUpdateDialog.open()
                }

                VeyraButton {
                    text: "Open Welcome Wizard"
                    onClicked: root.openWelcomeWizard()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.min(260, Math.max(96, outputText.implicitHeight + 20))
                visible: root.maintenanceOutput !== ""
                radius: Tokens.radiusMd
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle
                clip: true

                ScrollView {
                    anchors.fill: parent
                    anchors.margins: 10
                    clip: true

                    TextEdit {
                        id: outputText

                        width: Math.max(100, parent.width - 12)
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.WrapAnywhere
                        font.family: "monospace"
                        font.pixelSize: Math.max(10, Constants.sizeXs)
                        color: Tokens.textPrimary
                        text: root.maintenanceOutput
                    }
                }
            }
        }
    }

    Dialog {
        id: confirmUpdateDialog

        anchors.centerIn: Overlay.overlay
        width: Math.min(460, root.width - 32)
        modal: true
        title: "Update Veyra Dotfiles"
        standardButtons: Dialog.Ok | Dialog.Cancel

        contentItem: Rectangle {
            color: Tokens.surface1
            radius: Tokens.radiusMd
            implicitHeight: updateConfirmMsg.implicitHeight + 20

            ThemedText {
                id: updateConfirmMsg

                anchors.fill: parent
                anchors.margins: 10
                text: "Pull the latest Veyra commits and re-deploy configs using install.sh --update? Your personal settings, monitors, window rules, and local GPU overrides are preserved."
                wrapMode: Text.WordWrap
                color: Tokens.textPrimary
            }
        }
        onAccepted: root.runVeyraUpdate()
    }

    Process {
        id: doctorProc

        command: ["bash", "-lc", root.repoLookupSnippet + "; if [ -x \"$REPO/doctor.sh\" ]; then bash \"$REPO/doctor.sh\" --no-color; else echo 'Could not locate doctor.sh (set VEYRA_DIR or clone to ~/dotfiles).'; exit 1; fi"]
        stdout: StdioCollector { id: doctorOut }
        stderr: StdioCollector { id: doctorErr }
        onExited: (code) => {
            root.maintenanceBusy = false;
            const combined = (doctorOut.text + (doctorErr.text ? "\n" + doctorErr.text : "")).trim();
            root.maintenanceOutput = combined;
            const lines = combined.split("\n");
            let summaryLine = "";
            for (let i = lines.length - 1; i >= 0; i--) {
                if (lines[i].indexOf("Summary:") >= 0) {
                    summaryLine = lines[i].trim();
                    break;
                }
            }
            if (code === 0) {
                root.maintenanceBadge = "HEALTHY";
                root.maintenanceSummary = summaryLine || "All Veyra health checks passed.";
            } else {
                root.maintenanceBadge = "NEEDS ATTENTION";
                root.maintenanceSummary = summaryLine || "Veyra Doctor reported warnings or failures. Review the log below.";
            }
        }
    }

    Process {
        id: hyprErrorsProc

        command: ["hyprctl", "configerrors"]
        stdout: StdioCollector { id: hyprErrOut }
        stderr: StdioCollector { id: hyprErrStderr }
        onExited: (code) => {
            root.maintenanceBusy = false;
            const out = (hyprErrOut.text || "").trim();
            const err = (hyprErrStderr.text || "").trim();
            if (code !== 0) {
                root.maintenanceBadge = "ERROR";
                root.maintenanceSummary = "Could not query Hyprland config errors.";
                root.maintenanceOutput = err || out || ("hyprctl exited with code " + code);
            } else if (out === "") {
                root.maintenanceBadge = "0 ERRORS";
                root.maintenanceSummary = "Hyprland configuration is clean (0 config errors).";
                root.maintenanceOutput = "✓ hyprctl configerrors returned no errors.";
            } else {
                root.maintenanceBadge = "CONFIG ERRORS";
                root.maintenanceSummary = "Hyprland reported configuration errors. Review the output below.";
                root.maintenanceOutput = out;
            }
        }
    }

    Process {
        id: updateProc

        command: ["bash", "-lc", root.repoLookupSnippet + "; if [ -x \"$REPO/install.sh\" ]; then cd \"$REPO\" && bash ./install.sh --update --yes --no-deps --no-color; else echo 'Could not locate install.sh (set VEYRA_DIR or clone to ~/dotfiles).'; exit 1; fi"]
        stdout: StdioCollector { id: updateOut }
        stderr: StdioCollector { id: updateErr }
        onExited: (code) => {
            root.maintenanceBusy = false;
            root.maintenanceOutput = (updateOut.text + (updateErr.text ? "\n" + updateErr.text : "")).trim();
            if (code === 0) {
                root.maintenanceBadge = "UPDATED";
                root.maintenanceSummary = "Veyra updated successfully. Restart Quickshell or reload Hyprland if needed.";
            } else {
                root.maintenanceBadge = "UPDATE FAILED";
                root.maintenanceSummary = "Update exited with code " + code + ". Review the log below.";
            }
        }
    }

    Process {
        id: welcomeProc

        command: ["qs", "ipc", "-p", Quickshell.shellDir, "call", "welcome", "open"]
    }
}
