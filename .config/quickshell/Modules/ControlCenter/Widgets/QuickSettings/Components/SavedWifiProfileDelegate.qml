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
    property int expandedSpan: 1

    readonly property string uuid: String(profileData.profile_uuid || "")
    readonly property bool isShowingPassword: controller.shownSavedPasswordUuid === uuid
    readonly property bool isLoadingPassword: controller.loadingSavedPasswordUuid === uuid
    readonly property bool isEditingPassword: controller.editingProfileUuid === uuid
    readonly property bool isCopied: controller.copiedProfileUuid === uuid

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    Layout.preferredWidth: 1
    Layout.alignment: Qt.AlignTop
    Layout.columnSpan: (isShowingPassword || isEditingPassword) ? expandedSpan : 1
    cardRadius: Tokens.radiusMd
    contentPadding: 10
    backgroundColor: Tokens.surface1
    borderColor: isEditingPassword || isShowingPassword ? Tokens.outlineActive : Tokens.outlineSubtle

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Constants.sizeXs

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 30
                Layout.preferredHeight: 30
                radius: Tokens.radiusSm
                color: Tokens.surface2
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle

                SvgIcon {
                    anchors.centerIn: parent
                    icon: savedProfileDelegate.profileData.has_password ? "pixel-lock" : "pixel-wifi"
                    crisp: true
                    iconSize: 15
                    flat: true
                    iconColor: Tokens.accent
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: 1

                ThemedText {
                    text: savedProfileDelegate.profileData.ssid || ""
                    color: Tokens.textPrimary
                    customSize: Constants.sizeSm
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
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }

        // Compact bottom action strip
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Item { Layout.fillWidth: true }

            // Reveal password icon button
            Item {
                visible: Boolean(savedProfileDelegate.profileData.can_change_password)
                    && Boolean(savedProfileDelegate.profileData.has_password)
                implicitWidth: 28
                implicitHeight: 28

                HoverHandler { id: revHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: revTap
                    enabled: controller.loadingSavedPasswordUuid === ""
                        || savedProfileDelegate.isLoadingPassword
                    onTapped: controller.toggleSavedPassword(savedProfileDelegate.profileData)
                }

                Rectangle {
                    x: 0; y: 2
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0; y: revTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: savedProfileDelegate.isShowingPassword || revHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: savedProfileDelegate.isShowingPassword || revHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: savedProfileDelegate.isLoadingPassword
                            ? "pixel-refresh"
                            : (savedProfileDelegate.isShowingPassword ? "pixel-eye-off" : "pixel-eye")
                        crisp: true
                        iconSize: 14
                        flat: true
                        iconColor: savedProfileDelegate.isShowingPassword || revHover.hovered ? Tokens.accent : Tokens.textPrimary
                    }
                }
            }

            // Edit password / Settings pill
            Item {
                implicitWidth: savedEditLabel.implicitWidth + Constants.sizeSm * 2
                implicitHeight: 28

                HoverHandler { id: editHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: editTap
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

                Rectangle {
                    x: 0; y: 2
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0; y: editTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: savedProfileDelegate.isEditingPassword ? Tokens.surfaceAccentStrong : (editHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2)
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                    ThemedText {
                        id: savedEditLabel
                        anchors.centerIn: parent
                        text: savedProfileDelegate.profileData.can_change_password ? "Edit" : "Settings"
                        color: Tokens.accent
                        customSize: Constants.sizeXs + 1
                        font.bold: true
                    }
                }
            }

            // Forget button
            Item {
                implicitWidth: 28
                implicitHeight: 28

                HoverHandler { id: delHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    id: delTap
                    onTapped: controller.askForgetProfile(
                        savedProfileDelegate.profileData.ssid,
                        savedProfileDelegate.uuid
                    )
                }

                Rectangle {
                    x: 0; y: 2
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    x: 0; y: delTap.pressed ? Tokens.pressShiftY : 0
                    width: parent.width; height: Math.max(0, parent.height - 2)
                    radius: Tokens.radiusSm
                    color: delHover.hovered ? Tokens.dangerTint : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: delHover.hovered ? Tokens.danger : Tokens.outlineSubtle

                    Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "pixel-trash"
                        crisp: true
                        iconColor: delHover.hovered ? Tokens.danger : Tokens.textMuted
                        iconSize: 13
                        flat: true
                    }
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

                Item {
                    implicitWidth: copyBtnRow.implicitWidth + Constants.sizeSm * 2 + 4
                    implicitHeight: 40

                    HoverHandler { id: copyRowHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        id: copyRowTap
                        onTapped: controller.copySecretText(controller.shownSavedPassword, savedProfileDelegate.uuid)
                    }

                    Rectangle {
                        x: 0; y: 2
                        width: parent.width; height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0; y: copyRowTap.pressed ? Tokens.pressShiftY : 0
                        width: parent.width; height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: savedProfileDelegate.isCopied || copyRowHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: savedProfileDelegate.isCopied || copyRowHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                        RowLayout {
                            id: copyBtnRow
                            anchors.centerIn: parent
                            spacing: 5
                            SvgIcon {
                                icon: savedProfileDelegate.isCopied ? "pixel-check" : "pixel-copy"
                                iconSize: 14
                                flat: true
                                iconColor: savedProfileDelegate.isCopied || copyRowHover.hovered ? Tokens.accent : Tokens.textPrimary
                            }
                            ThemedText {
                                text: savedProfileDelegate.isCopied ? "Copied" : "Copy"
                                customSize: Constants.sizeXs + 1
                                font.bold: true
                                color: savedProfileDelegate.isCopied || copyRowHover.hovered ? Tokens.accent : Tokens.textPrimary
                            }
                        }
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
                color: Tokens.textMuted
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

                Item {
                    implicitWidth: 38
                    implicitHeight: 40

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { id: showEditTap; onTapped: savedProfileDelegate.showEditPassword = !savedProfileDelegate.showEditPassword }

                    Rectangle {
                        x: 0; y: 2
                        width: parent.width; height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0; y: showEditTap.pressed ? Tokens.pressShiftY : 0
                        width: parent.width; height: Math.max(0, parent.height - 2)
                        radius: Tokens.radiusSm
                        color: savedProfileDelegate.showEditPassword ? Tokens.surfaceAccentWarm : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: savedProfileDelegate.showEditPassword ? Tokens.outlineActive : Tokens.outlineSubtle

                        Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: savedProfileDelegate.showEditPassword ? "pixel-eye-off" : "pixel-eye"
                            iconSize: 16
                            flat: true
                            iconColor: savedProfileDelegate.showEditPassword ? Tokens.accent : Tokens.textMuted
                        }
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

                VeyraButton {
                    text: "Cancel"
                    variant: "secondary"
                    onClicked: {
                        controller.editingProfileUuid = "";
                        controller.newSavedPassword = "";
                    }
                }

                VeyraButton {
                    text: controller.savedPasswordBusy ? "Saving…" : "Save"
                    variant: "primary"
                    enabled: controller.newSavedPassword !== "" && !controller.savedPasswordBusy
                    onClicked: controller.saveSavedPassword(savedProfileDelegate.uuid)
                }
            }
        }
    }
}
