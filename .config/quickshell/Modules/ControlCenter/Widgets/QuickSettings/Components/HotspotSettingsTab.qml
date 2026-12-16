import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

ColumnLayout {
    id: root

    property bool hotspotActive: false
    property bool busy: false
    property bool backendAvailable: false
    property bool interfaceSaving: false
    property bool saving: false
    property bool diagnosticsBusy: false
    property bool showPw: false
    property var wifiInterfaces: []
    property var internetInterfaces: ["AUTO", "NONE"]
    property var internetLabels: ({ "AUTO": "Automatic (default route)", "NONE": "No Internet sharing" })
    property string selectedWifiInterface: ""
    property string selectedInternetInterface: "AUTO"
    property string defaultInternetInterface: ""
    property string vpnInterface: ""
    property bool shareVpn: false
    property string interfaceMessage: ""
    property string statusMsg: ""
    property var diagnosticChecks: []
    property string diagnosticError: ""
    property alias ssidText: ssidField.text
    property alias pskText: pskField.text
    readonly property bool editingCredentials: ssidField.activeFocus || pskField.activeFocus

    signal wifiSelected(string iface)
    signal internetSelected(string iface)
    signal vpnSharingToggled(bool enabled)
    signal saveCredentialsRequested(string ssid, string psk)
    signal runDiagnosticsRequested()

    function currentInternetSource() {
        if (root.selectedInternetInterface === "AUTO")
            return root.defaultInternetInterface || "automatic route";
        return root.selectedInternetInterface;
    }

    spacing: 8

    ThemedText {
        text: "Changes to adapters or routing apply while the hotspot is off. Credentials save to your local hotspot profile."
        color: Tokens.textMuted
        customSize: Constants.sizeXs + 1
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }

    GridLayout {
        id: hsSettingsGrid

        Layout.fillWidth: true
        columns: width >= 520 ? 2 : 1
        columnSpacing: 8
        rowSpacing: 8

        // Connection and routing
        Card {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            cardRadius: Tokens.radiusLg
            contentPadding: 10
            backgroundColor: Tokens.surface1
            borderColor: Tokens.outlineSubtle

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeSm

                ThemedText {
                    text: "CONNECTION & ROUTING"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Tokens.textMuted
                }

                ThemedSelect {
                    id: wifiAdapterSelect
                    Layout.fillWidth: true
                    label: "Wi-Fi adapter"
                    description: root.wifiInterfaces.length > 1 ? "Broadcast hotspot adapter" : "Hotspot broadcast adapter"
                    autoFitWidth: false
                    comboWidth: root.width >= 760 ? 156 : 112
                    fallbackText: root.wifiInterfaces.length ? "Choose" : "None"
                    model: root.wifiInterfaces
                    enabled: root.backendAvailable && !root.hotspotActive && !root.busy && !root.interfaceSaving && root.wifiInterfaces.length > 0
                    onActivated: (index) => {
                        if (index >= 0 && index < root.wifiInterfaces.length)
                            root.wifiSelected(root.wifiInterfaces[index]);
                    }
                    Binding {
                        target: wifiAdapterSelect
                        property: "currentIndex"
                        value: root.wifiInterfaces.indexOf(root.selectedWifiInterface)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: vpnShareRow.implicitHeight + Constants.sizeSm * 2
                    radius: Tokens.radiusMd
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: root.shareVpn ? Tokens.outlineActive : Tokens.outlineSubtle

                    RowLayout {
                        id: vpnShareRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Constants.sizeSm
                        spacing: Constants.sizeSm

                        SvgIcon {
                            icon: "pixel-shield"
                            crisp: true
                            iconSize: 16
                            flat: true
                            iconColor: root.shareVpn ? Tokens.accent : Tokens.textMuted
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1

                            ThemedText {
                                text: "Share via VPN"
                                font.bold: true
                                customSize: Constants.sizeSm
                                color: Tokens.textPrimary
                                Layout.fillWidth: true
                                wrapMode: Text.WordWrap
                            }

                            ThemedText {
                                text: root.hotspotActive
                                    ? "Turn off hotspot to change"
                                    : (root.selectedInternetInterface === "NONE"
                                       ? "No Internet sharing"
                                       : (root.shareVpn
                                          ? (root.vpnInterface ? "Via " + root.vpnInterface : "No active VPN")
                                          : "Via " + root.currentInternetSource() + (!root.vpnInterface ? " · VPN off" : "")))
                                color: root.shareVpn ? Tokens.accent : Tokens.textMuted
                                customSize: Constants.sizeXs + 1
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                        }

                        VeyraSwitch {
                            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                            compact: true
                            checked: root.shareVpn
                            enabled: root.backendAvailable && (root.shareVpn || Boolean(root.vpnInterface)) && !root.hotspotActive && !root.busy && !root.interfaceSaving
                            onToggled: (val) => root.vpnSharingToggled(val)
                        }
                    }
                }

                ThemedSelect {
                    id: internetSourceSelect
                    Layout.fillWidth: true
                    label: "Internet source"
                    description: "Auto = default route"
                    autoFitWidth: false
                    comboWidth: root.width >= 760 ? 156 : 112
                    fallbackText: "Auto"
                    model: root.internetInterfaces
                    textMap: root.internetLabels
                    enabled: root.backendAvailable && !root.hotspotActive && !root.busy && !root.interfaceSaving
                    onActivated: (index) => {
                        if (index >= 0 && index < root.internetInterfaces.length)
                            root.internetSelected(root.internetInterfaces[index]);
                    }
                    Binding {
                        target: internetSourceSelect
                        property: "currentIndex"
                        value: root.internetInterfaces.indexOf(root.selectedInternetInterface)
                    }
                }

                ThemedText {
                    visible: root.interfaceMessage !== ""
                    text: root.interfaceMessage
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        // Network credentials
        Card {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            cardRadius: Tokens.radiusLg
            contentPadding: 10
            backgroundColor: Tokens.surface1
            borderColor: Tokens.outlineSubtle

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeXs

                ThemedText {
                    text: "NETWORK DETAILS"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Tokens.textMuted
                }

                ThemedText {
                    text: "Network name"
                    customSize: Constants.sizeXs + 1
                    color: Tokens.textMuted
                }

                VeyraTextField {
                    id: ssidField
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    placeholderText: "Hotspot name"
                }

                ThemedText {
                    text: "Password · 8–63 characters"
                    customSize: Constants.sizeXs + 1
                    color: Tokens.textMuted
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: Constants.sizeXs

                    VeyraTextField {
                        id: pskField
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        echoMode: root.showPw ? TextInput.Normal : TextInput.Password
                        placeholderText: "Hotspot password"
                    }

                    Item {
                        implicitWidth: 36
                        implicitHeight: 38

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { id: hsEyeTap; onTapped: root.showPw = !root.showPw }

                        Rectangle {
                            x: 0; y: 2
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0; y: hsEyeTap.pressed ? Tokens.pressShiftY : 0
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusSm
                            color: root.showPw ? Tokens.surfaceAccentWarm : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: root.showPw ? Tokens.outlineActive : Tokens.outlineSubtle

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: root.showPw ? "pixel-eye-off" : "pixel-eye"
                                crisp: true
                                iconSize: 15
                                flat: true
                                iconColor: root.showPw ? Tokens.accent : Tokens.textMuted
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    spacing: Constants.sizeSm

                    ThemedText {
                        visible: root.statusMsg !== ""
                        text: root.statusMsg
                        color: Tokens.textMuted
                        customSize: Constants.sizeXs + 1
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    Item {
                        visible: root.statusMsg === ""
                        Layout.fillWidth: true
                    }

                    VeyraButton {
                        text: root.saving ? "Saving…" : "Save details"
                        variant: "primary"
                        enabled: !root.saving
                        onClicked: root.saveCredentialsRequested(ssidField.text, pskField.text)
                    }
                }
            }
        }

        // Full-span Structured Diagnostics
        Card {
            Layout.columnSpan: hsSettingsGrid.columns
            Layout.fillWidth: true
            cardRadius: Tokens.radiusLg
            contentPadding: 10
            backgroundColor: Tokens.surface1
            borderColor: Tokens.outlineSubtle

            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: Constants.sizeXs

                RowLayout {
                    Layout.fillWidth: true

                    ThemedText {
                        text: "DIAGNOSTICS"
                        customSize: Constants.sizeXs + 1
                        font.bold: true
                        font.letterSpacing: 0.7
                        color: Tokens.textMuted
                        Layout.fillWidth: true
                    }

                    Item {
                        implicitWidth: diagBtnRow.implicitWidth + Constants.sizeSm * 2 + 4
                        implicitHeight: 28
                        opacity: root.diagnosticsBusy ? 0.55 : 1

                        HoverHandler { id: diagHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            id: diagTap
                            enabled: !root.diagnosticsBusy
                            onTapped: root.runDiagnosticsRequested()
                        }

                        Rectangle {
                            x: 0; y: 2
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusSm
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0; y: diagTap.pressed && !root.diagnosticsBusy ? Tokens.pressShiftY : 0
                            width: parent.width; height: Math.max(0, parent.height - 2)
                            radius: Tokens.radiusSm
                            color: diagHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: diagHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                            RowLayout {
                                id: diagBtnRow
                                anchors.centerIn: parent
                                spacing: 5

                                SvgIcon {
                                    icon: "pixel-refresh"
                                    crisp: true
                                    iconSize: 13
                                    flat: true
                                    iconColor: Tokens.accent
                                }

                                ThemedText {
                                    text: root.diagnosticsBusy ? "Checking…" : "Run checks"
                                    color: Tokens.accent
                                    customSize: Constants.sizeXs + 1
                                    font.bold: true
                                }
                            }
                        }
                    }
                }

                ThemedText {
                    visible: root.diagnosticChecks.length === 0 && root.diagnosticError === ""
                    text: "Verify create_ap, Polkit, profile credentials, and Wi-Fi channel AP compatibility."
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                ThemedText {
                    visible: root.diagnosticError !== ""
                    text: root.diagnosticError
                    color: Tokens.danger
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                GridLayout {
                    visible: root.diagnosticChecks.length > 0
                    Layout.fillWidth: true
                    columns: width >= 440 ? 2 : 1
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: root.diagnosticChecks
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            Layout.preferredWidth: 1
                            Layout.alignment: Qt.AlignTop
                            implicitHeight: diagRow.implicitHeight + Constants.sizeXs * 2
                            radius: Tokens.radiusSm
                            color: modelData.ok ? Tokens.surface2 : Tokens.dangerTint
                            border.width: Tokens.outlineWidth
                            border.color: modelData.ok ? Tokens.outlineSubtle : Tokens.danger

                            RowLayout {
                                id: diagRow
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Constants.sizeXs
                                spacing: Constants.sizeXs

                                SvgIcon {
                                    icon: modelData.ok ? "pixel-check" : "pixel-warning"
                                    crisp: true
                                    iconSize: 13
                                    flat: true
                                    iconColor: modelData.ok ? Tokens.accent : Tokens.danger
                                    Layout.alignment: Qt.AlignTop
                                    Layout.topMargin: 2
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1

                                    ThemedText {
                                        text: modelData.label || ""
                                        font.bold: true
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    ThemedText {
                                        visible: Boolean(modelData.detail)
                                        text: modelData.detail || ""
                                        customSize: Constants.sizeXs
                                        color: modelData.ok ? Tokens.textMuted : Tokens.danger
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
