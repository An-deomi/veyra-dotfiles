import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Services.Polkit
import qs.Core
import qs.Core.Components
import qs.Core.Services

Scope {
    id: root

    property bool revealPw: false
    property bool authFailed: false
    property bool submitting: false
    property bool _ownedPolkitLock: false

    readonly property var flow: agent.flow
    readonly property bool responseReady: !!root.flow && root.flow.isResponseRequired
    readonly property bool isMasked: !(root.flow && root.flow.responseVisible) && !root.revealPw
    readonly property var actionInfo: formatAction(root.flow ? root.flow.message : "")
    readonly property string customInputPrompt: {
        const prompt = root.flow ? String(root.flow.inputPrompt || "").trim() : ""
        if (prompt === "" || /^password:?$/i.test(prompt))
            return ""
        return prompt
    }

    readonly property color scrimColor: Qt.rgba(0, 0, 0, Theme.isDark ? 0.50 : 0.30)

    function formatAction(rawMsg) {
        const msg = String(rawMsg || "").trim()
        if (msg.indexOf("charge_control_end_threshold") !== -1) {
            const pctMatch = msg.match(/echo\s+['"]?(\d+)['"]?/)
            const devMatch = msg.match(/\/([^/\s'"]+\/charge_control_end_threshold)/)
            let summary = "Update battery charge limit"
            if (pctMatch) {
                summary = pctMatch[1] === "100"
                    ? "Disable battery charge limit (100%)"
                    : "Enable " + pctMatch[1] + "% battery charge limit"
            }
            const detail = "root · " + (devMatch ? devMatch[1] : "BAT0/charge_control_end_threshold")
            return { "summary": summary, "detail": detail }
        }
        return { "summary": msg, "detail": "" }
    }

    function focusInput() {
        const dlg = dialogLoader.item
        if (!agent.isActive || !dlg)
            return
        dlg.focusDialogInput()
    }

    function submitResponse() {
        const dlg = dialogLoader.item
        if (!flow || !flow.isResponseRequired || submitting || !dlg)
            return
        const value = dlg.passwordText
        if (value.length === 0) {
            focusInput()
            return
        }
        dlg.resetDialogInput()
        revealPw = false
        authFailed = false
        submitting = true
        SettingsService.playUiSound("ui-tick")
        flow.submit(value)
    }

    function cancelRequest() {
        focusTimer.stop()
        SettingsService.playUiSound("ui-tick")
        if (flow)
            flow.cancelAuthenticationRequest()
        if (dialogLoader.item)
            dialogLoader.item.resetDialogInput()
        revealPw = false
        authFailed = false
        submitting = false
    }

    Component.onDestruction: {
        if (root._ownedPolkitLock) {
            root._ownedPolkitLock = false
            AppState.polkitAuthActive = false
        }
    }

    PolkitAgent {
        id: agent

        onIsRegisteredChanged: console.log("Veyra Polkit registered:", isRegistered)

        onAuthenticationRequestStarted: {
            root.authFailed = false
            root.submitting = false
            root.revealPw = false
            if (dialogLoader.item)
                dialogLoader.item.resetDialogInput()
            Qt.callLater(root.focusInput)
        }

        onIsActiveChanged: {
            const dlg = dialogLoader.item
            if (isActive) {
                if (!AppState.polkitAuthActive) {
                    root._ownedPolkitLock = true
                    AppState.polkitAuthActive = true
                }
                root.revealPw = false
                root.authFailed = false
                root.submitting = false
                if (dlg) {
                    dlg.resetDialogInput()
                    dlg.playEntryAnim()
                }
                Qt.callLater(root.focusInput)
                focusTimer.restart()
            } else {
                focusTimer.stop()
                if (dlg) {
                    dlg.stopAnims()
                    dlg.resetDialogInput()
                }
                root.revealPw = false
                root.authFailed = false
                root.submitting = false
                if (root._ownedPolkitLock) {
                    root._ownedPolkitLock = false
                    AppState.polkitAuthActive = false
                }
            }
        }
    }

    Timer {
        id: focusTimer

        interval: 60
        repeat: false
        onTriggered: root.focusInput()
    }

    Timer {
        id: focusRecoverTimer

        interval: 250
        running: agent.isActive && root.responseReady && !root.submitting && (!dialogLoader.item || !dialogLoader.item.hasPasswordFocus)
        repeat: true
        onTriggered: root.focusInput()
    }

    LazyLoader {
        id: dialogLoader

        active: agent.isActive

        component: Component {
            PanelWindow {
                id: dialog

                property alias passwordText: password.text
                readonly property bool hasPasswordFocus: password.activeFocus

                function focusDialogInput() {
                    if (typeof dialog.requestActivate === "function")
                        dialog.requestActivate()
                    modalFocus.forceActiveFocus()
                    if (root.responseReady && !root.submitting)
                        password.forceActiveFocus()
                }

                function resetDialogInput() {
                    password.text = ""
                    password.revealPassword = false
                }

                function playEntryAnim() {
                    if (HyprlandService.enableAnimations) {
                        entryAnim.restart()
                    } else {
                        entryAnim.stop()
                        cardWrapper.opacity = 1
                        cardWrapper.scale = 1
                    }
                }

                function stopAnims() {
                    entryAnim.stop()
                    shakeAnim.stop()
                }

                function playShakeAnim() {
                    if (HyprlandService.enableAnimations)
                        shakeAnim.restart()
                }

                Component.onCompleted: {
                    dialog.resetDialogInput()
                    dialog.playEntryAnim()
                    Qt.callLater(root.focusInput)
                }

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
        surfaceFormat.opaque: false
        visible: agent.isActive
        focusable: agent.isActive
        color: "transparent"

        WlrLayershell.exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "veyra-polkit"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        FocusScope {
            id: modalFocus

            anchors.fill: parent
            focus: agent.isActive
            Keys.onEscapePressed: root.cancelRequest()

            Rectangle {
                anchors.fill: parent
                color: root.scrimColor

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.cancelRequest()
                }
            }

            Item {
                id: cardWrapper

                anchors.centerIn: parent
                width: Math.min(dialog.width - 48, 420)
                height: cardBg.height + 48
                opacity: 1
                scale: 1

                transform: Translate {
                    id: shakeTranslate
                }

                ParallelAnimation {
                    id: entryAnim

                    NumberAnimation {
                        target: cardWrapper
                        property: "opacity"
                        from: 0.0
                        to: 1.0
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        target: cardWrapper
                        property: "scale"
                        from: 0.94
                        to: 1.0
                        duration: Constants.animNormal
                        easing.type: Easing.OutBack
                    }
                }

                SequentialAnimation {
                    id: shakeAnim

                    NumberAnimation { target: shakeTranslate; property: "x"; from: 0;   to: -14; duration: Constants.animFast / 3 }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: -14; to: 14;  duration: Constants.animFast / 3 }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: 14;  to: -10; duration: Constants.animFast / 3 }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: -10; to: 10;  duration: Constants.animFast / 3 }
                    NumberAnimation { target: shakeTranslate; property: "x"; from: 10;  to: 0;   duration: Constants.animFast / 3 }
                }

                // Hard-offset Neo-Cartoon shadow (zero shader/VRAM overhead)
                Rectangle {
                    x: cardBg.x + 4
                    y: cardBg.y + 4
                    width: cardBg.width
                    height: cardBg.height
                    radius: cardBg.radius
                    color: Tokens.cardShadowColor
                }

                Rectangle {
                    id: cardBg

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    height: content.implicitHeight + 68
                    radius: Tokens.radiusLg
                    color: Tokens.surface0
                    border.width: Tokens.outlineWidth
                    border.color: root.authFailed
                        ? Tokens.danger
                        : (password.activeFocus ? Tokens.outlineActive : Tokens.outlineStrong)

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.focusInput()
                    }

                    Behavior on border.color {
                        ColorAnimation { duration: Constants.animFast }
                    }

                    // 4-corner pixel security brackets
                    Item {
                        anchors.fill: parent
                        z: 5
                        opacity: 0.65

                        Rectangle { x: 6; y: 6; width: 8; height: 2; color: root.authFailed ? Tokens.danger : Tokens.accent }
                        Rectangle { x: 6; y: 6; width: 2; height: 8; color: root.authFailed ? Tokens.danger : Tokens.accent }
                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; y: 6; width: 8; height: 2; color: root.authFailed ? Tokens.danger : Tokens.accent }
                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; y: 6; width: 2; height: 8; color: root.authFailed ? Tokens.danger : Tokens.accent }
                        Rectangle { x: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; width: 8; height: 2; color: root.authFailed ? Tokens.danger : Tokens.accent }
                        Rectangle { x: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; width: 2; height: 8; color: root.authFailed ? Tokens.danger : Tokens.accent }
                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; width: 8; height: 2; color: root.authFailed ? Tokens.danger : Tokens.accent }
                        Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; width: 2; height: 8; color: root.authFailed ? Tokens.danger : Tokens.accent }
                    }
                }

                // Floating avatar overlapping the top border + pixel-art shield badge
                Item {
                    id: avatarHolder

                    width: 84
                    height: 84
                    anchors.horizontalCenter: cardBg.horizontalCenter
                    anchors.verticalCenter: cardBg.top
                    z: 10

                    Rectangle {
                        x: 3
                        y: 3
                        width: 80
                        height: 80
                        radius: 40
                        color: Tokens.cardShadowColor
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 80
                        height: 80
                        radius: 40
                        color: Tokens.surface0
                        border.width: Tokens.outlineWidth
                        border.color: root.authFailed ? Tokens.danger : Tokens.outlineActive
                    }

                    ClippingRectangle {
                        id: avatarInner

                        anchors.centerIn: parent
                        width: 72
                        height: 72
                        radius: width / 2
                        color: Tokens.surface1

                        Image {
                            id: faceImage

                            anchors.fill: parent
                            source: "file://" + Quickshell.env("HOME") + "/.face"
                            sourceSize: Qt.size(144, 144)
                            cache: false
                            fillMode: Image.PreserveAspectCrop
                            mipmap: true
                            visible: status === Image.Ready
                            asynchronous: true
                        }

                        ThemedText {
                            anchors.centerIn: parent
                            text: (SystemStats.username && SystemStats.username !== "Loading...")
                                ? SystemStats.username.charAt(0).toUpperCase()
                                : "U"
                            customSize: Constants.size2Xl
                            font.bold: true
                            color: Tokens.textPrimary
                            visible: !faceImage.visible
                        }
                    }

                    // Pixel-art shield badge
                    Rectangle {
                        width: 28
                        height: 28
                        radius: Tokens.radiusSm
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 0
                        anchors.bottomMargin: 0
                        color: root.authFailed ? Tokens.danger : Tokens.accent
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.surface0

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "pixel-shield"
                            crisp: true
                            iconSize: 15
                            flat: true
                            iconColor: Tokens.surface0
                        }
                    }
                }

                ColumnLayout {
                    id: content

                    anchors.left: cardBg.left
                    anchors.right: cardBg.right
                    anchors.bottom: cardBg.bottom
                    anchors.leftMargin: 24
                    anchors.rightMargin: 24
                    anchors.bottomMargin: 20
                    spacing: 12

                    // Centered title + status pill
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            ThemedText {
                                text: "ACCESS GATE"
                                customSize: 9
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                font.letterSpacing: 1
                                color: Tokens.textMuted
                            }

                            Rectangle {
                                implicitWidth: gateTagLbl.implicitWidth + 8
                                implicitHeight: 15
                                radius: Tokens.radiusXs
                                color: root.authFailed ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                                border.width: 1
                                border.color: root.authFailed ? Tokens.danger : Tokens.outlineActive

                                ThemedText {
                                    id: gateTagLbl

                                    anchors.centerIn: parent
                                    text: root.authFailed ? "DENIED" : (root.submitting ? "VERIFY" : "LOCKED")
                                    customSize: 8
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    color: root.authFailed ? Tokens.danger : Tokens.accent
                                }
                            }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "Authentication Required"
                            customSize: 17
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Tokens.textPrimary
                            wrapMode: Text.WordWrap
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            height: 24
                            width: statusPillLbl.implicitWidth + 22
                            radius: Tokens.radiusPill
                            color: root.authFailed ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                            border.width: Tokens.outlineWidth
                            border.color: root.authFailed ? Tokens.danger : Tokens.outlineActive

                            ThemedText {
                                id: statusPillLbl

                                anchors.centerIn: parent
                                text: root.authFailed
                                    ? "Authentication failed — try again"
                                    : (root.submitting ? "Verifying credentials…" : "Administrator authorization")
                                customSize: 11
                                font.bold: true
                                color: root.authFailed ? Tokens.danger : Tokens.accent
                            }
                        }
                    }

                    // Neo-Cartoon action details plate
                    Rectangle {
                        Layout.fillWidth: true
                        visible: root.actionInfo.summary !== ""
                        implicitHeight: actionCol.implicitHeight + 18
                        radius: Tokens.radiusMd
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineSubtle

                        ColumnLayout {
                            id: actionCol

                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            anchors.topMargin: 9
                            anchors.bottomMargin: 9
                            spacing: 4

                            RowLayout {
                                Layout.alignment: Qt.AlignHCenter
                                spacing: 4

                                SvgIcon {
                                    icon: "pixel-lock"
                                    crisp: true
                                    iconSize: 11
                                    flat: true
                                    iconColor: Tokens.accent
                                }

                                ThemedText {
                                    text: "REQUEST"
                                    customSize: 8
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    font.letterSpacing: 0.8
                                    color: Tokens.textMuted
                                }
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.actionInfo.summary
                                customSize: 13
                                font.weight: Font.DemiBold
                                color: Tokens.textPrimary
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                elide: Text.ElideMiddle
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                visible: root.actionInfo.detail !== ""
                                horizontalAlignment: Text.AlignHCenter
                                text: root.actionInfo.detail
                                customSize: 11
                                color: Tokens.textMuted
                                elide: Text.ElideMiddle
                            }
                        }
                    }

                    // Custom PAM prompt only when non-standard
                    ThemedText {
                        Layout.fillWidth: true
                        visible: root.responseReady && root.customInputPrompt !== ""
                        horizontalAlignment: Text.AlignHCenter
                        text: root.customInputPrompt
                        color: Tokens.textPrimary
                        font.weight: Font.DemiBold
                        customSize: 12
                        wrapMode: Text.WordWrap
                    }

                    // Neo-Cartoon Password Field (VeyraTextField)
                    VeyraTextField {
                        id: password

                        Layout.fillWidth: true
                        visible: root.responseReady || root.submitting
                        isPassword: !(root.flow && root.flow.responseVisible)
                        placeholderText: root.submitting ? "Verifying…" : "Enter password…"
                        enabled: root.responseReady && !root.submitting
                        onTextChanged: {
                            if (text.length > 0 && root.authFailed)
                                root.authFailed = false
                        }
                        onAccepted: root.submitResponse()
                        Keys.onEscapePressed: (event) => {
                            event.accepted = true
                            root.cancelRequest()
                        }
                    }

                    // Supplementary message banner
                    Rectangle {
                        Layout.fillWidth: true
                        visible: !!root.flow && root.flow.supplementaryMessage.length > 0
                        implicitHeight: suppRow.implicitHeight + 16
                        radius: Tokens.radiusMd
                        color: root.flow && root.flow.supplementaryIsError ? Tokens.dangerTint : Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: root.flow && root.flow.supplementaryIsError ? Tokens.danger : Tokens.outlineSubtle

                        RowLayout {
                            id: suppRow

                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            SvgIcon {
                                icon: root.flow && root.flow.supplementaryIsError ? "pixel-warning" : "pixel-info"
                                crisp: true
                                iconSize: 16
                                flat: true
                                iconColor: root.flow && root.flow.supplementaryIsError ? Tokens.danger : Tokens.accent
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: root.flow ? root.flow.supplementaryMessage : ""
                                color: root.flow && root.flow.supplementaryIsError ? Tokens.danger : Tokens.textPrimary
                                customSize: 12
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // Footer Actions (VeyraButton) + Hint
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            VeyraButton {
                                Layout.fillWidth: true
                                text: "Cancel"
                                variant: "secondary"
                                onClicked: root.cancelRequest()
                            }

                            VeyraButton {
                                Layout.fillWidth: true
                                text: root.submitting ? "Verifying…" : "Authenticate"
                                variant: "primary"
                                enabled: root.responseReady && !root.submitting && password.text.length > 0
                                onClicked: root.submitResponse()
                            }
                        }

                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 5

                            KeycapBadge { compact: true; accent: true; text: "Enter"; anchors.verticalCenter: parent.verticalCenter }
                            ThemedText { text: "confirm"; customSize: 11; color: Tokens.textMuted; anchors.verticalCenter: parent.verticalCenter }
                            KeycapBadge { compact: true; text: "Esc"; anchors.verticalCenter: parent.verticalCenter }
                            ThemedText { text: "cancel"; customSize: 11; color: Tokens.textMuted; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
        }
            }
        }
    }

    Connections {
        target: root.flow
        ignoreUnknownSignals: true

        function onIsResponseRequiredChanged() {
            if (dialogLoader.item)
                dialogLoader.item.resetDialogInput()
            root.revealPw = false
            root.submitting = false
            if (root.flow && root.flow.isResponseRequired) {
                Qt.callLater(root.focusInput)
                focusTimer.restart()
            }
        }

        function onAuthenticationFailed() {
            root.submitting = false
            root.authFailed = true
            SettingsService.playUiSound("auth-fail")
            if (dialogLoader.item) {
                dialogLoader.item.resetDialogInput()
                dialogLoader.item.playShakeAnim()
            }
            root.revealPw = false
            Qt.callLater(root.focusInput)
        }

        function onSupplementaryMessageChanged() {
            if (root.flow && root.flow.supplementaryIsError) {
                root.submitting = false
                root.authFailed = true
            }
        }
    }
}
