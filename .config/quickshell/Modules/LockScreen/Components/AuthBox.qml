import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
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

    function forceFocus() {
        if (!rootBox.locked)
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
            passwordInput.text = "";
            Qt.callLater(rootBox.forceFocus);
        }
    }
    implicitWidth: 392
    implicitHeight: cardBg.height + 44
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
        running: rootBox.locked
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
        running: rootBox.locked && !passwordInput.activeFocus
        repeat: true
        onTriggered: {
            rootBox.forceFocus();
        }
    }

    Connections {
        target: rootBox.Window.window
        ignoreUnknownSignals: true
        function onActiveChanged() {
            if (rootBox.locked)
                Qt.callLater(rootBox.forceFocus);
        }
        function onVisibleChanged() {
            if (rootBox.locked)
                Qt.callLater(rootBox.forceFocus);
        }
    }

    ThemedShadow {
        anchors.fill: cardBg
        radius: cardBg.radius
        active: true
        opacity: Theme.isDark ? 0.6 : 0.3
    }

    // Soft pastel outer halo matching SDDM's veyra-glass card
    Rectangle {
        anchors.fill: cardBg
        anchors.margins: -3
        radius: cardBg.radius + 3
        color: "transparent"
        border.width: 3
        border.color: rootBox.authFailed
            ? Qt.rgba(Theme.accentComplementary.r, Theme.accentComplementary.g, Theme.accentComplementary.b, 0.35)
            : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, passwordInput.activeFocus ? 0.24 : 0.10)
    }

    Rectangle {
        id: cardBg

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: contentLayout.implicitHeight + 70
        radius: 30
        color: Qt.rgba(Theme.bg.r, Theme.bg.g, Theme.bg.b, Theme.isDark ? 0.72 : 0.84)
        border.color: rootBox.authFailed ? rootBox.compBright : (passwordInput.activeFocus ? rootBox.accentBright : Theme.border)
        border.width: 1

        Rectangle {
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, parent.radius - 1)
            color: Qt.rgba(Theme.bgSecondary.r, Theme.bgSecondary.g, Theme.bgSecondary.b, Theme.isDark ? 0.45 : 0.55)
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
            color: Qt.rgba(1, 1, 1, Theme.isDark ? 0.18 : 0.45)
        }

        Behavior on border.color {
            ColorAnimation {
                duration: Constants.animFast
            }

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

        // Pastel gradient halo ring
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: rootBox.accentBright }
                GradientStop { position: 1.0; color: rootBox.compBright }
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
                text: (SystemStats.username ? SystemStats.username.charAt(0).toUpperCase() : "U")
                customSize: Constants.size2Xl
                font.bold: true
                color: Theme.fg
                visible: !faceImage.visible
            }

        }

        // Cute mini sparkle badge
        Rectangle {
            width: 24
            height: 24
            radius: 12
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 2
            anchors.bottomMargin: 2
            color: Theme.accentComplementary
            border.width: 2
            border.color: Theme.opaqueBg

            ThemedText {
                anchors.centerIn: parent
                text: "✦"
                customSize: 11
                color: "#ffffff"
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
        onActiveFocusChanged: {
            if (rootBox.locked && !activeFocus)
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
        anchors.bottomMargin: 22
        spacing: 12

        // Centered User Name + Cute Greeting Pill
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            ThemedText {
                Layout.alignment: Qt.AlignHCenter
                text: SystemStats.username || "User"
                customSize: 18
                font.bold: true
                color: Theme.fg
                elide: Text.ElideRight
            }

            Rectangle {
                Layout.alignment: Qt.AlignHCenter
                height: 24
                width: greetingLbl.implicitWidth + 20
                radius: 12
                color: Theme.bgAccentComplementary
                border.width: 1
                border.color: Qt.rgba(Theme.accentComplementary.r, Theme.accentComplementary.g, Theme.accentComplementary.b, 0.35)

                ThemedText {
                    id: greetingLbl

                    anchors.centerIn: parent
                    text: rootBox.greetingText()
                    customSize: 11
                    font.weight: Font.Medium
                    color: Theme.fg
                }
            }
        }

        // Cute Springy Pill Password Input Box
        Rectangle {
            id: inputContainer

            Layout.fillWidth: true
            Layout.topMargin: 2
            Layout.preferredHeight: 48
            radius: 24
            color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, passwordInput.activeFocus ? 0.09 : 0.05)
            border.color: rootBox.authFailed ? rootBox.compBright : (passwordInput.activeFocus ? rootBox.accentBright : Theme.border)
            border.width: passwordInput.activeFocus ? 1.5 : 1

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
                                radius: 4.5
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
                    Layout.preferredHeight: 34
                    Layout.alignment: Qt.AlignVCenter

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: "reload"
                        iconSize: Constants.sizeLg
                        iconColor: rootBox.accentBright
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

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: passwordInput.text.length > 0 ? Theme.accent : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.10)
                        scale: submitHover.containsMouse && passwordInput.text.length > 0 ? 1.08 : 1.0
                        visible: !rootBox.authenticating

                        ThemedText {
                            anchors.centerIn: parent
                            visible: passwordInput.text.length > 0
                            text: "♥"
                            customSize: 13
                            font.bold: true
                            color: "#ffffff"
                        }

                        SvgIcon {
                            anchors.centerIn: parent
                            visible: passwordInput.text.length === 0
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
                            onClicked: {
                                if (passwordInput.text.length > 0)
                                    rootBox.submitPassword(passwordInput.text);
                                else
                                    rootBox.forceFocus();
                            }
                        }

                        Behavior on scale {
                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutBack
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: Constants.animFast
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

            Behavior on border.width {
                NumberAnimation {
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
        ThemedText {
            Layout.alignment: Qt.AlignHCenter
            text: rootBox.authFailed ? "oops, wrong password (╥﹏╥)" : (rootBox.authenticating ? "unlocking… ✦" : "press enter to unlock ✦ esc to clear")
            customSize: 11
            color: rootBox.authFailed ? rootBox.compBright : Theme.muted
            font.bold: rootBox.authFailed

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }

            }

        }

    }

    transform: Translate {
        id: shakeTranslate
    }

}
