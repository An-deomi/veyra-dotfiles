import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell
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

    // Precompute derived colors outside ternary bindings (Qt 6.12 workaround).
    readonly property color accentBright: Qt.lighter(Theme.accent, 1.35)
    readonly property color compBright: Qt.lighter(Theme.accentComplementary, 1.35)
    readonly property color cardFill: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Theme.isDark ? 0.78 : 0.88)
    readonly property color cardInnerFill: Qt.rgba(Theme.bgSecondary.r, Theme.bgSecondary.g, Theme.bgSecondary.b, Theme.isDark ? 0.48 : 0.58)
    readonly property color rimSheen: Qt.rgba(1, 1, 1, Theme.isDark ? 0.18 : 0.48)
    readonly property color haloIdle: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
    readonly property color haloFocus: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.28)
    readonly property color haloError: Qt.rgba(Theme.accentComplementary.r, Theme.accentComplementary.g, Theme.accentComplementary.b, 0.40)
    readonly property color inputFillIdle: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.05)
    readonly property color inputFillFocus: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.09)
    readonly property color infoBoxFill: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.045 : 0.04)
    readonly property color pillBorder: Qt.rgba(Theme.accentComplementary.r, Theme.accentComplementary.g, Theme.accentComplementary.b, 0.35)
    readonly property color submitIdleFill: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10)
    readonly property color cancelIdleFill: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.05)
    readonly property color cancelHoverFill: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.11)
    readonly property color scrimColor: Qt.rgba(0, 0, 0, Theme.isDark ? 0.44 : 0.26)
    readonly property color sparkleColor: Qt.rgba(accentBright.r, accentBright.g, accentBright.b, Theme.isDark ? 0.52 : 0.42)
    readonly property color sparkleAltColor: Qt.rgba(compBright.r, compBright.g, compBright.b, Theme.isDark ? 0.50 : 0.40)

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
        if (!agent.isActive)
            return
        if (typeof dialog.requestActivate === "function")
            dialog.requestActivate()
        modalFocus.forceActiveFocus()
        if (root.responseReady && !root.submitting)
            password.forceActiveFocus()
    }

    function submitResponse() {
        if (!flow || !flow.isResponseRequired || submitting)
            return
        const value = password.text
        if (value.length === 0) {
            focusInput()
            return
        }
        password.text = ""
        revealPw = false
        authFailed = false
        submitting = true
        flow.submit(value)
    }

    function cancelRequest() {
        focusTimer.stop()
        if (flow)
            flow.cancelAuthenticationRequest()
        password.text = ""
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
            password.text = ""
            Qt.callLater(root.focusInput)
        }

        onIsActiveChanged: {
            if (isActive) {
                if (!AppState.polkitAuthActive) {
                    root._ownedPolkitLock = true
                    AppState.polkitAuthActive = true
                }
                root.revealPw = false
                root.authFailed = false
                root.submitting = false
                password.text = ""
                if (HyprlandService.enableAnimations) {
                    entryAnim.restart()
                } else {
                    entryAnim.stop()
                    cardWrapper.opacity = 1
                    cardWrapper.scale = 1
                }
                Qt.callLater(root.focusInput)
                focusTimer.restart()
            } else {
                focusTimer.stop()
                entryAnim.stop()
                shakeAnim.stop()
                root.revealPw = false
                root.authFailed = false
                root.submitting = false
                password.text = ""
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
        running: agent.isActive && root.responseReady && !root.submitting && !password.activeFocus
        repeat: true
        onTriggered: root.focusInput()
    }

    PanelWindow {
        id: dialog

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

            // Delicate floating ambient sparkles around the card (only animated while active)
            Repeater {
                model: [
                    { "glyph": "✦", "dx": -56, "dy": 0.14, "sz": 16, "alt": false, "dur": 2100 },
                    { "glyph": "✿", "dx": 34,  "dy": 0.08, "sz": 14, "alt": true,  "dur": 2600 },
                    { "glyph": "✦", "dx": 66,  "dy": 0.44, "sz": 11, "alt": false, "dur": 1900 },
                    { "glyph": "★", "dx": -74, "dy": 0.56, "sz": 12, "alt": true,  "dur": 2400 },
                    { "glyph": "✿", "dx": -42, "dy": 0.88, "sz": 13, "alt": true,  "dur": 2500 },
                    { "glyph": "✦", "dx": 44,  "dy": 0.84, "sz": 15, "alt": false, "dur": 2200 }
                ]

                ThemedText {
                    required property var modelData

                    x: modelData.dx < 0
                        ? cardWrapper.x + modelData.dx
                        : cardWrapper.x + cardWrapper.width + modelData.dx
                    y: cardWrapper.y + modelData.dy * cardWrapper.height
                    text: modelData.glyph
                    customSize: modelData.sz
                    color: modelData.alt ? root.sparkleAltColor : root.sparkleColor
                    opacity: 0.45

                    SequentialAnimation on opacity {
                        running: agent.isActive && HyprlandService.enableAnimations
                        loops: Animation.Infinite

                        NumberAnimation {
                            from: 0.25
                            to: 0.72
                            duration: modelData.dur
                            easing.type: Easing.InOutSine
                        }

                        NumberAnimation {
                            from: 0.72
                            to: 0.25
                            duration: modelData.dur
                            easing.type: Easing.InOutSine
                        }
                    }
                }
            }

            Item {
                id: cardWrapper

                anchors.centerIn: parent
                width: Math.min(dialog.width - 48, 412)
                height: cardBg.height + 44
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

                ThemedShadow {
                    anchors.fill: cardBg
                    radius: cardBg.radius
                    active: true
                    opacity: Theme.isDark ? 0.6 : 0.3
                }

                // Soft pastel outer halo matching LockScreen's AuthBox
                Rectangle {
                    anchors.fill: cardBg
                    anchors.margins: -3
                    radius: cardBg.radius + 3
                    color: "transparent"
                    border.width: 3
                    border.color: root.authFailed
                        ? root.haloError
                        : (password.activeFocus ? root.haloFocus : root.haloIdle)
                }

                Rectangle {
                    id: cardBg

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: content.implicitHeight + 70
                    radius: 30
                    color: root.cardFill
                    border.width: 1
                    border.color: root.authFailed
                        ? root.compBright
                        : (password.activeFocus ? root.accentBright : Theme.border)

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: Math.max(0, parent.radius - 1)
                        color: root.cardInnerFill
                    }

                    // Subtle top-rim glass sheen
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: 36
                        anchors.rightMargin: 36
                        anchors.topMargin: 1
                        height: 1
                        color: root.rimSheen
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.focusInput()
                    }

                    Behavior on border.color {
                        ColorAnimation { duration: Constants.animFast }
                    }
                }

                // Floating circular avatar overlapping the top border of the card
                Item {
                    id: avatarHolder

                    property real floatY: 0

                    width: 88
                    height: 88
                    anchors.horizontalCenter: cardBg.horizontalCenter
                    anchors.verticalCenter: cardBg.top
                    z: 10

                    transform: Translate {
                        y: avatarHolder.floatY
                    }

                    SequentialAnimation on floatY {
                        running: agent.isActive && HyprlandService.enableAnimations
                        loops: Animation.Infinite

                        NumberAnimation { from: -2.5; to: 2.5; duration: 2800; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 2.5; to: -2.5; duration: 2800; easing.type: Easing.InOutSine }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: root.accentBright }
                            GradientStop { position: 1.0; color: root.compBright }
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: 82
                        height: 82
                        radius: width / 2
                        color: Theme.opaqueBg
                    }

                    Rectangle {
                        id: avatarInner

                        anchors.centerIn: parent
                        width: 78
                        height: 78
                        radius: width / 2
                        color: Theme.bgAccent
                        clip: true

                        Image {
                            id: faceImage

                            anchors.fill: parent
                            source: "file://" + Quickshell.env("HOME") + "/.face"
                            fillMode: Image.PreserveAspectCrop
                            mipmap: true
                            visible: status === Image.Ready
                            asynchronous: true
                            layer.enabled: true

                            layer.effect: OpacityMask {
                                maskSource: Rectangle {
                                    width: avatarInner.width
                                    height: avatarInner.height
                                    radius: avatarInner.radius
                                }
                            }
                        }

                        ThemedText {
                            anchors.centerIn: parent
                            text: (SystemStats.username && SystemStats.username !== "Loading...")
                                ? SystemStats.username.charAt(0).toUpperCase()
                                : "U"
                            customSize: Constants.size2Xl
                            font.bold: true
                            color: Theme.fg
                            visible: !faceImage.visible
                        }
                    }

                    // Lock badge
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 2
                        anchors.bottomMargin: 2
                        color: Theme.accentComplementary
                        border.width: 2
                        border.color: Theme.opaqueBg

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "lock"
                            iconSize: 12
                            flat: true
                            iconColor: "#ffffff"
                        }
                    }
                }

                ColumnLayout {
                    id: content

                    anchors.left: cardBg.left
                    anchors.right: cardBg.right
                    anchors.bottom: cardBg.bottom
                    anchors.leftMargin: 26
                    anchors.rightMargin: 26
                    anchors.bottomMargin: 22
                    spacing: 12

                    // Centered header + kaomoji status pill
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6

                        ThemedText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: "Authentication Required"
                            customSize: 17
                            font.bold: true
                            color: Theme.fg
                            wrapMode: Text.WordWrap
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            height: 24
                            width: statusPillLbl.implicitWidth + 20
                            radius: 12
                            color: Theme.bgAccentComplementary
                            border.width: 1
                            border.color: root.pillBorder

                            ThemedText {
                                id: statusPillLbl

                                anchors.centerIn: parent
                                text: root.authFailed
                                    ? "oops, try again (╥﹏╥)"
                                    : (root.submitting ? "verifying… ✦" : "admin check ✦  (•ᴗ•)✧")
                                customSize: 11
                                font.weight: Font.Medium
                                color: Theme.fg
                            }
                        }
                    }

                    // Soft rounded action card
                    Rectangle {
                        Layout.fillWidth: true
                        visible: root.actionInfo.summary !== ""
                        implicitHeight: actionCol.implicitHeight + 18
                        radius: 16
                        color: root.infoBoxFill
                        border.width: 1
                        border.color: Chrome.borderColor

                        ColumnLayout {
                            id: actionCol

                            anchors.fill: parent
                            anchors.leftMargin: 14
                            anchors.rightMargin: 14
                            anchors.topMargin: 9
                            anchors.bottomMargin: 9
                            spacing: 4

                            ThemedText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: root.actionInfo.summary
                                customSize: 13
                                color: Theme.fg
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
                                color: Theme.muted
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
                        color: Theme.fg
                        font.weight: Font.DemiBold
                        customSize: 12
                        wrapMode: Text.WordWrap
                    }

                    // Cute springy pill password box
                    Rectangle {
                        id: inputContainer

                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        visible: root.responseReady || root.submitting
                        radius: 24
                        color: password.activeFocus ? root.inputFillFocus : root.inputFillIdle
                        border.width: password.activeFocus ? 1.5 : 1
                        border.color: root.authFailed
                            ? root.compBright
                            : (password.activeFocus ? root.accentBright : Theme.border)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 8
                            spacing: 8

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                TextInput {
                                    id: password

                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    font.family: Constants.fontFamily
                                    font.pixelSize: Math.round(13 * SettingsService.fontScale)
                                    color: Theme.fg
                                    selectionColor: Theme.accent
                                    selectedTextColor: Theme.bg
                                    opacity: root.isMasked ? 0 : 1
                                    echoMode: root.isMasked ? TextInput.Password : TextInput.Normal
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

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    visible: password.text.length === 0 && !root.submitting

                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "✦"
                                        customSize: 11
                                        color: root.accentBright
                                        visible: password.activeFocus
                                        opacity: cursorTimer.cursorVisible ? 1 : 0.25

                                        Behavior on opacity {
                                            NumberAnimation { duration: Constants.animFast }
                                        }
                                    }

                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        verticalAlignment: Text.AlignVCenter
                                        text: "type secret password… ✿"
                                        customSize: 13
                                        color: Theme.muted
                                        opacity: password.activeFocus ? 0.92 : 0.65
                                    }
                                }

                                ThemedText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    verticalAlignment: Text.AlignVCenter
                                    text: "verifying… ✦"
                                    customSize: 12
                                    color: root.accentBright
                                    font.weight: Font.DemiBold
                                    visible: root.submitting
                                }

                                Row {
                                    id: dotsRow

                                    x: implicitWidth > parent.width ? parent.width - implicitWidth : 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 7
                                    visible: root.isMasked && password.text.length > 0 && !root.submitting

                                    Repeater {
                                        model: Math.min(password.text.length, 32)

                                        Rectangle {
                                            required property int index

                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 9
                                            height: 9
                                            radius: 4.5
                                            color: (index % 2 === 0) ? root.accentBright : root.compBright
                                            scale: 1.0

                                            Component.onCompleted: dotPop.start()

                                            NumberAnimation on scale {
                                                id: dotPop

                                                from: 0.2
                                                to: 1.0
                                                duration: Constants.animFast
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                    }

                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "✦"
                                        customSize: 10
                                        color: root.accentBright
                                        visible: password.activeFocus
                                        opacity: cursorTimer.cursorVisible ? 1 : 0.25

                                        Behavior on opacity {
                                            NumberAnimation { duration: Constants.animFast }
                                        }
                                    }
                                }

                                Timer {
                                    id: cursorTimer

                                    property bool cursorVisible: true

                                    interval: 500
                                    running: agent.isActive && password.activeFocus && !root.submitting
                                    repeat: true
                                    onTriggered: cursorVisible = !cursorVisible
                                }
                            }

                            SvgIconButton {
                                visible: root.responseReady && !root.submitting && !(root.flow && root.flow.responseVisible)
                                icon: root.revealPw ? "eye-off" : "eye"
                                iconSize: Constants.sizeMd
                                padding: Constants.size2Xs
                                flat: true
                                iconColor: root.revealPw ? root.accentBright : Theme.muted
                                hoverColor: Theme.accent
                                onClicked: {
                                    root.revealPw = !root.revealPw
                                    root.focusInput()
                                }
                            }

                            Item {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                Layout.alignment: Qt.AlignVCenter

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: "reload"
                                    iconSize: Constants.sizeLg
                                    iconColor: root.accentBright
                                    flat: true
                                    visible: root.submitting

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: Constants.animExpressive * 2
                                        loops: Animation.Infinite
                                        running: root.submitting
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: password.text.length > 0 ? Theme.accent : root.submitIdleFill
                                    scale: submitHover.containsMouse && password.text.length > 0 ? 1.08 : 1.0
                                    visible: !root.submitting

                                    ThemedText {
                                        anchors.centerIn: parent
                                        visible: password.text.length > 0
                                        text: "♥"
                                        customSize: 13
                                        font.bold: true
                                        color: "#ffffff"
                                    }

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        visible: password.text.length === 0
                                        icon: "chevron-right"
                                        iconSize: 15
                                        iconColor: Theme.muted
                                        flat: true
                                    }

                                    MouseArea {
                                        id: submitHover

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.submitResponse()
                                    }

                                    Behavior on scale {
                                        NumberAnimation {
                                            duration: Constants.animFast
                                            easing.type: Easing.OutBack
                                        }
                                    }

                                    Behavior on color {
                                        ColorAnimation { duration: Constants.animFast }
                                    }
                                }
                            }
                        }

                        Behavior on border.color {
                            ColorAnimation { duration: Constants.animFast }
                        }

                        Behavior on border.width {
                            NumberAnimation { duration: Constants.animFast }
                        }

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }

                    // Supplementary message banner
                    Rectangle {
                        Layout.fillWidth: true
                        visible: !!root.flow && root.flow.supplementaryMessage.length > 0
                        implicitHeight: suppRow.implicitHeight + 16
                        radius: 16
                        color: root.flow && root.flow.supplementaryIsError ? Chrome.attentionTint : root.infoBoxFill
                        border.width: 1
                        border.color: root.flow && root.flow.supplementaryIsError ? root.compBright : Chrome.borderColor

                        RowLayout {
                            id: suppRow

                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 8

                            SvgIcon {
                                icon: root.flow && root.flow.supplementaryIsError ? "warning" : "info"
                                iconSize: 16
                                flat: true
                                iconColor: root.flow && root.flow.supplementaryIsError ? root.compBright : Theme.accent
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: root.flow ? root.flow.supplementaryMessage : ""
                                color: root.flow && root.flow.supplementaryIsError ? root.compBright : Theme.fg
                                customSize: 12
                                wrapMode: Text.WordWrap
                            }
                        }
                    }

                    // Compact pill Cancel button + keyboard hint
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            height: 32
                            width: Math.max(108, cancelLbl.implicitWidth + 32)
                            radius: 16
                            color: cancelHover.hovered ? root.cancelHoverFill : root.cancelIdleFill
                            border.width: 1
                            border.color: cancelHover.hovered ? root.compBright : Theme.border

                            ThemedText {
                                id: cancelLbl

                                anchors.centerIn: parent
                                text: "Cancel"
                                customSize: 12
                                font.weight: Font.DemiBold
                                color: cancelHover.hovered ? root.compBright : Theme.muted
                            }

                            HoverHandler {
                                id: cancelHover

                                cursorShape: Qt.PointingHandCursor
                            }

                            TapHandler {
                                onTapped: root.cancelRequest()
                            }

                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
                        }

                        ThemedText {
                            Layout.alignment: Qt.AlignHCenter
                            text: "press enter to confirm ✦ esc to cancel"
                            customSize: 11
                            color: Theme.muted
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
            password.text = ""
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
            password.text = ""
            root.revealPw = false
            if (HyprlandService.enableAnimations)
                shakeAnim.restart()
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
