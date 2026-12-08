import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import Qt5Compat.GraphicalEffects

Item {
    id: root

    width: 1920
    height: 1080

    readonly property color bgColor: (typeof config !== "undefined" && config.bg) ? config.bg : "#08080c"
    readonly property color fgColor: (typeof config !== "undefined" && config.fg) ? config.fg : "#f0eff4"
    readonly property color accentColor: (typeof config !== "undefined" && config.accent) ? config.accent : "#47688b"
    readonly property color compColor: (typeof config !== "undefined" && config.accentComplementary) ? config.accentComplementary : "#8a4562"
    readonly property color accentBright: Qt.lighter(accentColor, 1.35)
    readonly property color compBright: Qt.lighter(compColor, 1.35)
    readonly property color mutedFg: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.65)
    readonly property string fontFamily: (typeof config !== "undefined" && config.font) ? config.font : "Geist"
    readonly property bool use24h: (typeof config !== "undefined" && config.clock24h === "true")
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software

    property date now: new Date()
    property string statusMessage: ""
    property bool isError: false
    property bool loggingIn: false
    property bool colonOn: true
    property int currentSessionIndex: (typeof sessionModel !== "undefined" && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0
    property int currentUserIndex: (typeof userModel !== "undefined" && userModel.lastIndex >= 0) ? userModel.lastIndex : 0
    property bool customUserMode: (typeof userModel === "undefined" || userModel.count === 0)
    property bool sessionPopupOpen: false
    property rect blurRect: Qt.rect(0, 0, 1, 1)

    function updateBlurRect() {
        if (!authCard || !wallpaperLayer || authCard.width <= 0 || authCard.height <= 0)
            return;
        let pt = authCard.mapToItem(wallpaperLayer, 0, 0);
        blurRect = Qt.rect(pt.x, pt.y, authCard.width, authCard.height);
    }

    function greetingText() {
        let h = root.now.getHours();
        if (h >= 5 && h < 12)
            return "good morning ✿  (^◡^)";
        if (h >= 12 && h < 18)
            return "welcome back ✦  (•ᴗ•)✧";
        if (h >= 18 && h < 22)
            return "cozy evening ☾  (˘◡˘)";
        return "late night vibes ★  (˘ ³˘)♥";
    }

    function currentUsername() {
        if (customUserMode)
            return usernameField.text.trim();
        if (typeof userModel !== "undefined" && userModel.count > 0) {
            if (userRepeater.count > currentUserIndex && userRepeater.itemAt(currentUserIndex))
                return userRepeater.itemAt(currentUserIndex).userName;
            return userModel.lastUser || "";
        }
        return "";
    }

    function currentUserDisplay() {
        if (customUserMode)
            return usernameField.text.trim() || "Sign in";
        if (userRepeater.count > currentUserIndex && userRepeater.itemAt(currentUserIndex)) {
            let item = userRepeater.itemAt(currentUserIndex);
            return item.realName !== "" ? item.realName : item.userName;
        }
        return (typeof userModel !== "undefined" && userModel.lastUser) ? userModel.lastUser : "User";
    }

    function currentUserInitial() {
        let name = currentUserDisplay();
        return name.length > 0 ? name.charAt(0).toUpperCase() : "U";
    }

    function currentSessionName() {
        if (sessionRepeater.count > currentSessionIndex && sessionRepeater.itemAt(currentSessionIndex))
            return sessionRepeater.itemAt(currentSessionIndex).sessionName;
        return "Hyprland";
    }

    function submitLogin() {
        let user = currentUsername();
        if (!user) {
            isError = true;
            statusMessage = "please enter a username (｡•́︿•̀｡)";
            shakeAnim.restart();
            return;
        }
        loggingIn = true;
        isError = false;
        statusMessage = "unlocking… ✦";
        sddm.login(user, passwordField.text, currentSessionIndex);
    }

    onWidthChanged: Qt.callLater(updateBlurRect)
    onHeightChanged: Qt.callLater(updateBlurRect)
    Component.onCompleted: Qt.callLater(updateBlurRect)

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            root.now = new Date();
            root.colonOn = !root.colonOn;
        }
    }

    Timer {
        id: statusResetTimer
        interval: 4000
        onTriggered: {
            root.isError = false;
            root.statusMessage = "";
        }
    }

    Timer {
        id: initialFocusTimer
        interval: 150
        running: true
        repeat: false
        onTriggered: {
            if (root.customUserMode && usernameField.text.length === 0)
                usernameField.forceActiveFocus();
            else
                passwordField.forceActiveFocus();
        }
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.loggingIn = false;
            root.isError = true;
            root.statusMessage = "oops, wrong password (╥﹏╥)";
            passwordField.text = "";
            passwordField.forceActiveFocus();
            shakeAnim.restart();
            statusResetTimer.restart();
        }
        function onLoginSucceeded() {
            root.loggingIn = false;
            root.isError = false;
            root.statusMessage = "welcome home! ✦ (≧◡≦)";
            mainFrame.opacity = 0;
        }
    }

    // Hidden Repeaters to safely read userModel & sessionModel roles in Qt6 SDDM.
    Item {
        visible: false
        Repeater {
            id: userRepeater
            model: typeof userModel !== "undefined" ? userModel : null
            delegate: Item {
                required property int index
                required property string name
                required property string realName
                property string userName: name
            }
        }
        Repeater {
            id: sessionRepeater
            model: typeof sessionModel !== "undefined" ? sessionModel : null
            delegate: Item {
                required property int index
                required property string name
                property string sessionName: name
            }
        }
    }

    // Background Wallpaper Layer
    Item {
        id: wallpaperLayer
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: root.bgColor
        }

        Image {
            id: bgImage
            anchors.fill: parent
            source: (typeof config !== "undefined" && config.background) ? config.background : "background.jpg"
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: false
        }

        // Soft dreamy atmospheric scrim + gentle tint
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.36) }
                GradientStop { position: 0.5; color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.44) }
                GradientStop { position: 1.0; color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.66) }
            }
        }
    }

    // Offscreen blurred copy sampled by the frosted glass login card
    FastBlur {
        id: blurredWallpaper
        anchors.fill: wallpaperLayer
        source: wallpaperLayer
        radius: 52
        visible: false
    }

    // Gentle floating ambient sparkles
    Item {
        anchors.fill: parent
        z: 1

        Repeater {
            model: [
                { glyph: "✦", rx: 0.16, ry: 0.28, sz: 14, dur: 5200, col: 0 },
                { glyph: "✧", rx: 0.24, ry: 0.68, sz: 12, dur: 6100, col: 1 },
                { glyph: "✿", rx: 0.12, ry: 0.80, sz: 13, dur: 5800, col: 1 },
                { glyph: "·", rx: 0.34, ry: 0.22, sz: 18, dur: 4600, col: 0 },
                { glyph: "✦", rx: 0.82, ry: 0.25, sz: 15, dur: 5500, col: 1 },
                { glyph: "✧", rx: 0.74, ry: 0.72, sz: 13, dur: 6400, col: 0 },
                { glyph: "✿", rx: 0.88, ry: 0.60, sz: 12, dur: 5900, col: 0 },
                { glyph: "·", rx: 0.66, ry: 0.18, sz: 18, dur: 4900, col: 1 }
            ]
            delegate: Text {
                required property var modelData
                property real drift: 0

                x: root.width * modelData.rx
                y: (root.height * modelData.ry) - drift
                text: modelData.glyph
                font.family: root.fontFamily
                font.pixelSize: modelData.sz
                color: modelData.col === 0 ? root.accentBright : root.compBright
                opacity: 0.28

                SequentialAnimation on drift {
                    loops: Animation.Infinite
                    NumberAnimation { from: -10; to: 10; duration: modelData.dur; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 10; to: -10; duration: modelData.dur; easing.type: Easing.InOutSine }
                }

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.14; to: 0.36; duration: modelData.dur * 0.7; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.36; to: 0.14; duration: modelData.dur * 0.7; easing.type: Easing.InOutSine }
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        z: 2
        onClicked: {
            root.sessionPopupOpen = false;
            if (!root.customUserMode)
                passwordField.forceActiveFocus();
        }
    }

    Item {
        id: mainFrame
        anchors.fill: parent
        z: 3

        Behavior on opacity {
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }

        // Top-left cozy host pill
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 28
            height: 36
            width: hostRow.implicitWidth + 28
            radius: 18
            color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.70)
            border.width: 1
            border.color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.16)

            RowLayout {
                id: hostRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: "✦"
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    color: Qt.lighter(root.compColor, 1.35)
                }

                Text {
                    text: ((typeof sddm !== "undefined" && sddm.hostName) ? sddm.hostName : "veyra").toLowerCase()
                    font.family: root.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    font.letterSpacing: 0.8
                    color: root.fgColor
                }
            }
        }

        // Top-right session picker pill
        Item {
            id: sessionPillAnchor
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 28
            height: 36
            width: sessionPill.width
            z: 20

            Rectangle {
                id: sessionPill
                height: 36
                width: sessionRow.implicitWidth + 28
                radius: 18
                scale: sessionPillMouse.containsMouse ? 1.03 : 1.0
                color: sessionPillMouse.containsMouse
                    ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.28)
                    : Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.70)
                border.width: 1
                border.color: root.sessionPopupOpen || sessionPillMouse.containsMouse
                    ? root.accentBright
                    : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.16)

                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutBack } }

                RowLayout {
                    id: sessionRow
                    anchors.centerIn: parent
                    spacing: 8

                    Text {
                        text: "✿"
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        color: Qt.lighter(root.accentColor, 1.35)
                    }

                    Text {
                        text: root.currentSessionName()
                        font.family: root.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                        color: root.fgColor
                    }

                    Text {
                        text: root.sessionPopupOpen ? "▴" : "▾"
                        font.family: root.fontFamily
                        font.pixelSize: 10
                        color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.65)
                    }
                }

                MouseArea {
                    id: sessionPillMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.sessionPopupOpen = !root.sessionPopupOpen
                }
            }

            // Session dropdown popup
            Rectangle {
                visible: root.sessionPopupOpen && sessionRepeater.count > 0
                anchors.top: sessionPill.bottom
                anchors.topMargin: 8
                anchors.right: sessionPill.right
                width: Math.max(200, sessionCol.implicitWidth + 16)
                height: sessionCol.implicitHeight + 16
                radius: 18
                color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.90)
                border.width: 1
                border.color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.18)
                z: 50

                Column {
                    id: sessionCol
                    anchors.centerIn: parent
                    width: parent.width - 16
                    spacing: 4

                    Repeater {
                        model: typeof sessionModel !== "undefined" ? sessionModel : null
                        delegate: Rectangle {
                            required property int index
                            required property string name
                            readonly property bool selected: index === root.currentSessionIndex

                            width: sessionCol.width
                            height: 34
                            radius: 12
                            color: selected
                                ? root.accentColor
                                : (sItemMouse.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22) : "transparent")

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                elide: Text.ElideRight
                                text: (selected ? "✦  " : "") + name
                                font.family: root.fontFamily
                                font.pixelSize: 12
                                font.weight: selected ? Font.Bold : Font.Normal
                                color: selected ? "#ffffff" : root.fgColor
                            }

                            MouseArea {
                                id: sItemMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.currentSessionIndex = index;
                                    root.sessionPopupOpen = false;
                                    passwordField.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }
        }

        // Center Hero Clock + Frosted Card with Floating Avatar
        ColumnLayout {
            id: centerStack
            anchors.centerIn: parent
            spacing: 24
            onXChanged: root.updateBlurRect()
            onYChanged: root.updateBlurRect()

            // Soft Clock & Date
            ColumnLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 6

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 2

                    Text {
                        text: root.use24h
                            ? Qt.formatTime(root.now, "HH")
                            : Qt.formatTime(root.now, "h")
                        font.family: root.fontFamily
                        font.pixelSize: 72
                        font.weight: Font.Light
                        color: root.fgColor
                    }

                    Text {
                        text: ":"
                        font.family: root.fontFamily
                        font.pixelSize: 68
                        font.weight: Font.Light
                        color: Qt.lighter(root.accentColor, 1.35)
                        opacity: root.colonOn ? 0.95 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 280 } }
                    }

                    Text {
                        text: Qt.formatTime(root.now, "mm")
                        font.family: root.fontFamily
                        font.pixelSize: 72
                        font.weight: Font.Light
                        color: root.fgColor
                    }

                    Rectangle {
                        visible: !root.use24h
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: 14
                        Layout.leftMargin: 8
                        height: 22
                        width: ampmText.implicitWidth + 14
                        radius: 11
                        color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.28)
                        border.width: 1
                        border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.55)

                        Text {
                            id: ampmText
                            anchors.centerIn: parent
                            text: Qt.formatTime(root.now, "AP")
                            font.family: root.fontFamily
                            font.pixelSize: 10
                            font.bold: true
                            color: Qt.lighter(root.accentColor, 1.45)
                        }
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: (Qt.formatDate(root.now, "dddd") + " ✿ " + Qt.formatDate(root.now, "dd MMMM yyyy")).toLowerCase()
                    font.family: root.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    font.letterSpacing: 1.8
                    color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.78)
                }
            }

            // Auth Card Wrapper (includes space for the overlapping circular avatar at top)
            Item {
                id: authCardWrapper
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: 392
                implicitHeight: authCard.height + 46
                onXChanged: root.updateBlurRect()
                onYChanged: root.updateBlurRect()
                onHeightChanged: root.updateBlurRect()

                transform: Translate { id: cardShake }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: cardShake; property: "x"; from: 0; to: -12; duration: 45 }
                    NumberAnimation { target: cardShake; property: "x"; from: -12; to: 12; duration: 45 }
                    NumberAnimation { target: cardShake; property: "x"; from: 12; to: -8; duration: 45 }
                    NumberAnimation { target: cardShake; property: "x"; from: -8; to: 8; duration: 45 }
                    NumberAnimation { target: cardShake; property: "x"; from: 8; to: 0; duration: 45 }
                }

                // Soft outer pastel glow behind the frosted card
                Rectangle {
                    anchors.fill: authCard
                    anchors.margins: -3
                    radius: authCard.radius + 3
                    color: "transparent"
                    border.width: 3
                    border.color: root.isError
                        ? Qt.rgba(root.compColor.r, root.compColor.g, root.compColor.b, 0.35)
                        : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, passwordField.activeFocus ? 0.25 : 0.10)
                }

                // Frosted Glass Card Surface
                Rectangle {
                    id: authCard
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: authColumn.implicitHeight + 74
                    radius: 30
                    color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.62)
                    border.width: 1
                    border.color: root.isError
                        ? root.compBright
                        : (passwordField.activeFocus ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.75) : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.18))

                    onXChanged: root.updateBlurRect()
                    onYChanged: root.updateBlurRect()
                    onWidthChanged: root.updateBlurRect()
                    onHeightChanged: root.updateBlurRect()

                    Behavior on border.color {
                        ColorAnimation { duration: 180 }
                    }

                    // Clipped real backdrop blur layer
                    Item {
                        id: cardBlurLayer
                        anchors.fill: parent
                        anchors.margins: 1
                        visible: !root.softwareRendering
                        layer.enabled: true

                        ShaderEffectSource {
                            anchors.fill: parent
                            sourceItem: blurredWallpaper
                            sourceRect: root.blurRect
                            live: true
                        }

                        // Soft dark frosted tint over the blurred wallpaper
                        Rectangle {
                            anchors.fill: parent
                            color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.56)
                        }

                        layer.effect: OpacityMask {
                            maskSource: Rectangle {
                                width: cardBlurLayer.width
                                height: cardBlurLayer.height
                                radius: authCard.radius - 1
                            }
                        }
                    }

                    // Subtle top-rim glass sheen
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.topMargin: 1
                        anchors.leftMargin: 36
                        anchors.rightMargin: 36
                        height: 1
                        color: Qt.rgba(1, 1, 1, 0.20)
                    }
                }

                // Floating Circular Avatar overlapping the top border of the card
                Item {
                    id: avatarHolder
                    width: 92
                    height: 92
                    anchors.horizontalCenter: authCard.horizontalCenter
                    anchors.verticalCenter: authCard.top
                    z: 10

                    property real floatY: 0
                    transform: Translate { y: avatarHolder.floatY }

                    SequentialAnimation on floatY {
                        loops: Animation.Infinite
                        NumberAnimation { from: -2.5; to: 2.5; duration: 2800; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 2.5; to: -2.5; duration: 2800; easing.type: Easing.InOutSine }
                    }

                    // Soft pastel gradient halo ring
                    Rectangle {
                        id: avatarRing
                        anchors.fill: parent
                        radius: width / 2
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.lighter(root.accentColor, 1.35) }
                            GradientStop { position: 1.0; color: Qt.lighter(root.compColor, 1.35) }
                        }
                    }

                    // Inner ring gap
                    Rectangle {
                        anchors.centerIn: parent
                        width: 86
                        height: 86
                        radius: width / 2
                        color: root.bgColor
                    }

                    // Avatar image (masked circle) + letter fallback
                    Rectangle {
                        id: avatarCircle
                        anchors.centerIn: parent
                        width: 82
                        height: 82
                        radius: width / 2
                        color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.28)

                        Image {
                            id: avatarImg
                            anchors.fill: parent
                            source: "avatar.jpg"
                            fillMode: Image.PreserveAspectCrop
                            smooth: true
                            mipmap: true
                            visible: status === Image.Ready
                            layer.enabled: true

                            layer.effect: OpacityMask {
                                maskSource: Rectangle {
                                    width: avatarCircle.width
                                    height: avatarCircle.height
                                    radius: avatarCircle.radius
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: avatarImg.status !== Image.Ready
                            text: root.currentUserInitial()
                            font.family: root.fontFamily
                            font.pixelSize: 28
                            font.bold: true
                            color: root.fgColor
                        }
                    }

                    // Cute mini sparkle badge on bottom-right of avatar
                    Rectangle {
                        width: 24
                        height: 24
                        radius: 12
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 2
                        anchors.bottomMargin: 2
                        color: root.compColor
                        border.width: 2
                        border.color: root.bgColor

                        Text {
                            anchors.centerIn: parent
                            text: "✦"
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            color: "#ffffff"
                        }
                    }

                    // Switch user button on hover if multiple users exist
                    MouseArea {
                        anchors.fill: parent
                        enabled: typeof userModel !== "undefined" && userModel.count > 1
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (typeof userModel !== "undefined" && userModel.count > 1) {
                                root.currentUserIndex = (root.currentUserIndex + 1) % userModel.count;
                                passwordField.text = "";
                                passwordField.forceActiveFocus();
                            }
                        }
                    }
                }

                // Inner Card Content
                ColumnLayout {
                    id: authColumn
                    anchors.left: authCard.left
                    anchors.right: authCard.right
                    anchors.bottom: authCard.bottom
                    anchors.leftMargin: 26
                    anchors.rightMargin: 26
                    anchors.bottomMargin: 22
                    spacing: 12

                    // Display name + cute greeting pill
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6

                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.currentUserDisplay()
                            font.family: root.fontFamily
                            font.pixelSize: 18
                            font.bold: true
                            color: root.fgColor
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            height: 24
                            width: greetLabel.implicitWidth + 20
                            radius: 12
                            color: Qt.rgba(root.compColor.r, root.compColor.g, root.compColor.b, 0.20)
                            border.width: 1
                            border.color: Qt.rgba(root.compColor.r, root.compColor.g, root.compColor.b, 0.35)

                            Text {
                                id: greetLabel
                                anchors.centerIn: parent
                                text: root.greetingText()
                                font.family: root.fontFamily
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Qt.lighter(root.fgColor, 1.05)
                            }
                        }
                    }

                    // Optional manual username field (when userModel is empty)
                    Rectangle {
                        visible: root.customUserMode
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        radius: 21
                        color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.08)
                        border.width: usernameField.activeFocus ? 2 : 1
                        border.color: usernameField.activeFocus
                            ? root.accentBright
                            : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.16)

                        QQC2.TextField {
                            id: usernameField
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            placeholderText: "username…"
                            placeholderTextColor: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.45)
                            color: root.fgColor
                            font.family: root.fontFamily
                            font.pixelSize: 13
                            background: null
                            onAccepted: passwordField.forceActiveFocus()
                        }
                    }

                    // Cute Springy Pill Password Input
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        Layout.preferredHeight: 48
                        radius: 24
                        color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, passwordField.activeFocus ? 0.10 : 0.06)
                        border.width: passwordField.activeFocus ? 1.5 : 1
                        border.color: root.isError
                            ? root.compBright
                            : (passwordField.activeFocus ? root.accentBright : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.16))

                        Behavior on border.color { ColorAnimation { duration: 150 } }
                        Behavior on color { ColorAnimation { duration: 150 } }

                        // Hidden native password input for real PAM/keyboard capture
                        QQC2.TextField {
                            id: passwordField
                            anchors.fill: parent
                            opacity: 0
                            focus: true
                            echoMode: TextInput.Password
                            enabled: !root.loggingIn
                            onAccepted: root.submitLogin()
                            Keys.onEscapePressed: {
                                text = "";
                                root.isError = false;
                                root.statusMessage = "";
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 8
                            spacing: 10

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                // Placeholder with blinking sparkle caret
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    visible: passwordField.text.length === 0 && !root.loggingIn

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "✦"
                                        font.family: root.fontFamily
                                        font.pixelSize: 11
                                        color: Qt.lighter(root.accentColor, 1.35)
                                        visible: passwordField.activeFocus
                                        opacity: root.colonOn ? 1.0 : 0.25
                                        Behavior on opacity { NumberAnimation { duration: 180 } }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "type secret password… ✿"
                                        font.family: root.fontFamily
                                        font.pixelSize: 13
                                        color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.50)
                                    }
                                }

                                // Springy pastel dots
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 7
                                    visible: passwordField.text.length > 0 && !root.loggingIn

                                    Repeater {
                                        model: Math.min(passwordField.text.length, 20)
                                        delegate: Rectangle {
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
                                                duration: 160
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "✦"
                                        font.family: root.fontFamily
                                        font.pixelSize: 10
                                        color: Qt.lighter(root.accentColor, 1.4)
                                        visible: passwordField.activeFocus
                                        opacity: root.colonOn ? 1.0 : 0.25
                                        Behavior on opacity { NumberAnimation { duration: 180 } }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: root.loggingIn
                                    text: "unlocking… ✦"
                                    font.family: root.fontFamily
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    color: Qt.lighter(root.accentColor, 1.35)
                                }
                            }

                            // Rounded submit button
                            Rectangle {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 34
                                radius: 17
                                scale: submitMouse.containsMouse && passwordField.text.length > 0 ? 1.08 : 1.0
                                color: passwordField.text.length > 0
                                    ? root.accentColor
                                    : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.10)

                                Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }
                                Behavior on color { ColorAnimation { duration: 150 } }

                                Text {
                                    anchors.centerIn: parent
                                    text: root.loggingIn ? "…" : (passwordField.text.length > 0 ? "♥" : "→")
                                    font.family: root.fontFamily
                                    font.pixelSize: passwordField.text.length > 0 ? 13 : 14
                                    font.bold: true
                                    color: passwordField.text.length > 0 ? "#ffffff" : Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.55)
                                }

                                MouseArea {
                                    id: submitMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (passwordField.text.length > 0 || root.customUserMode)
                                            root.submitLogin();
                                        else
                                            passwordField.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    // Cute status / hint message
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.statusMessage !== "" ? root.statusMessage : "press enter to unlock ✦ esc to clear"
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.weight: root.isError ? Font.DemiBold : Font.Normal
                        color: root.isError ? root.compBright : root.mutedFg
                    }
                }
            }
        }

        // Bottom-right bouncy power controls pill
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 28
            height: 40
            width: powerRow.implicitWidth + 16
            radius: 20
            color: Qt.rgba(root.bgColor.r, root.bgColor.g, root.bgColor.b, 0.70)
            border.width: 1
            border.color: Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.16)

            Row {
                id: powerRow
                anchors.centerIn: parent
                spacing: 4

                Repeater {
                    model: [
                        { label: "☾ Sleep", action: "suspend", enabled: (typeof sddm !== "undefined") ? sddm.canSuspend : true, danger: false },
                        { label: "↻ Reboot", action: "reboot", enabled: (typeof sddm !== "undefined") ? sddm.canReboot : true, danger: false },
                        { label: "⏻ Power Off", action: "poweroff", enabled: (typeof sddm !== "undefined") ? sddm.canPowerOff : true, danger: true }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        height: 30
                        width: pLabel.implicitWidth + 20
                        radius: 15
                        opacity: modelData.enabled ? 1.0 : 0.45
                        scale: modelData.enabled && pMouse.containsMouse ? 1.04 : 1.0
                        color: modelData.enabled && pMouse.containsMouse
                            ? (modelData.danger
                                ? Qt.rgba(root.compColor.r, root.compColor.g, root.compColor.b, 0.28)
                                : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.28))
                            : "transparent"

                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutBack } }

                        Text {
                            id: pLabel
                            anchors.centerIn: parent
                            text: modelData.label
                            font.family: root.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: modelData.enabled && pMouse.containsMouse
                                ? (modelData.danger ? root.compBright : root.fgColor)
                                : root.mutedFg
                        }

                        MouseArea {
                            id: pMouse
                            anchors.fill: parent
                            enabled: modelData.enabled
                            hoverEnabled: true
                            cursorShape: modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (typeof sddm === "undefined")
                                    return;
                                if (modelData.action === "suspend")
                                    sddm.suspend();
                                else if (modelData.action === "reboot")
                                    sddm.reboot();
                                else if (modelData.action === "poweroff")
                                    sddm.powerOff();
                            }
                        }
                    }
                }
            }
        }
    }
}
