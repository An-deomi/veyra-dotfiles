import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services

FocusScope {
    id: rootBox

    property Item backgroundItem
    property string typedPassword: ""
    property bool authFailed: false
    property bool authenticating: false
    property bool locked: true
    property bool previewMode: false
    property bool graceActive: false
    readonly property bool compactMode: SettingsService.lockScreenAuthStyle === "compact"
    readonly property bool hasInputFocus: passwordInput.activeFocus
    readonly property color accentBright: Qt.lighter(Theme.accent, 1.35)
    readonly property color compBright: Qt.lighter(Theme.accentComplementary, 1.35)

    function greetingText() {
        let h = SystemInfoService.currentTime.getHours();
        if (h >= 5 && h < 12)
            return "good morning ✿  (^◡^)";
        if (h >= 12 && h < 18)
            return "welcome back ✦  (•ᴗ•)✧";
        if (h >= 18 && h < 22)
            return "cozy evening ☾  (˘◡˘)";
        return "late night vibes ★  (˘ ³˘)♥";
    }

    signal passwordChanged(string text)
    signal submitPassword(string pwd)
    signal clearRequested()
    signal graceActivity()

    function forceFocus() {
        if (!rootBox.locked || rootBox.previewMode)
            return;
        if (Window.window && typeof Window.window.requestActivate === "function")
            Window.window.requestActivate();
        rootBox.forceActiveFocus();
        passwordInput.forceActiveFocus();
    }

    focus: true
    Component.onCompleted: {
        Qt.callLater(rootBox.forceFocus);
    }
    onLockedChanged: {
        if (locked) {
            Qt.callLater(rootBox.forceFocus);
            focusEnsureTimer.restart();
        } else {
            focusEnsureTimer.stop();
            focusRecoverTimer.stop();
        }
    }
    onAuthFailedChanged: {
        if (authFailed) {
            SettingsService.playUiSound("auth-fail");
            lockShiero.nextFailLine();
            passwordInput.text = "";
            Qt.callLater(rootBox.forceFocus);
        }
    }
    implicitWidth: rootBox.compactMode ? 356 : 392
    implicitHeight: cardBg.height + (rootBox.compactMode ? 12 : 49)
    width: implicitWidth
    height: implicitHeight
    states: [
        State {
            name: "error"
            when: rootBox.authFailed
        },
        State {
            name: "default"
            when: !rootBox.authFailed
        }
    ]
    transitions: [
        Transition {
            to: "error"

            SequentialAnimation {
                NumberAnimation {
                    target: shakeTranslate
                    property: "x"
                    from: 0
                    to: -14
                    duration: Constants.animFast / 3
                }

                NumberAnimation {
                    target: shakeTranslate
                    property: "x"
                    from: -14
                    to: 14
                    duration: Constants.animFast / 3
                }

                NumberAnimation {
                    target: shakeTranslate
                    property: "x"
                    from: 14
                    to: -10
                    duration: Constants.animFast / 3
                }

                NumberAnimation {
                    target: shakeTranslate
                    property: "x"
                    from: -10
                    to: 10
                    duration: Constants.animFast / 3
                }

                NumberAnimation {
                    target: shakeTranslate
                    property: "x"
                    from: 10
                    to: 0
                    duration: Constants.animFast / 3
                }

            }

        }
    ]

    Timer {
        id: focusEnsureTimer

        interval: 60
        running: rootBox.locked && !rootBox.previewMode
        repeat: false
        onTriggered: {
            rootBox.forceFocus();
        }
    }

    // Re-acquire keyboard focus automatically after suspend/resume, DPMS wake,
    // USB keyboard re-enumeration, or zero-duration Game Mode transitions.
    // Stops immediately once passwordInput has activeFocus (zero idle overhead).
    Timer {
        id: focusRecoverTimer

        interval: 250
        running: rootBox.locked && !rootBox.previewMode && !passwordInput.activeFocus
        repeat: true
        onTriggered: {
            rootBox.forceFocus();
        }
    }

    Connections {
        target: rootBox.Window.window
        ignoreUnknownSignals: true
        function onActiveChanged() {
            if (rootBox.locked && !rootBox.previewMode)
                Qt.callLater(rootBox.forceFocus);
        }
        function onVisibleChanged() {
            if (rootBox.locked && !rootBox.previewMode)
                Qt.callLater(rootBox.forceFocus);
        }
    }

    // Solid Neo-Cartoon hard-offset shadow (zero shader overhead)
    Rectangle {
        x: cardBg.x
        y: cardBg.y + Tokens.cardShadowOffset + 1
        width: cardBg.width
        height: cardBg.height
        radius: cardBg.radius
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: cardBg

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 5
        height: contentLayout.implicitHeight + (rootBox.compactMode ? 28 : 70)
        radius: SettingsService.lockScreenAuthRadius >= 0 ? SettingsService.lockScreenAuthRadius : (rootBox.compactMode ? Tokens.radiusLg : Tokens.radiusXl)
        color: Tokens.surface0
        opacity: SettingsService.lockScreenAuthOpacity
        border.color: rootBox.authFailed ? Tokens.danger : (passwordInput.activeFocus ? Tokens.outlineActive : Tokens.outlineStrong)
        border.width: Tokens.outlineWidth

        Behavior on border.color {
            ColorAnimation {
                duration: Constants.animFast
            }

        }

    }

    // Floating circular avatar overlapping the top border of the card
    Item {
        id: avatarHolder
        visible: !rootBox.compactMode

        property real floatY: 0

        width: 88
        height: 91
        anchors.horizontalCenter: cardBg.horizontalCenter
        anchors.verticalCenter: cardBg.top
        z: 10
        transform: Translate {
            y: avatarHolder.floatY
        }

        SequentialAnimation on floatY {
            running: rootBox.locked && HyprlandService.enableAnimations
            loops: Animation.Infinite

            NumberAnimation {
                from: -2.5
                to: 2.5
                duration: 2800
                easing.type: Easing.InOutSine
            }

            NumberAnimation {
                from: 2.5
                to: -2.5
                duration: 2800
                easing.type: Easing.InOutSine
            }
        }

        // Hard-offset avatar shadow
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 2
            width: 84
            height: 84
            radius: 42
            color: Tokens.hardShadowColor
        }

        // Chunky Neo-Cartoon avatar frame
        Rectangle {
            anchors.centerIn: parent
            width: 84
            height: 84
            radius: 42
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: rootBox.authFailed ? Tokens.danger : Tokens.outlineActive
        }

        ClippingRectangle {
            id: avatarInner

            anchors.centerIn: parent
            width: 76
            height: 76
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
                text: (SystemStats.username ? SystemStats.username.charAt(0).toUpperCase() : "U")
                customSize: Constants.size2Xl
                font.bold: true
                color: Tokens.textPrimary
                visible: !faceImage.visible
            }

        }

        // Crisp pixel-art sparkle badge
        Rectangle {
            width: 26
            height: 26
            radius: Tokens.radiusSm
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 2
            anchors.bottomMargin: 4
            color: rootBox.authFailed ? Tokens.danger : Tokens.accent
            border.width: Tokens.outlineWidth
            border.color: Tokens.surface0

            SvgIcon {
                anchors.centerIn: parent
                icon: "pixel-sparkles"
                iconSize: 14
                flat: true
                iconColor: Tokens.surface0
            }
        }
    }

    // Perched 2x integer-scaled LockScreen Pixel Shiero on the top-right edge of cardBg
    Item {
        id: lockShiero

        property int _animStep: 0
        property bool _blinking: false
        property int _failLineIdx: -1
        readonly property var failLines: ["Wrong rune.", "Nice try.", "Shields up.", "Nope. Try again."]
        readonly property bool isAwake: rootBox.authenticating || rootBox.typedPassword.length > 0
        readonly property int currentFrame: {
            if (rootBox.authFailed)
                return 6 + (_animStep % 2);
            if (isAwake)
                return _blinking ? 1 : 0;
            return 2 + (_animStep % 2);
        }

        function nextFailLine() {
            _failLineIdx = (_failLineIdx + 1) % failLines.length;
        }

        visible: SettingsService.pixelShieroEnabled && SettingsService.lockScreenShowMascot && !rootBox.compactMode
        width: 48
        height: 48
        anchors.right: cardBg.right
        anchors.rightMargin: 24
        anchors.bottom: cardBg.top
        anchors.bottomMargin: -6
        z: 12

        Timer {
            id: lockShieroAnimTimer

            interval: rootBox.authFailed ? 260 : 1800
            repeat: true
            running: rootBox.locked && lockShiero.visible && !lockShiero.isAwake
            onTriggered: lockShiero._animStep = (lockShiero._animStep + 1) % 2
        }

        Timer {
            id: lockShieroBlinkTimer

            interval: 3200
            repeat: true
            running: rootBox.locked && lockShiero.visible && lockShiero.isAwake && !rootBox.authFailed
            onTriggered: {
                lockShiero._blinking = true;
                lockShieroBlinkReset.restart();
            }
        }

        Timer {
            id: lockShieroBlinkReset

            interval: 180
            repeat: false
            onTriggered: lockShiero._blinking = false
        }

        Item {
            width: 48
            height: 48
            clip: true

            Image {
                source: "file://" + Quickshell.shellDir + "/assets/pixel/" + (SettingsService.companionType === "kuro" ? "kuro.png" : "shiero.png")
                width: 768
                height: 48
                x: -lockShiero.currentFrame * 48
                y: 0
                smooth: false
                mipmap: false
                cache: false
                asynchronous: false
            }
        }

        // Crisp deadpan speech bubble on auth failure
        Item {
            visible: rootBox.authFailed
            width: failBubbleText.implicitWidth + 18
            height: 26
            anchors.bottom: parent.top
            anchors.bottomMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter

            Rectangle {
                x: 3
                y: 3
                width: parent.width
                height: parent.height
                radius: 0
                color: Tokens.hardShadowColor
            }

            Rectangle {
                anchors.fill: parent
                radius: 0
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Tokens.danger

                ThemedText {
                    id: failBubbleText

                    anchors.centerIn: parent
                    text: lockShiero.failLines[lockShiero._failLineIdx >= 0 ? lockShiero._failLineIdx : 0]
                    customSize: 11
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Tokens.danger
                }
            }
        }
    }

    // Hidden native text field for keyboard capture
    TextField {
        id: passwordInput

        anchors.fill: cardBg
        opacity: 0
        focus: true
        echoMode: TextInput.Password
        onTextChanged: {
            if (rootBox.locked && !rootBox.authenticating)
                rootBox.passwordChanged(text);

        }
        onAccepted: {
            if (text.length > 0)
                rootBox.submitPassword(text);

        }
        Keys.onEscapePressed: {
            passwordInput.text = "";
            rootBox.clearRequested();
        }
        Keys.onPressed: function(event) {
            if (rootBox.locked && !rootBox.previewMode && rootBox.graceActive) {
                rootBox.graceActivity();
                event.accepted = true;
                return;
            }
            if (!rootBox.locked || rootBox.authenticating || event.text !== "")
                return;
            const blockedMods = Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier;
            if ((event.modifiers & blockedMods) !== 0)
                return;

            let kpChar = "";
            if ((event.modifiers & Qt.KeypadModifier) !== 0) {
                switch (event.key) {
                case Qt.Key_Insert: kpChar = "0"; break;
                case Qt.Key_End: kpChar = "1"; break;
                case Qt.Key_Down: kpChar = "2"; break;
                case Qt.Key_PageDown: kpChar = "3"; break;
                case Qt.Key_Left: kpChar = "4"; break;
                case Qt.Key_Clear: kpChar = "5"; break;
                case Qt.Key_Right: kpChar = "6"; break;
                case Qt.Key_Home: kpChar = "7"; break;
                case Qt.Key_Up: kpChar = "8"; break;
                case Qt.Key_PageUp: kpChar = "9"; break;
                case Qt.Key_Delete: kpChar = "."; break;
                default: break;
                }
            }
            if (kpChar === "") {
                // Fallback using XKB evdev keypad scan codes when Qt6 Wayland omits KeypadModifier.
                switch (event.nativeScanCode) {
                case 90: kpChar = "0"; break;
                case 87: kpChar = "1"; break;
                case 88: kpChar = "2"; break;
                case 89: kpChar = "3"; break;
                case 83: kpChar = "4"; break;
                case 84: kpChar = "5"; break;
                case 85: kpChar = "6"; break;
                case 79: kpChar = "7"; break;
                case 80: kpChar = "8"; break;
                case 81: kpChar = "9"; break;
                case 91: kpChar = "."; break;
                default: break;
                }
            }
            if (kpChar === "")
                return;

            if (passwordInput.selectionStart !== passwordInput.selectionEnd) {
                const start = Math.min(passwordInput.selectionStart, passwordInput.selectionEnd);
                const end = Math.max(passwordInput.selectionStart, passwordInput.selectionEnd);
                passwordInput.remove(start, end);
            }
            passwordInput.insert(passwordInput.cursorPosition, kpChar);
            event.accepted = true;
        }
        onActiveFocusChanged: {
            if (rootBox.locked && !rootBox.previewMode && !activeFocus)
                Qt.callLater(rootBox.forceFocus);
        }
    }

    // Click-to-focus (and click-to-clear when already focused with typed text).
    // Sits above the invisible password field so clicks reach the submit button
    // and never drop focus.
    MouseArea {
        anchors.fill: cardBg
        onClicked: {
            if (passwordInput.activeFocus && passwordInput.text.length > 0) {
                passwordInput.text = "";
                rootBox.clearRequested();
            }
            rootBox.forceFocus();
        }
    }

    ColumnLayout {
        id: contentLayout

        anchors.left: cardBg.left
        anchors.right: cardBg.right
        anchors.bottom: cardBg.bottom
        anchors.leftMargin: 26
        anchors.rightMargin: 26
        anchors.bottomMargin: rootBox.compactMode ? 14 : 22
        spacing: rootBox.compactMode ? 8 : 12

        // Centered User Name + Neo-Cartoon Greeting Pill
        ColumnLayout {
            visible: !rootBox.compactMode
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            ThemedText {
                Layout.alignment: Qt.AlignHCenter
                text: SystemStats.username || "User"
                customSize: 18
                font.bold: true
                color: Tokens.textPrimary
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                height: 26
                width: greetingLbl.implicitWidth + 22
                radius: Tokens.radiusPill
                color: Tokens.surfaceAccentWarm
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive

                ThemedText {
                    id: greetingLbl

                    anchors.centerIn: parent
                    text: rootBox.greetingText()
                    customSize: 11
                    font.weight: Font.Bold
                    color: Tokens.accent
                }
            }
        }

        // Neo-Cartoon Pill Password Input Box
        Rectangle {
            id: inputContainer

            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.preferredHeight: 50
            radius: Tokens.radiusPill
            color: Tokens.surface1
            border.color: rootBox.authFailed ? Tokens.danger : (passwordInput.activeFocus ? Tokens.outlineActive : Tokens.outlineSubtle)
            border.width: Tokens.outlineWidth

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 8
                spacing: 10

                // Password placeholder, cursor, or dots
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        visible: passwordInput.text.length === 0 && !rootBox.authenticating

                        ThemedText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "✦"
                            customSize: 11
                            color: rootBox.accentBright
                            visible: passwordInput.activeFocus
                            opacity: cursorTimer.cursorVisible ? 1 : 0.25

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Constants.animFast
                                }

                            }

                        }

                        ThemedText {
                            anchors.verticalCenter: parent.verticalCenter
                            verticalAlignment: Text.AlignVCenter
                            text: "type secret password… ✿"
                            customSize: 13
                            color: Theme.muted
                            opacity: passwordInput.activeFocus ? 0.92 : 0.65
                        }

                    }

                    ThemedText {
                        anchors.verticalCenter: parent.verticalCenter
                        verticalAlignment: Text.AlignVCenter
                        text: "unlocking… ✦"
                        customSize: 12
                        color: rootBox.accentBright
                        font.weight: Font.DemiBold
                        visible: rootBox.authenticating
                    }

                    Row {
                        id: dotsRow

                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7
                        visible: passwordInput.text.length > 0 && !rootBox.authenticating

                        Repeater {
                            model: Math.min(passwordInput.text.length, 24)

                            Rectangle {
                                required property int index

                                anchors.verticalCenter: parent.verticalCenter
                                width: 9
                                height: 9
                                radius: Tokens.pixelMode ? 0 : 4.5
                                color: (index % 2 === 0) ? rootBox.accentBright : rootBox.compBright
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
                            color: rootBox.accentBright
                            visible: passwordInput.activeFocus
                            opacity: cursorTimer.cursorVisible ? 1 : 0.25

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Constants.animFast
                                }

                            }

                        }

                    }

                    Timer {
                        id: cursorTimer

                        property bool cursorVisible: true

                        interval: 500
                        running: passwordInput.activeFocus
                        repeat: true
                        onTriggered: cursorVisible = !cursorVisible
                    }

                }

                // Action button (submit ♥ / arrow or spinner)
                Item {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignVCenter

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "pixel-refresh"
                        iconSize: Constants.sizeLg
                        iconColor: Tokens.accent
                        flat: true
                        visible: rootBox.authenticating

                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: Constants.animExpressive * 2
                            loops: Animation.Infinite
                            running: rootBox.authenticating
                        }

                    }

                    Item {
                        anchors.fill: parent
                        visible: !rootBox.authenticating

                        MouseArea {
                            id: submitHover

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (passwordInput.text.length > 0)
                                    rootBox.submitPassword(passwordInput.text);
                                else
                                    rootBox.forceFocus();
                            }
                        }

                        Rectangle {
                            x: 0
                            y: 2
                            width: 34
                            height: 34
                            radius: Tokens.pixelMode ? 0 : 17
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: submitHover.pressed ? Tokens.pressShiftY : 0
                            width: 34
                            height: 34
                            radius: Tokens.pixelMode ? 0 : 17
                            color: passwordInput.text.length > 0 ? Tokens.accent : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: passwordInput.text.length > 0 ? Tokens.outlineContrast : Tokens.outlineSubtle

                            Behavior on y {
                                NumberAnimation {
                                    duration: Tokens.pressDuration
                                    easing.type: Easing.OutCubic
                                }
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: Constants.animFast
                                }
                            }

                            ThemedText {
                                anchors.centerIn: parent
                                visible: passwordInput.text.length > 0
                                text: "♥"
                                customSize: 13
                                font.bold: true
                                color: Tokens.surface0
                            }

                            SvgIcon {
                                anchors.centerIn: parent
                                visible: passwordInput.text.length === 0
                                icon: "pixel-chevron-right"
                                iconSize: 15
                                iconColor: Tokens.textMuted
                                flat: true
                            }
                        }
                    }

                }

            }

            Behavior on border.color {
                ColorAnimation {
                    duration: Constants.animFast
                }

            }

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }

            }

        }

        // Cute status text / hint
        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: (rootBox.authFailed || rootBox.authenticating) ? statusHintLbl.implicitWidth : idleHintRow.implicitWidth
            implicitHeight: 22

            ThemedText {
                id: statusHintLbl

                visible: rootBox.authFailed || rootBox.authenticating
                anchors.centerIn: parent
                text: rootBox.authFailed ? "oops, wrong password (╥﹏╥)" : "unlocking… ✦"
                customSize: 11
                color: rootBox.authFailed ? Tokens.danger : Tokens.textMuted
                font.bold: rootBox.authFailed

                Behavior on color {
                    ColorAnimation {
                        duration: Constants.animFast
                    }
                }
            }

            Row {
                id: idleHintRow

                visible: !rootBox.authFailed && !rootBox.authenticating
                anchors.centerIn: parent
                spacing: 5

                KeycapBadge { compact: true; accent: true; text: "Enter"; anchors.verticalCenter: parent.verticalCenter }
                ThemedText { text: "unlock ✦"; customSize: 11; color: Tokens.textMuted; anchors.verticalCenter: parent.verticalCenter }
                KeycapBadge { compact: true; text: "Esc"; anchors.verticalCenter: parent.verticalCenter }
                ThemedText { text: "clear"; customSize: 11; color: Tokens.textMuted; anchors.verticalCenter: parent.verticalCenter }
            }
        }

    }

    transform: Translate {
        id: shakeTranslate
    }

}
