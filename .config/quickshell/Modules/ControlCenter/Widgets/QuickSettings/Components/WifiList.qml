import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

Rectangle {
    id: root

    property bool expanded: false
    property bool isActive: false
    property bool wifiConnected: false
    property string connectedSsid: ""
    property string wifiIp: ""
    property string wifiBand: ""
    property string wifiChannel: ""
    property int activeSignal: 0
    property string activeProfileUuid: ""
    property bool activeCanShare: false
    property bool qrAvailable: false
    property var wifiList: []
    property bool isScanning: false
    property bool timedOut: false
    property bool isVisible: true
    property string connectionStatus: ""
    property bool connectionStatusSuccess: false

    readonly property var savedList: {
        let res = [];
        for (let i = 0; i < root.wifiList.length; i++) {
            const net = root.wifiList[i];
            if ((net.saved || net.active) && root.pendingSsid !== net.ssid)
                res.push(net);
        }
        return res;
    }
    readonly property var availableList: {
        let res = [];
        for (let i = 0; i < root.wifiList.length; i++) {
            const net = root.wifiList[i];
            if ((!net.saved && !net.active) ||
                (!net.active && root.pendingSsid === net.ssid))
                res.push(net);
        }
        return res;
    }

    signal connect(string ssid)
    signal refreshRequested()
    signal powerToggled()
    signal connectWithPassword(string ssid, string password)
    signal passwordCancelled()
    signal focusPasswordRequested()

    property string pendingSsid: ""
    property string passwordInput: ""
    property bool connecting: false
    property string connectError: ""
    property string connectErrorSsid: ""
    property bool showSavedProfiles: false
    property var savedProfiles: []
    property string editingProfileUuid: ""
    property string newSavedPassword: ""
    property string savedActionMessage: ""
    property bool savedActionSuccess: false
    property string forgetProfileUuid: ""
    property string forgetProfileSsid: ""
    property string shownSavedPasswordUuid: ""
    property string shownSavedPassword: ""
    property string loadingSavedPasswordUuid: ""
    property string copiedProfileUuid: ""
    property bool heroPasswordCopied: false
    property bool qrOpen: false
    property bool qrLoading: false
    property string qrSource: ""
    property string qrError: ""
    readonly property bool savedPasswordBusy: savedPasswordProc.running
    readonly property string script: Quickshell.shellDir + "/Modules/ControlCenter/scripts/wifi.py"

    function openConnectionEditor() {
        settingsProc.running = true;
    }

    function loadSavedProfiles() {
        savedProfilesProc.command = ["python3", root.script, "saved"];
        savedProfilesProc.running = false;
        savedProfilesProc.running = true;
    }

    function openSavedProfiles() {
        root.showSavedProfiles = true;
        root.editingProfileUuid = "";
        root.newSavedPassword = "";
        root.savedActionMessage = "";
        root.savedActionSuccess = false;
        root.loadSavedProfiles();
    }

    function askForgetProfile(ssid, profileUuid) {
        if (forgetSavedProc.running)
            return;
        root.forgetProfileSsid = ssid;
        root.forgetProfileUuid = profileUuid || "";
        root.savedActionMessage = "";
        root.savedActionSuccess = false;
        root.editingProfileUuid = "";
        root.shownSavedPasswordUuid = "";
        root.shownSavedPassword = "";
    }

    function saveSavedPassword(profileUuid) {
        if (root.newSavedPassword === "" || savedPasswordProc.running)
            return;

        root.savedActionMessage = "";
        root.savedActionSuccess = false;
        // Secret travels over stdin, never in argv (/proc/<pid>/cmdline).
        savedPasswordProc.stdinEnabled = true;
        savedPasswordProc.command = ["python3", root.script, "set-password", profileUuid, "--stdin"];
        savedPasswordProc.running = true;
        savedPasswordProc.write(root.newSavedPassword + "\n");
        savedPasswordProc.stdinEnabled = false;
    }

    function toggleSavedPassword(profile) {
        const uuid = profile.profile_uuid;

        if (root.shownSavedPasswordUuid === uuid) {
            root.shownSavedPasswordUuid = "";
            root.shownSavedPassword = "";
            return;
        }

        if (showSavedPasswordProc.running)
            return;

        root.shownSavedPasswordUuid = "";
        root.shownSavedPassword = "";
        root.loadingSavedPasswordUuid = uuid;
        root.savedActionMessage = "";
        showSavedPasswordProc.copyAfterFetch = false;
        showSavedPasswordProc.command = ["python3", root.script, "get-password", uuid];
        showSavedPasswordProc.running = true;
    }

    function copySecretText(secret, profileUuid) {
        if (!secret || copyProc.running)
            return;
        copyProc.command = ["wl-copy"];
        copyProc.stdinEnabled = true;
        copyProc.running = true;
        copyProc.write(String(secret));
        copyProc.stdinEnabled = false;
        if (profileUuid === "__hero__") {
            root.heroPasswordCopied = true;
            heroCopyTimer.restart();
        } else {
            root.copiedProfileUuid = profileUuid || "";
            savedCopyTimer.restart();
        }
    }

    function copyActivePassword() {
        if (!root.activeProfileUuid || showSavedPasswordProc.running)
            return;
        showSavedPasswordProc.copyAfterFetch = true;
        showSavedPasswordProc.command = ["python3", root.script, "get-password", root.activeProfileUuid];
        showSavedPasswordProc.running = true;
    }

    function toggleHeroQr() {
        if (root.qrOpen) {
            root.qrOpen = false;
            return;
        }
        if (!root.activeProfileUuid)
            return;
        root.qrOpen = true;
        root.qrError = "";
        root.qrLoading = true;
        qrProc.command = ["python3", root.script, "qr", root.activeProfileUuid];
        qrProc.running = true;
    }

    function disconnectActive() {
        if (disconnectProc.running)
            return;
        disconnectProc.command = ["python3", root.script, "disconnect", root.connectedSsid];
        disconnectProc.running = true;
    }

    function requestConnect(net, forcePassword) {
        if (net.active || !net.security) {
            root.connect(net.ssid);
            return;
        }

        if (!forcePassword && net.saved && (!net.can_change_password || net.has_password)) {
            root.connect(net.ssid);
            return;
        }

        root.connectError = "";
        root.pendingSsid = net.ssid;
    }

    function submitPassword() {
        if (root.passwordInput === "" || root.connecting)
            return;
        root.connectWithPassword(root.pendingSsid, root.passwordInput);
    }

    function cancelPassword() {
        root.passwordInput = "";
        root.pendingSsid = "";
        root.passwordCancelled();
    }

    function getWifiIcon(signal) {
        return "pixel-wifi";
    }

    function bandBadge(net) {
        if (net.active_band)
            return net.active_band;
        const bands = Array.isArray(net.bands) ? net.bands : [];
        if (bands.length === 0)
            return "";
        if (bands.length === 1)
            return bands[0];
        return "Dual";
    }

    function signalLabel(signal) {
        const sig = parseInt(signal) || 0;
        if (sig > 75)
            return "Excellent · " + sig + "%";
        if (sig > 50)
            return "Good · " + sig + "%";
        return "Weak · " + sig + "%";
    }

    onPendingSsidChanged: {
        AppState.textInputActive = (pendingSsid !== "" || editingProfileUuid !== "");
        root.passwordInput = "";
        if (pendingSsid !== "")
            focusTimer.restart();
    }

    onEditingProfileUuidChanged: {
        AppState.textInputActive = (pendingSsid !== "" || editingProfileUuid !== "");
        root.newSavedPassword = "";
    }

    onExpandedChanged: {
        if (!expanded && pendingSsid !== "")
            cancelPassword();
        if (!expanded) {
            root.showSavedProfiles = false;
            root.editingProfileUuid = "";
            root.newSavedPassword = "";
            root.shownSavedPasswordUuid = "";
            root.shownSavedPassword = "";
            root.loadingSavedPasswordUuid = "";
            root.qrOpen = false;
        }
    }

    onWifiConnectedChanged: {
        if (!wifiConnected) {
            root.qrOpen = false;
            root.qrSource = "";
        }
    }

    onConnectingChanged: {
        if (!connecting && pendingSsid !== "")
            closeCheck.restart();
    }

    Component.onDestruction: AppState.textInputActive = false

    Timer {
        id: focusTimer
        interval: 150
        repeat: false
        onTriggered: root.focusPasswordRequested()
    }

    Timer {
        id: closeCheck
        interval: 300
        repeat: false
        onTriggered: {
            if (root.connectError === "")
                root.cancelPassword();
        }
    }

    Timer {
        id: heroCopyTimer
        interval: 2000
        repeat: false
        onTriggered: root.heroPasswordCopied = false
    }

    Timer {
        id: savedCopyTimer
        interval: 2000
        repeat: false
        onTriggered: root.copiedProfileUuid = ""
    }

    Layout.fillWidth: true
    Layout.fillHeight: expanded
    implicitHeight: expanded ? 180 : 0
    opacity: expanded ? 1 : 0
    visible: opacity > 0
    clip: true
    radius: 0
    color: "transparent"
    border.width: 0

    ColumnLayout {
        id: wifiListCol
        anchors.fill: parent
        spacing: Constants.sizeSm

        WifiHeroCard {
            Layout.fillWidth: true
            radioOn: root.isActive
            connected: root.wifiConnected
            ssid: root.connectedSsid
            ipAddress: root.wifiIp
            bandLabel: root.wifiBand
                ? (root.wifiChannel ? (root.wifiBand + " · ch " + root.wifiChannel) : root.wifiBand)
                : ""
            signalStrength: root.activeSignal
            canShare: root.activeCanShare
            qrAvailable: root.qrAvailable
            qrOpen: root.qrOpen
            qrLoading: root.qrLoading
            qrSource: root.qrSource
            qrError: root.qrError
            passwordCopied: root.heroPasswordCopied
            onPowerToggled: root.powerToggled()
            onDisconnectRequested: root.disconnectActive()
            onCopyPasswordRequested: root.copyActivePassword()
            onToggleQrRequested: root.toggleHeroQr()
        }

        // Connection status banner
        Card {
            id: connStatusCard
            visible: root.connectionStatus !== ""
            Layout.fillWidth: true
            cardRadius: Tokens.radiusMd
            contentPadding: Constants.sizeSm + 2
            readonly property bool isWorking: root.connectionStatus.startsWith("Connecting to ")
            backgroundColor: isWorking
                ? Tokens.surface1
                : (root.connectionStatusSuccess ? Tokens.surfaceAccentWarm : Tokens.dangerTint)
            borderColor: isWorking
                ? Tokens.outlineSubtle
                : (root.connectionStatusSuccess ? Tokens.outlineActive : Tokens.danger)

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                SvgIcon {
                    icon: connStatusCard.isWorking
                        ? "pixel-refresh"
                        : (root.connectionStatusSuccess ? "pixel-check" : "pixel-warning")
                    iconSize: 15
                    flat: true
                    iconColor: connStatusCard.isWorking
                        ? Tokens.accent
                        : (root.connectionStatusSuccess ? Tokens.accent : Tokens.danger)
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 2
                }

                ThemedText {
                    text: root.connectionStatus
                    color: Tokens.textPrimary
                    customSize: Constants.sizeXs + 2
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        // Forget confirmation card
        Card {
            visible: root.forgetProfileUuid !== "" || root.forgetProfileSsid !== ""
            Layout.fillWidth: true
            cardRadius: Tokens.radiusLg
            contentPadding: Constants.sizeMd
            backgroundColor: Tokens.dangerTint
            borderColor: Tokens.danger

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    SvgIcon { icon: "pixel-warning"; iconSize: 16; flat: true; iconColor: Tokens.danger }
                    ThemedText {
                        text: "Forget saved Wi-Fi?"
                        color: Tokens.textPrimary
                        customSize: Constants.sizeSm + 1
                        font.bold: true
                        Layout.fillWidth: true
                    }
                }

                ThemedText {
                    text: 'Remove "' + root.forgetProfileSsid + '" from saved Wi-Fi networks?'
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 2
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.savedActionMessage !== "" && !root.savedActionSuccess
                    text: root.savedActionMessage
                    color: Tokens.danger
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    Item { Layout.fillWidth: true }

                    VeyraButton {
                        text: "Cancel"
                        variant: "secondary"
                        enabled: !forgetSavedProc.running
                        onClicked: {
                            root.forgetProfileUuid = "";
                            root.forgetProfileSsid = "";
                            root.savedActionMessage = "";
                            root.savedActionSuccess = false;
                        }
                    }

                    VeyraButton {
                        text: forgetSavedProc.running ? "Removing…" : "Forget"
                        variant: "danger"
                        enabled: !forgetSavedProc.running
                        onClicked: {
                            root.savedActionMessage = "";
                            root.savedActionSuccess = false;
                            const target = root.forgetProfileUuid !== ""
                                ? ("uuid:" + root.forgetProfileUuid)
                                : root.forgetProfileSsid;
                            forgetSavedProc.command = ["python3", root.script, "forget", target];
                            forgetSavedProc.running = true;
                        }
                    }
                }
            }
        }

        // Lifted inline password prompt (full width, visible without scrolling)
        Card {
            id: pwPromptCard

            property bool showPassword: false

            visible: root.pendingSsid !== ""
            Layout.fillWidth: true
            cardRadius: Tokens.radiusLg
            contentPadding: 10
            backgroundColor: Tokens.surface1
            borderColor: Tokens.outlineActive

            Connections {
                target: root

                function onFocusPasswordRequested() {
                    if (root.pendingSsid !== "")
                        pwField.forceActiveFocus();
                }

                function onPendingSsidChanged() {
                    pwField.text = "";
                    pwPromptCard.showPassword = false;
                }
            }

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeXs

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs

                    SvgIcon {
                        icon: "pixel-lock"
                        crisp: true
                        iconSize: 14
                        flat: true
                        iconColor: Tokens.accent
                    }

                    ThemedText {
                        text: "Connect to " + root.pendingSsid
                        color: Tokens.textPrimary
                        customSize: Constants.sizeSm
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs

                    VeyraTextField {
                        id: pwField

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        echoMode: pwPromptCard.showPassword ? TextInput.Normal : TextInput.Password
                        placeholderText: "Wi-Fi password"
                        enabled: !root.connecting
                        onTextChanged: root.passwordInput = text
                        onAccepted: root.submitPassword()
                        Keys.onEscapePressed: root.cancelPassword()
                    }

                    Item {
                        implicitWidth: 36
                        implicitHeight: 38

                        HoverHandler {
                            cursorShape: Qt.PointingHandCursor
                        }

                        TapHandler {
                            id: pwEyeTap

                            onTapped: pwPromptCard.showPassword = !pwPromptCard.showPassword
                        }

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
                            y: pwEyeTap.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusSm
                            color: pwPromptCard.showPassword ? Tokens.surfaceAccentWarm : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: pwPromptCard.showPassword ? Tokens.outlineActive : Tokens.outlineSubtle

                            Behavior on y {
                                NumberAnimation {
                                    duration: Tokens.pressDuration
                                    easing.type: Easing.OutCubic
                                }
                            }

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: pwPromptCard.showPassword ? "pixel-eye-off" : "pixel-eye"
                                crisp: true
                                iconSize: 15
                                flat: true
                                iconColor: pwPromptCard.showPassword ? Tokens.accent : Tokens.textMuted
                            }
                        }
                    }
                }

                ThemedText {
                    visible: root.connectError !== "" && root.connectErrorSsid === root.pendingSsid
                    text: root.connectError
                    color: Tokens.danger
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs

                    Item {
                        Layout.fillWidth: true
                    }

                    VeyraButton {
                        text: "Cancel"
                        variant: "secondary"
                        onClicked: root.cancelPassword()
                    }

                    VeyraButton {
                        text: root.connecting ? "Connecting…" : "Connect"
                        variant: "primary"
                        enabled: !root.connecting
                        onClicked: root.submitPassword()
                    }
                }
            }
        }

        // Segmented navigation: Nearby | Saved
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: false
            implicitHeight: 36
            radius: Tokens.radiusMd
            color: Tokens.surface1
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineSubtle

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 4

                Repeater {
                    model: ["Nearby", "Saved"]
                    delegate: Item {
                        required property int index
                        required property string modelData
                        readonly property bool selected: (index === 0 && !root.showSavedProfiles) || (index === 1 && root.showSavedProfiles)
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        HoverHandler { id: wifiTabHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            id: wifiTabTap
                            onTapped: {
                                if (index === 0) {
                                    root.showSavedProfiles = false;
                                    root.editingProfileUuid = "";
                                    root.newSavedPassword = "";
                                    root.savedActionMessage = "";
                                } else {
                                    root.openSavedProfiles();
                                }
                            }
                        }

                        Rectangle {
                            visible: selected
                            x: 0; y: 2
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0; y: wifiTabTap.pressed ? Tokens.pressShiftY : 0
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusSm
                            color: selected ? Tokens.accent : (wifiTabHover.hovered ? Tokens.surface2 : "transparent")
                            border.width: selected || wifiTabHover.hovered ? Tokens.outlineWidth : 0
                            border.color: selected ? Tokens.outlineContrast : Tokens.outlineSubtle

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Constants.animFast } }

                            ThemedText {
                                anchors.centerIn: parent
                                text: index === 1 && root.savedProfiles.length > 0
                                    ? ("Saved (" + root.savedProfiles.length + ")")
                                    : modelData
                                customSize: Constants.sizeXs + 2
                                font.bold: true
                                color: selected ? Tokens.surface0 : Tokens.textPrimary
                            }
                        }
                    }
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            ScrollBar.vertical: VeyraScrollBar {}

            ColumnLayout {
                width: parent.width
                spacing: Constants.sizeSm

                // SAVED PROFILES TAB
                ColumnLayout {
                    visible: root.showSavedProfiles
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    Card {
                        visible: root.savedActionMessage !== ""
                        Layout.fillWidth: true
                        cardRadius: Tokens.radiusMd
                        contentPadding: Constants.sizeSm
                        backgroundColor: root.savedActionSuccess ? Tokens.surfaceAccentWarm : Tokens.dangerTint
                        borderColor: root.savedActionSuccess ? Tokens.outlineActive : Tokens.danger

                        ThemedText {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            text: root.savedActionMessage
                            color: Tokens.textPrimary
                            customSize: Constants.sizeXs + 1
                            wrapMode: Text.WordWrap
                        }
                    }

                    ThemedText {
                        visible: savedProfilesProc.running
                        text: "Loading saved networks…"
                        color: Tokens.textMuted
                        customSize: Constants.sizeXs + 2
                        Layout.fillWidth: true
                    }

                    Card {
                        visible: !savedProfilesProc.running && root.savedProfiles.length === 0
                        Layout.fillWidth: true
                        cardRadius: Tokens.radiusLg
                        contentPadding: Constants.sizeMd
                        backgroundColor: Tokens.surface1
                        borderColor: Tokens.outlineSubtle

                        GhostEmptyState {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            crisp: true
                            icon: "pixel-wifi-off"
                            text: "No saved Wi-Fi profiles found"
                        }
                    }

                    GridLayout {
                        id: savedProfilesGrid

                        Layout.fillWidth: true
                        columns: width >= 480 ? 2 : 1
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: root.savedProfiles
                            delegate: SavedWifiProfileDelegate {
                                controller: root
                                profileData: modelData
                                expandedSpan: savedProfilesGrid.columns
                            }
                        }
                    }
                }

                // NEARBY EMPTY / OFF / SCANNING STATE
                Card {
                    visible: !root.showSavedProfiles && (!root.isActive || root.wifiList.length === 0)
                    Layout.fillWidth: true
                    cardRadius: Tokens.radiusLg
                    contentPadding: Constants.sizeMd
                    backgroundColor: Tokens.surface1
                    borderColor: Tokens.outlineSubtle

                    ColumnLayout {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        spacing: Constants.sizeSm

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            width: Constants.size2Xl
                            height: Constants.size2Xl
                            visible: root.isActive && root.isScanning

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: "pixel-refresh"
                                iconColor: Tokens.accent
                                iconSize: Constants.sizeLg
                                flat: true
                            }

                            RotationAnimation on rotation {
                                from: 0
                                to: 360
                                duration: Constants.animExpressive * 2
                                loops: Animation.Infinite
                                running: root.expanded && root.isActive && root.isScanning && root.wifiList.length === 0
                            }
                        }

                        GhostEmptyState {
                            visible: !root.isActive || !root.isScanning
                            Layout.fillWidth: true
                            crisp: true
                            icon: "pixel-wifi-off"
                            text: !root.isActive
                                ? "Wi-Fi is turned off"
                                : "No nearby networks found"
                        }

                        ThemedText {
                            visible: root.isActive && root.isScanning
                            Layout.alignment: Qt.AlignHCenter
                            text: "Scanning for nearby networks…"
                            color: Tokens.textPrimary
                            font.bold: true
                            customSize: Constants.sizeSm
                        }
                    }
                }

                // KNOWN / SAVED NEARBY NETWORKS
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    visible: !root.showSavedProfiles && root.isActive && root.savedList.length > 0

                    RowLayout {
                        Layout.fillWidth: true
                        ThemedText {
                            text: "KNOWN NETWORKS"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            font.letterSpacing: 0.7
                            color: Tokens.textMuted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, knownCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: Tokens.surface2
                            border.width: 1
                            border.color: Tokens.outlineSubtle
                            ThemedText {
                                id: knownCnt
                                anchors.centerIn: parent
                                text: String(root.savedList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Tokens.textMuted
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: width >= 480 ? 2 : 1
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: root.savedList

                            ControlCenterListDelegate {
                                bentoTile: true
                                wifiStyle: true
                                isConnecting: root.connecting && root.connectErrorSsid === modelData.ssid
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                titleText: modelData.ssid
                                badgeText: root.bandBadge(modelData)
                                locked: Boolean(modelData.security)
                                subtitleText: root.connecting && root.connectErrorSsid === modelData.ssid
                                    ? "Connecting…"
                                    : (modelData.active
                                        ? ("Connected · " + root.signalLabel(modelData.signal))
                                        : root.signalLabel(modelData.signal))
                                iconName: root.getWifiIcon(modelData.signal)
                                isActive: modelData.active
                                canForget: true
                                onClicked: root.requestConnect(modelData)
                                onDisconnectClicked: {
                                    disconnectProc.command = ["python3", root.script, "disconnect", modelData.ssid];
                                    disconnectProc.running = true;
                                }
                                onForgetClicked: root.askForgetProfile(modelData.ssid, modelData.profile_uuid || "")
                            }
                        }
                    }
                }

                // AVAILABLE NETWORKS
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    visible: !root.showSavedProfiles && root.isActive && root.availableList.length > 0

                    RowLayout {
                        Layout.fillWidth: true
                        ThemedText {
                            text: "AVAILABLE NETWORKS"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            font.letterSpacing: 0.7
                            color: Tokens.textMuted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, availCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: Tokens.surface2
                            border.width: 1
                            border.color: Tokens.outlineSubtle
                            ThemedText {
                                id: availCnt
                                anchors.centerIn: parent
                                text: String(root.availableList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Tokens.textMuted
                            }
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: width >= 480 ? 2 : 1
                        columnSpacing: 8
                        rowSpacing: 8

                        Repeater {
                            model: root.availableList

                            ControlCenterListDelegate {
                                bentoTile: true
                                highlighted: root.pendingSsid === modelData.ssid
                                wifiStyle: true
                                isConnecting: root.connecting && root.connectErrorSsid === modelData.ssid
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: 1
                                Layout.alignment: Qt.AlignTop
                                titleText: modelData.ssid
                                badgeText: root.bandBadge(modelData)
                                locked: Boolean(modelData.security)
                                subtitleText: root.connecting && root.connectErrorSsid === modelData.ssid
                                    ? "Connecting…"
                                    : (root.signalLabel(modelData.signal) + (modelData.security ? (" · " + modelData.security) : " · Open"))
                                iconName: root.getWifiIcon(modelData.signal)
                                isActive: false
                                onClicked: root.requestConnect(modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    Process {
        id: savedProfilesProc
        command: ["python3", root.script, "saved"]

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const result = JSON.parse(data.trim());
                    root.savedProfiles = Array.isArray(result) ? result : [];
                } catch (e) {
                    root.savedProfiles = [];
                    root.savedActionMessage = "Could not read saved Wi-Fi profiles.";
                    root.savedActionSuccess = false;
                }
            }
        }
    }

    Process {
        id: showSavedPasswordProc
        property bool copyAfterFetch: false

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;

                const wantsCopy = showSavedPasswordProc.copyAfterFetch;
                showSavedPasswordProc.copyAfterFetch = false;
                const targetUuid = root.loadingSavedPasswordUuid;
                root.loadingSavedPasswordUuid = "";

                try {
                    const result = JSON.parse(data.trim());
                    if (wantsCopy) {
                        if (result.success && result.password)
                            root.copySecretText(String(result.password), "__hero__");
                        return;
                    }

                    if (result.success && targetUuid !== "" && root.showSavedProfiles) {
                        root.shownSavedPasswordUuid = targetUuid;
                        root.shownSavedPassword = String(result.password || "");
                        root.savedActionMessage = "";
                        root.savedActionSuccess = true;
                    } else if (targetUuid !== "") {
                        root.shownSavedPasswordUuid = "";
                        root.shownSavedPassword = "";
                        root.savedActionMessage = result.output || "Could not read the saved password.";
                        root.savedActionSuccess = false;
                    }
                } catch (e) {
                    if (!wantsCopy) {
                        root.shownSavedPasswordUuid = "";
                        root.shownSavedPassword = "";
                        root.savedActionMessage = "Could not read NetworkManager's password response.";
                        root.savedActionSuccess = false;
                    }
                }
            }
        }
    }

    Process {
        id: savedPasswordProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const result = JSON.parse(data.trim());
                    root.savedActionMessage = result.output || (
                        result.success ? "Password saved. Reconnect to use it." : "Could not save the password."
                    );
                    root.savedActionSuccess = !!result.success;

                    if (result.success) {
                        root.editingProfileUuid = "";
                        root.newSavedPassword = "";
                        root.qrSource = "";
                        root.loadSavedProfiles();
                    }
                } catch (e) {
                    root.savedActionMessage = "Could not read NetworkManager's response.";
                    root.savedActionSuccess = false;
                }
            }
        }
    }

    Process {
        id: forgetSavedProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const result = JSON.parse(data.trim());
                    root.savedActionMessage = result.output || (
                        result.success ? "Saved network removed." : "Could not remove the saved network."
                    );
                    root.savedActionSuccess = !!result.success;

                    if (result.success) {
                        root.forgetProfileUuid = "";
                        root.forgetProfileSsid = "";
                        root.shownSavedPasswordUuid = "";
                        root.shownSavedPassword = "";
                        root.refreshRequested();
                        if (root.showSavedProfiles)
                            root.loadSavedProfiles();
                    }
                } catch (e) {
                    root.savedActionMessage = "Could not read NetworkManager's response.";
                    root.savedActionSuccess = false;
                }
            }
        }
    }

    Process {
        id: qrProc

        stdout: SplitParser {
            onRead: (data) => {
                if (!data)
                    return;
                try {
                    const d = JSON.parse(data.trim());
                    if (d.success && d.path) {
                        root.qrSource = "file://" + d.path + "?v=" + (d.version || Date.now());
                        root.qrError = "";
                    } else {
                        root.qrSource = "";
                        root.qrError = d.output || "Could not generate QR code.";
                    }
                } catch (e) {
                    root.qrSource = "";
                    root.qrError = "Could not generate QR code.";
                }
            }
        }

        onRunningChanged: {
            if (!running)
                root.qrLoading = false;
        }
    }

    Process {
        id: copyProc
    }

    Process {
        id: settingsProc
        command: ["nm-connection-editor"]
    }

    Process {
        id: disconnectProc
        onRunningChanged: {
            if (!running)
                root.refreshRequested();
        }
    }

    transform: Translate {
        y: root.expanded ? 0 : -Constants.sizeSm
        Behavior on y {
            NumberAnimation {
                duration: Constants.animNormal
                easing.type: Easing.OutCubic
            }
        }
    }

    Behavior on opacity {
        NumberAnimation {
            duration: Constants.animNormal
            easing.type: root.expanded ? Easing.Linear : Easing.OutCubic
        }
    }
}
