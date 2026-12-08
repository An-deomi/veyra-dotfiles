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
        const sig = parseInt(signal) || 0;
        if (sig <= 25)
            return "wifi-0";
        if (sig <= 50)
            return "wifi-1";
        if (sig <= 75)
            return "wifi-2";
        return "wifi";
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
            cardRadius: Chrome.radiusMd
            contentPadding: Constants.sizeSm + 2
            readonly property bool isWorking: root.connectionStatus.startsWith("Connecting to ")
            backgroundColor: isWorking
                ? Theme.bgSecondary
                : (root.connectionStatusSuccess ? Chrome.accentTint : Chrome.attentionTint)
            borderColor: isWorking
                ? Chrome.borderColor
                : (root.connectionStatusSuccess ? Chrome.accentTintStrong : Chrome.attention)

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                SvgIcon {
                    icon: connStatusCard.isWorking
                        ? "reload"
                        : (root.connectionStatusSuccess ? "check" : "warning")
                    iconSize: 15
                    flat: true
                    iconColor: connStatusCard.isWorking
                        ? Theme.accent
                        : (root.connectionStatusSuccess ? Theme.accent : Chrome.attention)
                    Layout.alignment: Qt.AlignTop
                    Layout.topMargin: 2
                }

                ThemedText {
                    text: root.connectionStatus
                    color: Theme.fg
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
            cardRadius: Chrome.radiusLg
            contentPadding: Constants.sizeMd
            backgroundColor: Chrome.attentionTint
            borderColor: Chrome.attention

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    SvgIcon { icon: "warning"; iconSize: 16; flat: true; iconColor: Chrome.attention }
                    ThemedText {
                        text: "Forget saved Wi-Fi?"
                        color: Theme.fg
                        customSize: Constants.sizeSm + 1
                        font.bold: true
                        Layout.fillWidth: true
                    }
                }

                ThemedText {
                    text: 'Remove "' + root.forgetProfileSsid + '" from saved Wi-Fi networks?'
                    color: Theme.muted
                    customSize: Constants.sizeXs + 2
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.savedActionMessage !== "" && !root.savedActionSuccess
                    text: root.savedActionMessage
                    color: Chrome.attention
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeXs
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: forgetCancelLabel.implicitWidth + Constants.sizeMd * 2
                        implicitHeight: 32
                        radius: Chrome.radiusSm
                        color: Theme.bgSecondary
                        border.width: Chrome.borderWidth
                        border.color: Chrome.borderColor
                        opacity: forgetSavedProc.running ? 0.5 : 1

                        ThemedText {
                            id: forgetCancelLabel
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: Theme.fg
                            customSize: Constants.sizeXs + 1
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                        TapHandler {
                            enabled: !forgetSavedProc.running
                            onTapped: {
                                root.forgetProfileUuid = "";
                                root.forgetProfileSsid = "";
                                root.savedActionMessage = "";
                                root.savedActionSuccess = false;
                            }
                        }
                    }

                    Rectangle {
                        implicitWidth: forgetConfirmLabel.implicitWidth + Constants.sizeMd * 2
                        implicitHeight: 32
                        radius: Chrome.radiusSm
                        color: Chrome.attention
                        opacity: forgetSavedProc.running ? 0.5 : 1

                        ThemedText {
                            id: forgetConfirmLabel
                            anchors.centerIn: parent
                            text: forgetSavedProc.running ? "Removing…" : "Forget"
                            color: Theme.bg
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }

                        TapHandler {
                            enabled: !forgetSavedProc.running
                            onTapped: {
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
        }

        // Segmented navigation: Nearby | Saved
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 38
            radius: Chrome.radiusMd
            color: Theme.bgSecondary
            border.width: Chrome.borderWidth
            border.color: Chrome.borderColor

            RowLayout {
                anchors.fill: parent
                anchors.margins: 4
                spacing: 4

                Repeater {
                    model: ["Nearby", "Saved"]
                    delegate: Rectangle {
                        required property int index
                        required property string modelData
                        readonly property bool selected: (index === 0 && !root.showSavedProfiles) || (index === 1 && root.showSavedProfiles)
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Chrome.radiusSm
                        color: selected ? Theme.accent : "transparent"

                        Behavior on color {
                            ColorAnimation {
                                duration: Constants.animFast
                            }
                        }

                        ThemedText {
                            anchors.centerIn: parent
                            text: index === 1 && root.savedProfiles.length > 0
                                ? ("Saved (" + root.savedProfiles.length + ")")
                                : modelData
                            customSize: Constants.sizeXs + 2
                            font.bold: parent.selected
                            color: parent.selected ? Theme.bg : Theme.fg
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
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
                    }
                }
            }
        }

        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: availableWidth
            clip: true
            ScrollBar.vertical.policy: ScrollBar.AsNeeded

            ColumnLayout {
                width: parent.width
                spacing: Constants.sizeMd

                // SAVED PROFILES TAB
                ColumnLayout {
                    visible: root.showSavedProfiles
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    Card {
                        visible: root.savedActionMessage !== ""
                        Layout.fillWidth: true
                        cardRadius: Chrome.radiusMd
                        contentPadding: Constants.sizeSm
                        backgroundColor: root.savedActionSuccess ? Chrome.accentTint : Chrome.attentionTint
                        borderColor: root.savedActionSuccess ? Chrome.accentTintStrong : Chrome.attention

                        ThemedText {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            text: root.savedActionMessage
                            color: Theme.fg
                            customSize: Constants.sizeXs + 1
                            wrapMode: Text.WordWrap
                        }
                    }

                    ThemedText {
                        visible: savedProfilesProc.running
                        text: "Loading saved networks…"
                        color: Theme.muted
                        customSize: Constants.sizeXs + 2
                        Layout.fillWidth: true
                    }

                    Card {
                        visible: !savedProfilesProc.running && root.savedProfiles.length === 0
                        Layout.fillWidth: true
                        cardRadius: Chrome.radiusLg
                        contentPadding: Constants.sizeLg
                        backgroundColor: Theme.bgSecondary
                        borderColor: Chrome.borderColor

                        GhostEmptyState {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            icon: "wifi-off"
                            text: "No saved Wi-Fi profiles found"
                        }
                    }

                    Repeater {
                        model: root.savedProfiles
                        delegate: SavedWifiProfileDelegate {
                            controller: root
                            profileData: modelData
                        }
                    }
                }

                // NEARBY EMPTY / OFF / SCANNING STATE
                Card {
                    visible: !root.showSavedProfiles && (!root.isActive || root.wifiList.length === 0)
                    Layout.fillWidth: true
                    cardRadius: Chrome.radiusLg
                    contentPadding: Constants.sizeLg
                    backgroundColor: Theme.bgSecondary
                    borderColor: Chrome.borderColor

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
                                icon: "reload"
                                iconColor: Theme.accent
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
                            icon: "wifi-off"
                            text: !root.isActive
                                ? "Wi-Fi is turned off"
                                : "No nearby networks found"
                        }

                        ThemedText {
                            visible: root.isActive && root.isScanning
                            Layout.alignment: Qt.AlignHCenter
                            text: "Scanning for nearby networks…"
                            color: Theme.fg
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
                            color: Theme.muted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, knownCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: Theme.bgSecondary
                            ThemedText {
                                id: knownCnt
                                anchors.centerIn: parent
                                text: String(root.savedList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Theme.muted
                            }
                        }
                    }

                    Repeater {
                        model: root.savedList

                        ControlCenterListDelegate {
                            wifiStyle: true
                            isConnecting: root.connecting && root.connectErrorSsid === modelData.ssid
                            Layout.fillWidth: true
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
                            color: Theme.muted
                            Layout.fillWidth: true
                        }
                        Rectangle {
                            implicitWidth: Math.max(24, availCnt.implicitWidth + Constants.sizeSm * 2)
                            implicitHeight: 20
                            radius: height / 2
                            color: Theme.bgSecondary
                            ThemedText {
                                id: availCnt
                                anchors.centerIn: parent
                                text: String(root.availableList.length)
                                customSize: Constants.sizeXs
                                font.bold: true
                                font.features: ({ "tnum": 1 })
                                color: Theme.muted
                            }
                        }
                    }

                    Repeater {
                        model: root.availableList

                        ColumnLayout {
                            id: netItem

                            readonly property bool isPending: root.pendingSsid === modelData.ssid
                            property bool showPassword: false

                            Layout.fillWidth: true
                            spacing: Constants.sizeXs

                            ControlCenterListDelegate {
                                wifiStyle: true
                                isConnecting: root.connecting && root.connectErrorSsid === modelData.ssid
                                Layout.fillWidth: true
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

                            Rectangle {
                                id: pwBlock

                                Layout.fillWidth: true
                                Layout.preferredHeight: netItem.isPending ? pwCol.implicitHeight + Constants.sizeMd * 2 : 0
                                opacity: netItem.isPending ? 1 : 0
                                visible: opacity > 0.001
                                clip: true
                                radius: Chrome.radiusLg
                                color: Theme.bgSecondary
                                border.width: Chrome.borderWidth
                                border.color: Chrome.accentTintStrong

                                Connections {
                                    target: root
                                    function onFocusPasswordRequested() {
                                        if (netItem.isPending)
                                            pwField.forceActiveFocus();
                                    }
                                    function onPendingSsidChanged() {
                                        pwField.text = "";
                                        netItem.showPassword = false;
                                    }
                                }

                                ColumnLayout {
                                    id: pwCol
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: Constants.sizeMd
                                    spacing: Constants.sizeSm

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Constants.sizeXs

                                        VeyraTextField {
                                            id: pwField
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 0
                                            echoMode: netItem.showPassword ? TextInput.Normal : TextInput.Password
                                            placeholderText: "Wi-Fi password"
                                            enabled: !root.connecting
                                            onTextChanged: root.passwordInput = text
                                            onAccepted: root.submitPassword()
                                            Keys.onEscapePressed: root.cancelPassword()
                                        }

                                        Rectangle {
                                            implicitWidth: 38
                                            implicitHeight: 38
                                            radius: Chrome.radiusSm
                                            color: Theme.bgTertiary
                                            border.width: Chrome.borderWidth
                                            border.color: Chrome.borderColor

                                            SvgIcon {
                                                anchors.centerIn: parent
                                                icon: netItem.showPassword ? "eye-off" : "eye"
                                                iconSize: 16
                                                flat: true
                                                iconColor: netItem.showPassword ? Theme.accent : Theme.muted
                                            }

                                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                                            TapHandler { onTapped: netItem.showPassword = !netItem.showPassword }
                                        }
                                    }

                                    ThemedText {
                                        visible: root.connectError !== "" && root.connectErrorSsid === modelData.ssid
                                        text: root.connectError
                                        color: Chrome.attention
                                        customSize: Constants.sizeXs + 1
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Constants.sizeXs
                                        Item { Layout.fillWidth: true }

                                        Rectangle {
                                            implicitWidth: cancelLbl.implicitWidth + Constants.sizeMd * 2
                                            implicitHeight: 32
                                            radius: Chrome.radiusSm
                                            color: Theme.bgTertiary
                                            border.width: Chrome.borderWidth
                                            border.color: Chrome.borderColor

                                            ThemedText {
                                                id: cancelLbl
                                                anchors.centerIn: parent
                                                text: "Cancel"
                                                color: Theme.fg
                                                customSize: Constants.sizeXs + 1
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: root.cancelPassword()
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: connectLbl.implicitWidth + Constants.sizeLg * 2
                                            implicitHeight: 32
                                            radius: Chrome.radiusSm
                                            color: Theme.accent
                                            opacity: root.connecting ? 0.5 : 1

                                            ThemedText {
                                                id: connectLbl
                                                anchors.centerIn: parent
                                                text: root.connecting ? "Connecting…" : "Connect"
                                                color: Theme.bg
                                                font.bold: true
                                                customSize: Constants.sizeXs + 1
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                enabled: !root.connecting
                                                onClicked: root.submitPassword()
                                            }
                                        }
                                    }
                                }

                                Behavior on Layout.preferredHeight {
                                    NumberAnimation {
                                        duration: Constants.animNormal
                                        easing.type: Easing.OutCubic
                                    }
                                }

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Constants.animNormal
                                    }
                                }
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
