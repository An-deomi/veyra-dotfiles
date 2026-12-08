import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Saved NetworkManager connection card. All state/actions remain owned by WifiList.
Card {
    id: savedProfileDelegate

    property var controller
    property var profileData: ({})
    property bool showEditPassword: false

    readonly property string uuid: String(profileData.profile_uuid || "")
    readonly property bool isShowingPassword: controller.shownSavedPasswordUuid === uuid
    readonly property bool isLoadingPassword: controller.loadingSavedPasswordUuid === uuid
    readonly property bool isEditingPassword: controller.editingProfileUuid === uuid
    readonly property bool isCopied: controller.copiedProfileUuid === uuid

    Layout.fillWidth: true
    cardRadius: Chrome.radiusLg
    contentPadding: Constants.sizeMd
    backgroundColor: Theme.bgSecondary
    borderColor: isEditingPassword || isShowingPassword ? Chrome.accentTintStrong : Chrome.borderColor

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeSm

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            Rectangle {
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                radius: Chrome.radiusMd
                color: Theme.bgTertiary
                border.width: Chrome.borderWidth
                border.color: Chrome.borderColor

                SvgIcon {
                    anchors.centerIn: parent
                    icon: savedProfileDelegate.profileData.has_password ? "lock" : "wifi"
                    iconSize: 16
                    flat: true
                    iconColor: Theme.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 1

                ThemedText {
                    text: savedProfileDelegate.profileData.ssid || ""
                    color: Theme.fg
                    customSize: Constants.sizeSm + 1
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                ThemedText {
                    text: {
                        const sec = String(savedProfileDelegate.profileData.key_mgmt || "").toUpperCase();
                        const name = String(savedProfileDelegate.profileData.profile_name || "");
                        if (name && name !== savedProfileDelegate.profileData.ssid)
                            return sec ? (name + " · " + sec) : name;
                        return sec || "Open network";
                    }
                    color: Theme.muted
                    customSize: Constants.sizeXs + 1
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }

            // Reveal password icon button
            Rectangle {
                visible: Boolean(savedProfileDelegate.profileData.can_change_password)
                    && Boolean(savedProfileDelegate.profileData.has_password)
                implicitWidth: 32
                implicitHeight: 32
                radius: Chrome.radiusSm
                color: savedProfileDelegate.isShowingPassword ? Chrome.accentTint : Theme.bgTertiary
                border.width: Chrome.borderWidth
                border.color: savedProfileDelegate.isShowingPassword ? Chrome.accentTintStrong : Chrome.borderColor

                SvgIcon {
                    anchors.centerIn: parent
                    icon: savedProfileDelegate.isLoadingPassword
                        ? "reload"
                        : (savedProfileDelegate.isShowingPassword ? "eye-off" : "eye")
                    iconSize: 15
                    flat: true
                    iconColor: savedProfileDelegate.isShowingPassword ? Theme.accent : Theme.fg
                }

                HoverHandler { cursorShape: Qt.PointingHandCursor }

                TapHandler {
                    enabled: controller.loadingSavedPasswordUuid === ""
                        || savedProfileDelegate.isLoadingPassword
                    onTapped: controller.toggleSavedPassword(savedProfileDelegate.profileData)
                }
            }

            // Edit password / Settings pill
            Rectangle {
                implicitWidth: savedEditLabel.implicitWidth + Constants.sizeSm * 2 + 4
                implicitHeight: 32
                radius: Chrome.radiusSm
                color: savedProfileDelegate.isEditingPassword ? Chrome.accentTintStrong : Chrome.accentTint
                border.width: Chrome.borderWidth
                border.color: Chrome.accentTintStrong

                ThemedText {
                    id: savedEditLabel
                    anchors.centerIn: parent
                    text: savedProfileDelegate.profileData.can_change_password ? "Edit" : "Settings"
                    color: Theme.accent
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                }

                HoverHandler { cursorShape: Qt.PointingHandCursor }

                TapHandler {
                    onTapped: {
                        controller.savedActionMessage = "";
                        controller.savedActionSuccess = false;
                        if (savedProfileDelegate.profileData.can_change_password) {
                            if (savedProfileDelegate.isEditingPassword) {
                                controller.editingProfileUuid = "";
                                controller.newSavedPassword = "";
                            } else {
                                controller.editingProfileUuid = savedProfileDelegate.uuid;
                                controller.newSavedPassword = "";
                                savedProfileDelegate.showEditPassword = false;
                                savedPasswordFocusTimer.restart();
                            }
                        } else {
                            controller.openConnectionEditor();
                        }
                    }
                }
            }

            // Forget button
            Rectangle {
                implicitWidth: 32
                implicitHeight: 32
                radius: Chrome.radiusSm
                color: delHover.hovered ? Chrome.attentionTint : Theme.bgTertiary
                border.width: Chrome.borderWidth
                border.color: delHover.hovered ? Chrome.attention : Chrome.borderColor

                SvgIcon {
                    anchors.centerIn: parent
                    icon: "trash"
                    iconColor: delHover.hovered ? Chrome.attention : Theme.muted
                    iconSize: 14
                    flat: true
                }

                HoverHandler {
                    id: delHover
                    cursorShape: Qt.PointingHandCursor
                }

                TapHandler {
                    onTapped: controller.askForgetProfile(
                        savedProfileDelegate.profileData.ssid,
                        savedProfileDelegate.uuid
                    )
                }
            }
        }

        // Revealed password + one-click copy
        ColumnLayout {
            visible: savedProfileDelegate.isShowingPassword
            Layout.fillWidth: true
            spacing: Constants.sizeXs

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                VeyraTextField {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    text: controller.shownSavedPassword
                    readOnly: true
                    selectByMouse: true
                    echoMode: TextInput.Normal
                }

                Rectangle {
                    implicitWidth: copyBtnRow.implicitWidth + Constants.sizeSm * 2 + 4
                    implicitHeight: 38
                    radius: Chrome.radiusSm
                    color: savedProfileDelegate.isCopied ? Chrome.accentTint : Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: savedProfileDelegate.isCopied ? Theme.accent : Chrome.borderColor

                    RowLayout {
                        id: copyBtnRow
                        anchors.centerIn: parent
                        spacing: 5
                        SvgIcon {
                            icon: savedProfileDelegate.isCopied ? "check" : "clipboard"
                            iconSize: 14
                            flat: true
                            iconColor: savedProfileDelegate.isCopied ? Theme.accent : Theme.fg
                        }
                        ThemedText {
                            text: savedProfileDelegate.isCopied ? "Copied" : "Copy"
                            customSize: Constants.sizeXs + 1
                            font.bold: savedProfileDelegate.isCopied
                            color: savedProfileDelegate.isCopied ? Theme.accent : Theme.fg
                        }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    TapHandler {
                        onTapped: controller.copySecretText(controller.shownSavedPassword, savedProfileDelegate.uuid)
                    }
                }
            }
        }

        // Edit password form
        ColumnLayout {
            visible: savedProfileDelegate.isEditingPassword
            Layout.fillWidth: true
            spacing: Constants.sizeSm

            ThemedText {
                text: "New Wi-Fi password"
                color: Theme.muted
                customSize: Constants.sizeXs + 1
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                VeyraTextField {
                    id: savedPasswordField
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    echoMode: savedProfileDelegate.showEditPassword
                        ? TextInput.Normal : TextInput.Password
                    placeholderText: "New password"
                    enabled: !controller.savedPasswordBusy

                    onTextChanged: {
                        if (savedProfileDelegate.isEditingPassword)
                            controller.newSavedPassword = text;
                    }

                    onAccepted: controller.saveSavedPassword(savedProfileDelegate.uuid)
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
                        icon: savedProfileDelegate.showEditPassword ? "eye-off" : "eye"
                        iconSize: 16
                        flat: true
                        iconColor: savedProfileDelegate.showEditPassword ? Theme.accent : Theme.muted
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    TapHandler {
                        onTapped: savedProfileDelegate.showEditPassword = !savedProfileDelegate.showEditPassword
                    }
                }
            }

            Connections {
                target: controller

                function onEditingProfileUuidChanged() {
                    savedPasswordField.text = "";
                    if (savedProfileDelegate.isEditingPassword) {
                        savedProfileDelegate.showEditPassword = false;
                        savedPasswordFocusTimer.restart();
                    } else {
                        savedPasswordFocusTimer.stop();
                    }
                }
            }

            Timer {
                id: savedPasswordFocusTimer
                interval: 150
                repeat: false

                onTriggered: {
                    if (savedProfileDelegate.isEditingPassword)
                        savedPasswordField.forceActiveFocus();
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs
                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: cancelSavedLabel.implicitWidth + Constants.sizeMd * 2
                    implicitHeight: 32
                    radius: Chrome.radiusSm
                    color: Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor

                    ThemedText {
                        id: cancelSavedLabel
                        anchors.centerIn: parent
                        text: "Cancel"
                        color: Theme.fg
                        customSize: Constants.sizeXs + 1
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    TapHandler {
                        onTapped: {
                            controller.editingProfileUuid = "";
                            controller.newSavedPassword = "";
                        }
                    }
                }

                Rectangle {
                    implicitWidth: saveSavedRow.implicitWidth + Constants.sizeMd * 2
                    implicitHeight: 32
                    radius: Chrome.radiusSm
                    color: Theme.accent
                    opacity: controller.newSavedPassword !== "" && !controller.savedPasswordBusy ? 1 : 0.5

                    RowLayout {
                        id: saveSavedRow
                        anchors.centerIn: parent
                        spacing: 5
                        SvgIcon { icon: "save"; iconSize: 13; flat: true; iconColor: Theme.bg }
                        ThemedText {
                            text: controller.savedPasswordBusy ? "Saving…" : "Save"
                            color: Theme.bg
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                        }
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                    TapHandler {
                        enabled: controller.newSavedPassword !== "" && !controller.savedPasswordBusy
                        onTapped: controller.saveSavedPassword(savedProfileDelegate.uuid)
                    }
                }
            }
        }
    }
}
