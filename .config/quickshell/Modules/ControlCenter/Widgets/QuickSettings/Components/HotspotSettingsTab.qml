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

    spacing: Constants.sizeSm

    ThemedText {
        text: "Changes to adapters or routing apply while the hotspot is off. Network credentials are saved to your local hotspot profile."
        color: Theme.muted
        customSize: Constants.sizeXs + 1
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
    }

    // Connection and routing
    Card {
        Layout.fillWidth: true
        cardRadius: Chrome.radiusLg
        contentPadding: Constants.sizeMd
        backgroundColor: Theme.bgSecondary
        borderColor: Chrome.borderColor

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeMd

            ThemedText {
                text: "CONNECTION & ROUTING"
                customSize: Constants.sizeXs + 1
                font.bold: true
                font.letterSpacing: 0.7
                color: Theme.muted
            }

            ThemedSelect {
                id: wifiAdapterSelect
                Layout.fillWidth: true
                label: "Wi-Fi adapter"
                description: root.wifiInterfaces.length > 1 ? "Adapter that broadcasts the hotspot" : "Adapter used to broadcast the hotspot"
                comboWidth: 132
                fallbackText: root.wifiInterfaces.length ? "Choose adapter" : "No Wi-Fi adapter"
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
                implicitHeight: vpnShareRow.implicitHeight + Constants.sizeMd * 2
                radius: Chrome.radiusMd
                color: Theme.bgTertiary
                border.width: Chrome.borderWidth
                border.color: root.shareVpn ? Chrome.accentTintStrong : Chrome.borderColor

                RowLayout {
                    id: vpnShareRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Constants.sizeMd
                    spacing: Constants.sizeMd

                    SvgIcon {
                        icon: "vpn"
                        iconSize: 18
                        flat: true
                        iconColor: root.shareVpn ? Theme.accent : Theme.muted
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 2

                        ThemedText {
                            text: "Share through VPN"
                            font.bold: true
                            customSize: Constants.sizeSm + 1
                            color: Theme.fg
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                        }

                        ThemedText {
                            text: root.hotspotActive
                                ? "Turn the hotspot off to change routing mode"
                                : (root.selectedInternetInterface === "NONE"
                                   ? "No Internet sharing"
                                   : (root.shareVpn
                                      ? (root.vpnInterface ? "Clients route via " + root.vpnInterface : "No active VPN tunnel detected")
                                      : "Clients route via " + root.currentInternetSource() + (!root.vpnInterface ? " · connect VPN to enable" : "")))
                            color: root.shareVpn ? Theme.accent : Theme.muted
                            customSize: Constants.sizeXs + 1
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 42
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        radius: height / 2
                        color: root.shareVpn ? Theme.accent : Theme.bgSecondary
                        border.width: root.shareVpn ? 0 : Chrome.borderWidth
                        border.color: Chrome.borderColor
                        opacity: (root.backendAvailable && (root.shareVpn || Boolean(root.vpnInterface)) && !root.hotspotActive && !root.busy && !root.interfaceSaving) ? 1 : 0.45

                        Rectangle {
                            width: 18
                            height: 18
                            radius: 9
                            anchors.verticalCenter: parent.verticalCenter
                            x: root.shareVpn ? parent.width - width - 3 : 3
                            color: root.shareVpn ? Theme.bg : Theme.muted

                            Behavior on x {
                                NumberAnimation {
                                    duration: Constants.animFast
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: root.backendAvailable && (root.shareVpn || Boolean(root.vpnInterface)) && !root.hotspotActive && !root.busy && !root.interfaceSaving
                            onClicked: root.vpnSharingToggled(!root.shareVpn)
                        }
                    }
                }
            }

            ThemedSelect {
                id: internetSourceSelect
                Layout.fillWidth: true
                label: "Internet source"
                description: "Automatic follows the default route. No Internet disables sharing."
                comboWidth: 132
                fallbackText: "Automatic"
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
                color: Theme.muted
                customSize: Constants.sizeXs + 1
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
    }

    // Network credentials
    Card {
        Layout.fillWidth: true
        cardRadius: Chrome.radiusLg
        contentPadding: Constants.sizeMd
        backgroundColor: Theme.bgSecondary
        borderColor: Chrome.borderColor

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeSm

            ThemedText {
                text: "NETWORK DETAILS"
                customSize: Constants.sizeXs + 1
                font.bold: true
                font.letterSpacing: 0.7
                color: Theme.muted
            }

            ThemedText {
                text: "Network name"
                customSize: Constants.sizeXs + 1
                color: Theme.muted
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
                color: Theme.muted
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

                Rectangle {
                    implicitWidth: 38
                    implicitHeight: 38
                    radius: Chrome.radiusSm
                    color: Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.showPw ? "eye-off" : "eye"
                        iconSize: 16
                        flat: true
                        iconColor: root.showPw ? Theme.accent : Theme.muted
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showPw = !root.showPw
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                ThemedText {
                    visible: root.statusMsg !== ""
                    text: root.statusMsg
                    color: Theme.muted
                    customSize: Constants.sizeXs + 1
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Item {
                    visible: root.statusMsg === ""
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: saveRow.implicitWidth + Constants.sizeLg * 2
                    implicitHeight: 36
                    radius: Chrome.radiusMd
                    color: Theme.accent
                    opacity: root.saving ? 0.55 : 1

                    RowLayout {
                        id: saveRow
                        anchors.centerIn: parent
                        spacing: 6
                        SvgIcon {
                            icon: "save"
                            iconSize: 14
                            flat: true
                            iconColor: Theme.bg
                        }
                        ThemedText {
                            text: root.saving ? "Saving…" : "Save details"
                            color: Theme.bg
                            font.bold: true
                            customSize: Constants.sizeXs + 2
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !root.saving
                        onClicked: root.saveCredentialsRequested(ssidField.text, pskField.text)
                    }
                }
            }
        }
    }

    // Structured Diagnostics
    Card {
        Layout.fillWidth: true
        cardRadius: Chrome.radiusLg
        contentPadding: Constants.sizeMd
        backgroundColor: Theme.bgSecondary
        borderColor: Chrome.borderColor

        ColumnLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Constants.sizeSm

            RowLayout {
                Layout.fillWidth: true
                ThemedText {
                    text: "DIAGNOSTICS"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Theme.muted
                    Layout.fillWidth: true
                }
                Rectangle {
                    implicitWidth: diagBtnRow.implicitWidth + Constants.sizeMd * 2
                    implicitHeight: 28
                    radius: Chrome.radiusSm
                    color: Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor
                    opacity: root.diagnosticsBusy ? 0.55 : 1

                    RowLayout {
                        id: diagBtnRow
                        anchors.centerIn: parent
                        spacing: 5
                        SvgIcon {
                            icon: "refresh"
                            iconSize: 13
                            flat: true
                            iconColor: Theme.accent
                        }
                        ThemedText {
                            text: root.diagnosticsBusy ? "Checking…" : "Run checks"
                            color: Theme.accent
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: !root.diagnosticsBusy
                        onClicked: root.runDiagnosticsRequested()
                    }
                }
            }

            ThemedText {
                visible: root.diagnosticChecks.length === 0 && root.diagnosticError === ""
                text: "Verify create_ap, Polkit, profile credentials, and Wi-Fi channel AP compatibility."
                color: Theme.muted
                customSize: Constants.sizeXs + 1
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            ThemedText {
                visible: root.diagnosticError !== ""
                text: root.diagnosticError
                color: Chrome.attention
                customSize: Constants.sizeXs + 1
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            Repeater {
                model: root.diagnosticChecks
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: diagRow.implicitHeight + Constants.sizeSm * 2
                    radius: Chrome.radiusSm
                    color: modelData.ok ? Theme.bgTertiary : Chrome.attentionTint
                    border.width: modelData.ok ? 0 : Chrome.borderWidth
                    border.color: Chrome.attention

                    RowLayout {
                        id: diagRow
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Constants.sizeSm
                        spacing: Constants.sizeSm

                        SvgIcon {
                            icon: modelData.ok ? "check" : "warning"
                            iconSize: 14
                            flat: true
                            iconColor: modelData.ok ? Theme.accent : Chrome.attention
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
                                customSize: Constants.sizeXs + 2
                                color: Theme.fg
                                Layout.fillWidth: true
                            }
                            ThemedText {
                                visible: Boolean(modelData.detail)
                                text: modelData.detail || ""
                                customSize: Constants.sizeXs + 1
                                color: modelData.ok ? Theme.muted : Chrome.attention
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
