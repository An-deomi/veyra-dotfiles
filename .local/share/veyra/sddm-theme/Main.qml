import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
import QtQuick.Controls.impl
import Qt5Compat.GraphicalEffects

Item {
    id: root

    width: 1920
    height: 1080

    // --- Dynamic Matugen / Veyra Theme Palette (read from theme.conf) ---
    readonly property color bgColor: (typeof config !== "undefined" && config.bg) ? config.bg : "#08080c"
    readonly property color fgColor: (typeof config !== "undefined" && config.fg) ? config.fg : "#f0eff4"
    readonly property color accentColor: (typeof config !== "undefined" && config.accent) ? config.accent : "#47688b"
    readonly property color compColor: (typeof config !== "undefined" && config.accentComplementary) ? config.accentComplementary : "#8a4562"
    readonly property string fontFamily: (typeof config !== "undefined" && config.font) ? config.font : "Geist"
    readonly property string monoFontFamily: "JetBrainsMono Nerd Font"

    function cfgBool(val, fallback) {
        if (val === undefined || val === null || val === "")
            return fallback;
        if (typeof val === "boolean")
            return val;
        const s = String(val).trim().toLowerCase();
        if (s === "true" || s === "1" || s === "yes")
            return true;
        if (s === "false" || s === "0" || s === "no")
            return false;
        return fallback;
    }

    function cfgNumber(val, fallback, minVal, maxVal) {
        if (val === undefined || val === null || val === "")
            return fallback;
        const n = Number(val);
        if (!Number.isFinite(n))
            return fallback;
        return Math.max(minVal, Math.min(maxVal, n));
    }

    readonly property bool use24h: cfgBool(typeof config !== "undefined" ? config.clock24h : undefined, false)
    readonly property bool showClock: cfgBool(typeof config !== "undefined" ? config.showClock : undefined, true)
    readonly property bool showDate: cfgBool(typeof config !== "undefined" ? config.showDate : undefined, true)
    readonly property real backgroundBlur: cfgNumber(typeof config !== "undefined" ? config.backgroundBlur : undefined, 0.0, 0.0, 1.0)
    readonly property bool hasCustomDim: (typeof config !== "undefined" && config.backgroundDim !== undefined && config.backgroundDim !== null && String(config.backgroundDim).trim() !== "" && Number.isFinite(Number(config.backgroundDim)))
    readonly property real backgroundDim: cfgNumber(typeof config !== "undefined" ? config.backgroundDim : undefined, 0.56, 0.0, 0.95)
    readonly property string authStyle: (typeof config !== "undefined" && String(config.authStyle || "").trim().toLowerCase() === "compact") ? "compact" : "regular"
    readonly property bool compactMode: authStyle === "compact"
    readonly property real authOpacity: cfgNumber(typeof config !== "undefined" ? config.authOpacity : undefined, 1.0, 0.25, 1.0)
    readonly property bool showMascot: cfgBool(typeof config !== "undefined" ? config.showMascot : undefined, true)

    function mixOpaque(baseCol, overlayCol, weight) {
        const w = Math.max(0, Math.min(1, weight));
        return Qt.rgba(
            baseCol.r * (1 - w) + overlayCol.r * w,
            baseCol.g * (1 - w) + overlayCol.g * w,
            baseCol.b * (1 - w) + overlayCol.b * w,
            1.0
        );
    }

    function luminance(col) {
        return 0.2126 * col.r + 0.7152 * col.g + 0.0722 * col.b;
    }

    function contrastOn(fillCol) {
        return luminance(fillCol) > 0.46 ? "#101218" : "#f7f8fc";
    }

    // Neo-Cartoon design tokens (opaque blends so hard-offset shadows never bleed through)
    readonly property bool isDark: luminance(bgColor) < 0.5
    readonly property color surface0: Qt.rgba(bgColor.r, bgColor.g, bgColor.b, 1.0)
    readonly property color surface1: mixOpaque(surface0, fgColor, isDark ? 0.12 : 0.08)
    readonly property color surface2: mixOpaque(surface0, fgColor, isDark ? 0.19 : 0.14)
    readonly property color surfaceAccentWarm: mixOpaque(surface0, accentColor, isDark ? 0.24 : 0.18)
    readonly property color surfaceCompWarm: mixOpaque(surface0, compColor, isDark ? 0.22 : 0.16)
    readonly property color dangerColor: isDark ? "#f38ba8" : "#d20f39"
    readonly property color surfaceDangerWarm: mixOpaque(surface0, dangerColor, isDark ? 0.24 : 0.16)
    readonly property color accentBright: isDark ? Qt.lighter(accentColor, 1.32) : accentColor
    readonly property color compBright: isDark ? Qt.lighter(compColor, 1.32) : compColor
    readonly property color textPrimary: fgColor
    readonly property color textMuted: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.70)

    readonly property int outlineWidth: 2
    readonly property color outlineSubtle: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, isDark ? 0.24 : 0.28)
    readonly property color outlineStrong: Qt.rgba(fgColor.r, fgColor.g, fgColor.b, isDark ? 0.38 : 0.44)
    readonly property color outlineActive: accentColor
    readonly property color outlineContrast: isDark ? Qt.rgba(0, 0, 0, 0.80) : Qt.rgba(fgColor.r, fgColor.g, fgColor.b, 0.72)
    readonly property color hardShadowColor: Qt.rgba(0, 0, 0, 0.76)

    readonly property int cardShadowOffset: 5
    readonly property int pillShadowOffset: 3
    readonly property int pressShiftY: 2
    readonly property int pressDuration: 80

    // --- Live Greeter State ---
    property date now: new Date()
    property string statusMessage: ""
    property bool isError: false
    property bool loggingIn: false
    property bool colonOn: true
    property int failedAttempts: 0
    property bool capsLockOn: false
    property int currentSessionIndex: (typeof sessionModel !== "undefined" && sessionModel.lastIndex >= 0) ? sessionModel.lastIndex : 0
    property int currentUserIndex: (typeof userModel !== "undefined" && userModel.lastIndex >= 0) ? userModel.lastIndex : 0
    property bool customUserMode: (typeof userModel === "undefined" || userModel.count === 0)
    property bool sessionPopupOpen: false

    // Inline crisp pixel-art SVG icon component (integer-grid, unsmoothed)
    component PixelIcon : Item {
        id: pIcon

        property string icon: ""
        property int size: 16
        property color tint: root.textPrimary

        implicitWidth: size
        implicitHeight: size
        width: size
        height: size

        ColorImage {
            anchors.fill: parent
            source: pIcon.icon !== "" ? Qt.resolvedUrl("assets/" + pIcon.icon + ".svg") : ""
            sourceSize.width: pIcon.size
            sourceSize.height: pIcon.size
            fillMode: Image.PreserveAspectFit
            smooth: false
            mipmap: false
            defaultColor: "transparent"
            color: Qt.rgba(pIcon.tint.r, pIcon.tint.g, pIcon.tint.b, 1.0)
            opacity: pIcon.tint.a
        }
    }

    // Inline chunky mechanical keycap badge (Enter, Esc, AM/PM, etc.)
    component KeycapBadge : Item {
        id: kc

        property string text: ""
        property bool accent: false
        property bool danger: false
        property bool compact: true

        implicitHeight: compact ? 22 : 28
        implicitWidth: Math.max(kcLbl.implicitWidth + (compact ? 12 : 16), compact ? 24 : 30)

        Rectangle {
            x: 0
            y: 2
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: 6
            color: root.hardShadowColor
        }

        Rectangle {
            x: 0
            y: 0
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: 6
            color: kc.danger ? root.surfaceDangerWarm : (kc.accent ? root.surfaceAccentWarm : root.surface1)
            border.width: root.outlineWidth
            border.color: kc.danger ? root.dangerColor : (kc.accent ? root.outlineActive : root.outlineStrong)

            Text {
                id: kcLbl
                anchors.centerIn: parent
                text: kc.text
                font.family: root.monoFontFamily
                font.pixelSize: kc.compact ? 10 : 11
                font.bold: true
                color: kc.danger ? root.dangerColor : (kc.accent ? root.accentBright : root.textPrimary)
            }
        }
    }

    // Inline Neo-Cartoon physical push button with stationary hit area and hard shadow
    component PixelPushButton : Item {
        id: btn

        property int shadowOffset: root.pillShadowOffset
        property int radius: 14
        property bool active: false
        property bool danger: false
        property color fillColor: active ? root.accentColor : (danger ? root.surfaceDangerWarm : root.surface1)
        property color hoverFillColor: active ? root.accentColor : (danger ? root.dangerColor : root.surface2)
        property color borderColor: active ? root.outlineContrast : (danger ? root.dangerColor : root.outlineStrong)
        property color hoverBorderColor: active ? root.outlineContrast : (danger ? root.outlineContrast : root.outlineActive)
        readonly property alias hovered: btnMouse.containsMouse
        readonly property alias pressed: btnMouse.pressed
        default property alias contentData: btnBody.data

        signal clicked()

        Rectangle {
            x: 0
            y: btn.shadowOffset
            width: parent.width
            height: Math.max(0, parent.height - btn.shadowOffset)
            radius: btn.radius
            color: root.hardShadowColor
            opacity: btn.enabled ? 1.0 : 0.45
        }

        Rectangle {
            id: btnFace
            x: 0
            y: (btn.enabled && btnMouse.pressed) ? root.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - btn.shadowOffset)
            radius: btn.radius
            color: !btn.enabled
                ? root.surface1
                : (btnMouse.pressed || btnMouse.containsMouse ? btn.hoverFillColor : btn.fillColor)
            border.width: root.outlineWidth
            border.color: !btn.enabled
                ? root.outlineSubtle
                : (btn.active || btnMouse.containsMouse ? btn.hoverBorderColor : btn.borderColor)
            opacity: btn.enabled ? 1.0 : 0.50

            Behavior on y {
                NumberAnimation { duration: root.pressDuration; easing.type: Easing.OutCubic }
            }
            Behavior on color {
                ColorAnimation { duration: 110 }
            }
            Behavior on border.color {
                ColorAnimation { duration: 110 }
            }

            Item {
                id: btnBody
                anchors.fill: parent
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: btn.enabled
            cursorShape: btn.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (btn.enabled)
                    btn.clicked();
            }
        }
    }

    function greetingText() {
        const h = root.now.getHours();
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
            const item = userRepeater.itemAt(currentUserIndex);
            return item.realName !== "" ? item.realName : item.userName;
        }
        return (typeof userModel !== "undefined" && userModel.lastUser) ? userModel.lastUser : "User";
    }

    function currentUserInitial() {
        const name = currentUserDisplay();
        return name.length > 0 ? name.charAt(0).toUpperCase() : "U";
    }

    function currentSessionName() {
        if (sessionRepeater.count > currentSessionIndex && sessionRepeater.itemAt(currentSessionIndex))
            return sessionRepeater.itemAt(currentSessionIndex).sessionName;
        return "Hyprland";
    }

    function clearErrorAndRefill() {
        root.isError = false;
        root.statusMessage = "";
        root.failedAttempts = 0;
    }

    function updateCapsFromKeyEvent(event) {
        if (!event)
            return;
        if (event.key === Qt.Key_CapsLock) {
            root.capsLockOn = !root.capsLockOn;
            return;
        }
        if (event.text && event.text.length === 1) {
            const ch = event.text;
            const upper = ch.toUpperCase();
            const lower = ch.toLowerCase();
            if (upper !== lower) {
                const shiftHeld = (event.modifiers & Qt.ShiftModifier) !== 0;
                const typedUpper = (ch === upper && ch !== lower);
                root.capsLockOn = shiftHeld ? !typedUpper : typedUpper;
            }
        }
    }

    function submitLogin() {
        if (root.loggingIn)
            return;
        const user = currentUsername();
        if (!user) {
            root.isError = true;
            root.statusMessage = "please enter a username (｡•́︿•̀｡)";
            shakeAnim.restart();
            return;
        }
        root.loggingIn = true;
        root.isError = false;
        root.statusMessage = "unlocking… ✦";
        if (typeof sddm !== "undefined")
            sddm.login(user, passwordField.text, currentSessionIndex);
    }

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
        interval: 4500
        onTriggered: {
            root.isError = false;
            root.statusMessage = "";
        }
    }

    Timer {
        id: heartRegenTimer
        interval: 12000
        repeat: false
        onTriggered: {
            if (!root.loggingIn && passwordField.text.length === 0)
                root.failedAttempts = 0;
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
        target: typeof sddm !== "undefined" ? sddm : null
        ignoreUnknownSignals: true
        function onLoginFailed() {
            root.loggingIn = false;
            root.isError = true;
            root.failedAttempts = Math.min(3, root.failedAttempts + 1);
            root.statusMessage = root.failedAttempts >= 3
                ? "no hearts left — check password (╥﹏╥)"
                : "oops, wrong password (╥﹏╥)";
            passwordField.text = "";
            passwordField.forceActiveFocus();
            shakeAnim.restart();
            catHopAnim.restart();
            statusResetTimer.restart();
            heartRegenTimer.restart();
        }
        function onLoginSucceeded() {
            root.loggingIn = false;
            root.isError = false;
            root.failedAttempts = 0;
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

    // --- 1. Wallpaper Layer + Atmospheric Scrim + Crisp Pixel Matrix ---
    Item {
        id: wallpaperLayer
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            color: root.surface0
        }

        Image {
            id: bgImage
            anchors.fill: parent
            source: (typeof config !== "undefined" && config.background) ? config.background : "background.jpg"
            fillMode: Image.PreserveAspectCrop
            smooth: true
            asynchronous: false
            visible: root.backgroundBlur <= 0.01
        }

        FastBlur {
            anchors.fill: bgImage
            source: bgImage
            radius: Math.round(root.backgroundBlur * 64)
            visible: root.backgroundBlur > 0.01
        }

        // Atmospheric vignette scrim so pixel sprites & Neo-Cartoon cards pop clearly
        Rectangle {
            anchors.fill: parent
            visible: !root.hasCustomDim
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(root.surface0.r, root.surface0.g, root.surface0.b, 0.46) }
                GradientStop { position: 0.5; color: Qt.rgba(root.surface0.r, root.surface0.g, root.surface0.b, 0.56) }
                GradientStop { position: 1.0; color: Qt.rgba(root.surface0.r, root.surface0.g, root.surface0.b, 0.78) }
            }
        }

        Rectangle {
            anchors.fill: parent
            visible: root.hasCustomDim
            color: root.surface0
            opacity: root.backgroundDim
        }

        // Lightweight painted 32px pixel-art dot matrix (paints once on resize)
        Canvas {
            id: pixelDotGrid
            anchors.fill: parent
            opacity: 0.14
            renderTarget: Canvas.FramebufferObject
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            Connections {
                target: root
                function onFgColorChanged() { pixelDotGrid.requestPaint(); }
            }
            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);
                ctx.fillStyle = Qt.rgba(root.fgColor.r, root.fgColor.g, root.fgColor.b, 0.70);
                const step = 32;
                for (let y = 16; y < height; y += step) {
                    for (let x = 16; x < width; x += step) {
                        ctx.fillRect(x, y, 2, 2);
                    }
                }
            }
        }
    }

    // --- 2. Outer Arcade Stepped Corner Brackets & Floating Pixel Sprites ---
    Item {
        id: pixelDecorLayer
        anchors.fill: parent
        z: 1

        // Top-Left Pixel L Bracket
        Item {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 12
            width: 16
            height: 16
            opacity: 0.72
            Rectangle { x: 0; y: 0; width: 12; height: 3; color: root.accentBright }
            Rectangle { x: 0; y: 0; width: 3; height: 12; color: root.accentBright }
            Rectangle { x: 13; y: 0; width: 3; height: 3; color: root.compBright }
        }

        // Top-Right Pixel L Bracket
        Item {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 12
            width: 16
            height: 16
            opacity: 0.72
            Rectangle { x: 4; y: 0; width: 12; height: 3; color: root.accentBright }
            Rectangle { x: 13; y: 0; width: 3; height: 12; color: root.accentBright }
            Rectangle { x: 0; y: 0; width: 3; height: 3; color: root.compBright }
        }

        // Bottom-Left Pixel L Bracket
        Item {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 12
            width: 16
            height: 16
            opacity: 0.72
            Rectangle { x: 0; y: 13; width: 12; height: 3; color: root.accentBright }
            Rectangle { x: 0; y: 4; width: 3; height: 12; color: root.accentBright }
            Rectangle { x: 13; y: 13; width: 3; height: 3; color: root.compBright }
        }

        // Bottom-Right Pixel L Bracket
        Item {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 12
            width: 16
            height: 16
            opacity: 0.72
            Rectangle { x: 4; y: 13; width: 12; height: 3; color: root.accentBright }
            Rectangle { x: 13; y: 4; width: 3; height: 12; color: root.accentBright }
            Rectangle { x: 0; y: 13; width: 3; height: 3; color: root.compBright }
        }

        // 12 Crisp Floating Pixel-Art Sprites in Outer Screen Margins
        Repeater {
            model: [
                { icon: "pixel-sparkles",     rx: 0.09, ry: 0.22, sz: 18, dur: 5200, col: 0 },
                { icon: "pixel-star-filled",  rx: 0.17, ry: 0.36, sz: 14, dur: 4800, col: 1 },
                { icon: "pixel-ghost",        rx: 0.08, ry: 0.56, sz: 20, dur: 6200, col: 0 },
                { icon: "pixel-sparkle-mini", rx: 0.20, ry: 0.70, sz: 14, dur: 5600, col: 1 },
                { icon: "pixel-heart",        rx: 0.12, ry: 0.81, sz: 15, dur: 5900, col: 1 },
                { icon: "pixel-star",         rx: 0.27, ry: 0.17, sz: 14, dur: 4700, col: 0 },
                { icon: "pixel-gamepad",      rx: 0.89, ry: 0.22, sz: 20, dur: 5500, col: 1 },
                { icon: "pixel-sparkle-mini", rx: 0.78, ry: 0.31, sz: 14, dur: 5000, col: 0 },
                { icon: "pixel-star-filled",  rx: 0.90, ry: 0.48, sz: 16, dur: 6400, col: 0 },
                { icon: "pixel-sparkles",     rx: 0.81, ry: 0.68, sz: 18, dur: 5800, col: 1 },
                { icon: "pixel-heart",        rx: 0.74, ry: 0.16, sz: 14, dur: 4900, col: 1 },
                { icon: "pixel-star",         rx: 0.88, ry: 0.79, sz: 15, dur: 6100, col: 0 }
            ]

            delegate: Item {
                id: spriteHolder
                required property var modelData

                width: modelData.sz + 4
                height: modelData.sz + 4
                x: Math.round(root.width * modelData.rx)
                y: Math.round(root.height * modelData.ry)
                opacity: 0.22
                transform: Translate {
                    id: spriteTranslate
                    y: -9
                }

                // 2px crisp hard shadow pixel silhouette under sprite
                PixelIcon {
                    x: 1
                    y: 3
                    icon: spriteHolder.modelData.icon
                    size: spriteHolder.modelData.sz
                    tint: root.hardShadowColor
                }

                PixelIcon {
                    x: 0
                    y: 0
                    icon: spriteHolder.modelData.icon
                    size: spriteHolder.modelData.sz
                    tint: spriteHolder.modelData.col === 0 ? root.accentBright : root.compBright
                }

                SequentialAnimation {
                    running: true
                    loops: Animation.Infinite
                    NumberAnimation { target: spriteTranslate; property: "y"; from: -9; to: 9; duration: spriteHolder.modelData.dur; easing.type: Easing.InOutSine }
                    NumberAnimation { target: spriteTranslate; property: "y"; from: 9; to: -9; duration: spriteHolder.modelData.dur; easing.type: Easing.InOutSine }
                }

                SequentialAnimation {
                    running: true
                    loops: Animation.Infinite
                    NumberAnimation { target: spriteHolder; property: "opacity"; from: 0.22; to: 0.56; duration: Math.round(spriteHolder.modelData.dur * 0.75); easing.type: Easing.InOutSine }
                    NumberAnimation { target: spriteHolder; property: "opacity"; from: 0.56; to: 0.22; duration: Math.round(spriteHolder.modelData.dur * 0.75); easing.type: Easing.InOutSine }
                }
            }
        }
    }

    // Background click closes session menu & returns keyboard focus to password
    MouseArea {
        anchors.fill: parent
        z: 2
        onClicked: {
            root.sessionPopupOpen = false;
            if (root.customUserMode && usernameField.text.length === 0)
                usernameField.forceActiveFocus();
            else
                passwordField.forceActiveFocus();
        }
    }

    // --- 3. Foreground Neo-Cartoon HUD & Login Card ---
    Item {
        id: mainFrame
        anchors.fill: parent
        z: 3

        Behavior on opacity {
            NumberAnimation { duration: 280; easing.type: Easing.OutCubic }
        }

        // Top-Left Host Pill
        Item {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: 28
            height: 36 + root.pillShadowOffset
            width: hostRow.implicitWidth + 28

            Rectangle {
                x: 0
                y: root.pillShadowOffset
                width: parent.width
                height: 36
                radius: 18
                color: root.hardShadowColor
            }

            Rectangle {
                x: 0
                y: 0
                width: parent.width
                height: 36
                radius: 18
                color: root.surface0
                border.width: root.outlineWidth
                border.color: root.outlineStrong

                RowLayout {
                    id: hostRow
                    anchors.centerIn: parent
                    spacing: 8

                    PixelIcon {
                        icon: "pixel-terminal"
                        size: 14
                        tint: root.accentColor
                    }

                    Text {
                        text: ((typeof sddm !== "undefined" && sddm.hostName) ? sddm.hostName : "veyra").toLowerCase()
                        font.family: root.monoFontFamily
                        font.pixelSize: 12
                        font.bold: true
                        font.letterSpacing: 0.6
                        color: root.textPrimary
                    }

                    // Crisp 6x6 pixel LED indicator
                    Rectangle {
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 1
                        color: root.accentBright
                        opacity: root.colonOn ? 1.0 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 240 } }
                    }
                }
            }
        }

        // Top-Right Session Picker Pill + Neo-Cartoon Dropdown
        Item {
            id: sessionPillAnchor
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 28
            height: 36 + root.pillShadowOffset
            width: sessionPill.width
            z: 30

            PixelPushButton {
                id: sessionPill
                height: 36 + root.pillShadowOffset
                width: sessionRow.implicitWidth + 28
                radius: 18
                shadowOffset: root.pillShadowOffset
                fillColor: root.surface0
                hoverFillColor: root.surfaceAccentWarm
                borderColor: root.sessionPopupOpen ? root.outlineActive : root.outlineStrong
                hoverBorderColor: root.outlineActive
                onClicked: root.sessionPopupOpen = !root.sessionPopupOpen

                RowLayout {
                    id: sessionRow
                    anchors.centerIn: parent
                    spacing: 8

                    PixelIcon {
                        icon: "pixel-gamepad"
                        size: 15
                        tint: root.accentColor
                    }

                    Text {
                        text: root.currentSessionName()
                        font.family: root.monoFontFamily
                        font.pixelSize: 12
                        font.bold: true
                        color: root.textPrimary
                    }

                    PixelIcon {
                        icon: "pixel-chevron-down"
                        size: 12
                        tint: root.textMuted
                        rotation: root.sessionPopupOpen ? 180 : 0
                        Behavior on rotation { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }
            }

            // Neo-Cartoon Session Dropdown Popup
            Item {
                visible: root.sessionPopupOpen && sessionRepeater.count > 0
                anchors.top: sessionPill.bottom
                anchors.topMargin: 8
                anchors.right: sessionPill.right
                width: 236
                height: sessionCol.implicitHeight + 20 + 4
                z: 50

                Rectangle {
                    x: 0
                    y: 4
                    width: parent.width
                    height: parent.height - 4
                    radius: 16
                    color: root.hardShadowColor
                }

                Rectangle {
                    x: 0
                    y: 0
                    width: parent.width
                    height: parent.height - 4
                    radius: 16
                    color: root.surface0
                    border.width: root.outlineWidth
                    border.color: root.outlineStrong

                    Column {
                        id: sessionCol
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 6

                        Repeater {
                            model: typeof sessionModel !== "undefined" ? sessionModel : null
                            delegate: Rectangle {
                                required property int index
                                required property string name
                                readonly property bool selected: index === root.currentSessionIndex

                                width: sessionCol.width
                                height: 34
                                radius: 10
                                color: selected
                                    ? root.accentColor
                                    : (sItemMouse.containsMouse ? root.surface2 : root.surface1)
                                border.width: root.outlineWidth
                                border.color: selected
                                    ? root.outlineContrast
                                    : (sItemMouse.containsMouse ? root.outlineActive : root.outlineSubtle)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    PixelIcon {
                                        visible: selected
                                        icon: "pixel-check"
                                        size: 13
                                        tint: root.contrastOn(root.accentColor)
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                        text: name
                                        font.family: root.fontFamily
                                        font.pixelSize: 12
                                        font.bold: selected
                                        color: selected ? root.contrastOn(root.accentColor) : root.textPrimary
                                    }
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
        }

        // --- Center Hero Pixel Clock + Auth Card Stack ---
        ColumnLayout {
            id: centerStack
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -6
            spacing: 20

            // Hero Pixel-Styled Clock & Date Pill
            ColumnLayout {
                visible: root.showClock || root.showDate
                Layout.alignment: Qt.AlignHCenter
                spacing: 8

                RowLayout {
                    visible: root.showClock
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 8

                    // Hours with crisp Neo-Cartoon hard shadow
                    Item {
                        implicitWidth: hourFg.implicitWidth
                        implicitHeight: hourFg.implicitHeight

                        Text {
                            x: 0
                            y: 4
                            text: root.use24h ? Qt.formatTime(root.now, "HH") : Qt.formatTime(root.now, "h")
                            font.family: root.fontFamily
                            font.pixelSize: 72
                            font.weight: Font.Black
                            color: root.hardShadowColor
                        }

                        Text {
                            id: hourFg
                            text: root.use24h ? Qt.formatTime(root.now, "HH") : Qt.formatTime(root.now, "h")
                            font.family: root.fontFamily
                            font.pixelSize: 72
                            font.weight: Font.Black
                            color: root.textPrimary
                        }
                    }

                    // Stacked 8x8 Pixel Square Colon
                    Column {
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 12
                        opacity: root.colonOn ? 1.0 : 0.30
                        Behavior on opacity { NumberAnimation { duration: 220 } }

                        Repeater {
                            model: 2
                            delegate: Item {
                                width: 8
                                height: 10
                                Rectangle { x: 0; y: 2; width: 8; height: 8; radius: 1; color: root.hardShadowColor }
                                Rectangle { x: 0; y: 0; width: 8; height: 8; radius: 1; color: root.accentBright }
                            }
                        }
                    }

                    // Minutes with crisp Neo-Cartoon hard shadow
                    Item {
                        implicitWidth: minFg.implicitWidth
                        implicitHeight: minFg.implicitHeight

                        Text {
                            x: 0
                            y: 4
                            text: Qt.formatTime(root.now, "mm")
                            font.family: root.fontFamily
                            font.pixelSize: 72
                            font.weight: Font.Black
                            color: root.hardShadowColor
                        }

                        Text {
                            id: minFg
                            text: Qt.formatTime(root.now, "mm")
                            font.family: root.fontFamily
                            font.pixelSize: 72
                            font.weight: Font.Black
                            color: root.accentBright
                        }
                    }

                    KeycapBadge {
                        visible: !root.use24h
                        accent: true
                        compact: false
                        Layout.alignment: Qt.AlignBottom
                        Layout.bottomMargin: 12
                        Layout.leftMargin: 2
                        text: Qt.formatTime(root.now, "AP")
                    }
                }

                // Neo-Cartoon Date Pill
                Item {
                    visible: root.showDate
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: dateRow.implicitWidth + 24
                    implicitHeight: 28 + 3

                    Rectangle {
                        x: 0
                        y: 3
                        width: parent.width
                        height: 28
                        radius: 14
                        color: root.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: 0
                        width: parent.width
                        height: 28
                        radius: 14
                        color: root.surface0
                        border.width: root.outlineWidth
                        border.color: root.outlineStrong

                        RowLayout {
                            id: dateRow
                            anchors.centerIn: parent
                            spacing: 8

                            PixelIcon {
                                icon: "pixel-calendar"
                                size: 13
                                tint: root.accentColor
                            }

                            Text {
                                text: (Qt.formatDate(root.now, "ddd") + " • " + Qt.formatDate(root.now, "dd MMM yyyy")).toUpperCase()
                                font.family: root.monoFontFamily
                                font.pixelSize: 11
                                font.bold: true
                                font.letterSpacing: 1.4
                                color: root.textPrimary
                            }

                            PixelIcon {
                                icon: "pixel-sparkles"
                                size: 13
                                tint: root.compBright
                            }
                        }
                    }
                }
            }

            // --- Center Auth Card Wrapper (avatar overlap + perched cat + card shadow) ---
            Item {
                id: authCardWrapper
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: root.compactMode ? 356 : 396
                implicitHeight: authCard.height + (root.compactMode ? 12 : 52)

                transform: Translate { id: cardShake }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: cardShake; property: "x"; from: 0; to: -14; duration: 40 }
                    NumberAnimation { target: cardShake; property: "x"; from: -14; to: 14; duration: 40 }
                    NumberAnimation { target: cardShake; property: "x"; from: 14; to: -10; duration: 40 }
                    NumberAnimation { target: cardShake; property: "x"; from: -10; to: 10; duration: 40 }
                    NumberAnimation { target: cardShake; property: "x"; from: 10; to: 0; duration: 40 }
                }

                // Hard-Offset Neo-Cartoon Card Shadow
                Rectangle {
                    x: authCard.x
                    y: authCard.y + root.cardShadowOffset
                    width: authCard.width
                    height: authCard.height
                    radius: authCard.radius
                    color: root.hardShadowColor
                    opacity: root.authOpacity
                }

                // Perched Pixel Cat sitting on top-left ridge of authCard
                Item {
                    id: pixelCatHolder
                    visible: root.showMascot && !root.compactMode
                    width: 34
                    height: 34
                    anchors.bottom: authCard.top
                    anchors.bottomMargin: -2
                    anchors.left: authCard.left
                    anchors.leftMargin: 32
                    z: 9

                    property real bobY: 0
                    property real hopY: 0
                    transform: Translate { y: pixelCatHolder.bobY + pixelCatHolder.hopY }

                    SequentialAnimation {
                        running: true
                        loops: Animation.Infinite
                        NumberAnimation { target: pixelCatHolder; property: "bobY"; from: 0; to: -2; duration: 1800; easing.type: Easing.InOutSine }
                        NumberAnimation { target: pixelCatHolder; property: "bobY"; from: -2; to: 0; duration: 1800; easing.type: Easing.InOutSine }
                    }

                    SequentialAnimation {
                        id: catHopAnim
                        NumberAnimation { target: pixelCatHolder; property: "hopY"; to: -8; duration: 90; easing.type: Easing.OutQuad }
                        NumberAnimation { target: pixelCatHolder; property: "hopY"; to: 0; duration: 140; easing.type: Easing.OutBounce }
                    }

                    PixelIcon {
                        x: 0
                        y: 2
                        icon: "pixel-cat"
                        size: 32
                        tint: root.hardShadowColor
                    }

                    PixelIcon {
                        x: 0
                        y: 0
                        icon: "pixel-cat"
                        size: 32
                        tint: root.isError ? root.dangerColor : root.accentBright
                    }
                }

                // Solid Opaque Neo-Cartoon Card Body
                Rectangle {
                    id: authCard
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: root.cardShadowOffset
                    height: authColumn.implicitHeight + (root.compactMode ? 30 : 78)
                    radius: root.compactMode ? 18 : 22
                    color: root.surface0
                    opacity: root.authOpacity
                    border.width: root.outlineWidth
                    border.color: root.isError
                        ? root.dangerColor
                        : (passwordField.activeFocus || usernameField.activeFocus ? root.outlineActive : root.outlineStrong)

                    Behavior on border.color {
                        ColorAnimation { duration: 140 }
                    }

                    // 4 Crisp 4x4 Pixel Corner Rivets
                    Rectangle { x: 12; y: 12; width: 4; height: 4; color: root.outlineStrong }
                    Rectangle { x: parent.width - 16; y: 12; width: 4; height: 4; color: root.outlineStrong }
                    Rectangle { x: 12; y: parent.height - 16; width: 4; height: 4; color: root.outlineStrong }
                    Rectangle { x: parent.width - 16; y: parent.height - 16; width: 4; height: 4; color: root.outlineStrong }

                    // 3-Heart Pixel HP Indicator in top-right interior of authCard
                    Row {
                        id: hpRow
                        visible: !root.compactMode
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.topMargin: 12
                        anchors.rightMargin: 22
                        spacing: 4

                        Repeater {
                            model: 3
                            delegate: Item {
                                required property int index
                                readonly property bool alive: (3 - root.failedAttempts) > index
                                width: 13
                                height: 15
                                opacity: alive ? 1.0 : 0.32

                                PixelIcon {
                                    x: 0
                                    y: 2
                                    icon: "pixel-heart"
                                    size: 13
                                    tint: root.hardShadowColor
                                }

                                PixelIcon {
                                    x: 0
                                    y: 0
                                    icon: "pixel-heart"
                                    size: 13
                                    tint: alive ? root.compBright : root.outlineSubtle
                                }
                            }
                        }
                    }
                }

                // Floating Circular Neo-Cartoon Avatar Overlapping Top Border
                Item {
                    id: avatarHolder
                    visible: !root.compactMode
                    width: 88
                    height: 92
                    anchors.horizontalCenter: authCard.horizontalCenter
                    anchors.verticalCenter: authCard.top
                    z: 10

                    property real floatY: -2.5
                    transform: Translate { y: avatarHolder.floatY }

                    SequentialAnimation {
                        running: true
                        loops: Animation.Infinite
                        NumberAnimation { target: avatarHolder; property: "floatY"; from: -2.5; to: 2.5; duration: 2800; easing.type: Easing.InOutSine }
                        NumberAnimation { target: avatarHolder; property: "floatY"; from: 2.5; to: -2.5; duration: 2800; easing.type: Easing.InOutSine }
                    }

                    // Hard-Offset Circular Shadow
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 3
                        width: 84
                        height: 84
                        radius: 42
                        color: root.hardShadowColor
                    }

                    // Chunky Neo-Cartoon Outer Avatar Frame
                    Rectangle {
                        anchors.centerIn: parent
                        width: 84
                        height: 84
                        radius: 42
                        color: root.surface0
                        border.width: root.outlineWidth
                        border.color: root.isError ? root.dangerColor : root.outlineActive
                    }

                    // Circular Avatar Image / Fallback
                    Rectangle {
                        id: avatarCircle
                        anchors.centerIn: parent
                        width: 76
                        height: 76
                        radius: 38
                        color: root.surface1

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
                            color: root.textPrimary
                        }
                    }

                    // Crisp Square-Rounded Pixel Sparkles Badge on Avatar
                    Rectangle {
                        width: 26
                        height: 26
                        radius: 8
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 1
                        anchors.bottomMargin: 4
                        color: root.isError ? root.dangerColor : root.accentColor
                        border.width: root.outlineWidth
                        border.color: root.surface0

                        PixelIcon {
                            anchors.centerIn: parent
                            icon: "pixel-sparkles"
                            size: 14
                            tint: root.surface0
                        }
                    }

                    // Cycle user when multiple users exist on system
                    MouseArea {
                        anchors.fill: parent
                        enabled: typeof userModel !== "undefined" && userModel.count > 1
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            if (typeof userModel !== "undefined" && userModel.count > 1) {
                                root.currentUserIndex = (root.currentUserIndex + 1) % userModel.count;
                                passwordField.text = "";
                                root.clearErrorAndRefill();
                                passwordField.forceActiveFocus();
                            }
                        }
                    }
                }

                // Inner Login Card Column
                ColumnLayout {
                    id: authColumn
                    anchors.left: authCard.left
                    anchors.right: authCard.right
                    anchors.bottom: authCard.bottom
                    anchors.leftMargin: 26
                    anchors.rightMargin: 26
                    anchors.bottomMargin: root.compactMode ? 14 : 20
                    spacing: root.compactMode ? 8 : 11

                    // User Name + Neo-Cartoon Greeting Pill
                    ColumnLayout {
                        visible: !root.compactMode
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 6

                        RowLayout {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 6

                            Text {
                                text: root.currentUserDisplay()
                                font.family: root.fontFamily
                                font.pixelSize: 18
                                font.bold: true
                                color: root.textPrimary
                                elide: Text.ElideRight
                            }

                            Rectangle {
                                visible: typeof userModel !== "undefined" && userModel.count > 1
                                Layout.preferredWidth: switchRow.implicitWidth + 10
                                Layout.preferredHeight: 20
                                radius: 6
                                color: root.surface1
                                border.width: 1
                                border.color: root.outlineSubtle

                                Row {
                                    id: switchRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    PixelIcon { icon: "pixel-user"; size: 11; tint: root.accentColor; anchors.verticalCenter: parent.verticalCenter }
                                    Text { text: (root.currentUserIndex + 1) + "/" + userModel.count; font.family: root.monoFontFamily; font.pixelSize: 9; font.bold: true; color: root.textMuted }
                                }
                            }
                        }

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredHeight: 26
                            Layout.preferredWidth: greetRow.implicitWidth + 20
                            radius: 13
                            color: root.surfaceAccentWarm
                            border.width: root.outlineWidth
                            border.color: root.outlineActive

                            Row {
                                id: greetRow
                                anchors.centerIn: parent
                                spacing: 6

                                PixelIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "pixel-sparkles"
                                    size: 12
                                    tint: root.accentBright
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.greetingText()
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.accentBright
                                }
                            }
                        }
                    }

                    // Manual Username Pill (shown when userModel is empty)
                    Rectangle {
                        visible: root.customUserMode
                        Layout.fillWidth: true
                        Layout.preferredHeight: 44
                        radius: 22
                        color: root.surface1
                        clip: true
                        border.width: root.outlineWidth
                        border.color: usernameField.activeFocus ? root.outlineActive : root.outlineSubtle

                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            color: Qt.rgba(0, 0, 0, 0.28)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 12
                            spacing: 8

                            PixelIcon {
                                icon: "pixel-user"
                                size: 15
                                tint: usernameField.activeFocus ? root.accentColor : root.textMuted
                            }

                            QQC2.TextField {
                                id: usernameField
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                placeholderText: "username…"
                                placeholderTextColor: root.textMuted
                                color: root.textPrimary
                                font.family: root.fontFamily
                                font.pixelSize: 13
                                background: null
                                onAccepted: passwordField.forceActiveFocus()
                            }
                        }
                    }

                    // Recessed Neo-Cartoon Password Pill
                    Rectangle {
                        id: passwordPill
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        Layout.preferredHeight: 50
                        radius: 25
                        color: root.surface1
                        clip: true
                        border.width: root.outlineWidth
                        border.color: root.isError
                            ? root.dangerColor
                            : (passwordField.activeFocus ? root.outlineActive : root.outlineSubtle)

                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        // Subtle recessed inner top shadow
                        Rectangle {
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: 2
                            color: Qt.rgba(0, 0, 0, 0.30)
                        }

                        // Hidden native password input for real PAM capture
                        QQC2.TextField {
                            id: passwordField
                            anchors.fill: parent
                            opacity: 0
                            focus: true
                            echoMode: TextInput.Password
                            enabled: !root.loggingIn
                            onTextChanged: {
                                if (text.length > 0 && root.isError) {
                                    root.isError = false;
                                    root.statusMessage = "";
                                }
                            }
                            onAccepted: root.submitLogin()
                            Keys.onPressed: (event) => {
                                root.updateCapsFromKeyEvent(event);
                                if (event.key === Qt.Key_Escape) {
                                    text = "";
                                    root.clearErrorAndRefill();
                                    event.accepted = true;
                                }
                            }
                        }

                        // Click anywhere inside pill to clear when populated, or focus
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                if (passwordField.activeFocus && passwordField.text.length > 0) {
                                    passwordField.text = "";
                                    root.clearErrorAndRefill();
                                }
                                passwordField.forceActiveFocus();
                            }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 7
                            spacing: 10

                            PixelIcon {
                                icon: "pixel-key"
                                size: 16
                                tint: root.isError
                                    ? root.dangerColor
                                    : (passwordField.activeFocus ? root.accentBright : root.textMuted)
                            }

                            // Password placeholder, pixel gems, or unlocking spinner state
                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                clip: true

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 7
                                    visible: passwordField.text.length === 0 && !root.loggingIn

                                    // Crisp blinking 6x14 pixel block cursor
                                    Rectangle {
                                        width: 6
                                        height: 14
                                        radius: 1
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: root.accentBright
                                        visible: passwordField.activeFocus
                                        opacity: root.colonOn ? 1.0 : 0.25
                                        Behavior on opacity { NumberAnimation { duration: 150 } }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "type secret password… ✿"
                                        font.family: root.fontFamily
                                        font.pixelSize: 13
                                        color: root.textMuted
                                        opacity: passwordField.activeFocus ? 0.92 : 0.65
                                    }
                                }

                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    visible: passwordField.text.length > 0 && !root.loggingIn

                                    Repeater {
                                        model: Math.min(passwordField.text.length, 20)
                                        delegate: Rectangle {
                                            id: gemDot
                                            required property int index
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 10
                                            height: 10
                                            radius: 2
                                            color: (index % 2 === 0) ? root.accentBright : root.compBright
                                            border.width: 1
                                            border.color: root.outlineContrast

                                            Component.onCompleted: gemPop.start()
                                            NumberAnimation {
                                                id: gemPop
                                                target: gemDot
                                                property: "scale"
                                                from: 0.25
                                                to: 1.0
                                                duration: 150
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                    }

                                    Rectangle {
                                        width: 6
                                        height: 14
                                        radius: 1
                                        anchors.verticalCenter: parent.verticalCenter
                                        color: root.accentBright
                                        visible: passwordField.activeFocus
                                        opacity: root.colonOn ? 1.0 : 0.25
                                        Behavior on opacity { NumberAnimation { duration: 150 } }
                                    }
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: root.loggingIn
                                    text: "unlocking… ✦"
                                    font.family: root.monoFontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    color: root.accentBright
                                }
                            }

                            // Push-Down Circular Pixel Submit Button (or Spinner)
                            Item {
                                Layout.preferredWidth: 34
                                Layout.preferredHeight: 37
                                Layout.alignment: Qt.AlignVCenter

                                PixelIcon {
                                    anchors.centerIn: parent
                                    icon: "pixel-refresh"
                                    size: 18
                                    tint: root.accentBright
                                    visible: root.loggingIn

                                    RotationAnimation on rotation {
                                        from: 0
                                        to: 360
                                        duration: 720
                                        loops: Animation.Infinite
                                        running: root.loggingIn
                                    }
                                }

                                PixelPushButton {
                                    anchors.fill: parent
                                    visible: !root.loggingIn
                                    shadowOffset: 3
                                    radius: 17
                                    active: passwordField.text.length > 0
                                    fillColor: root.surface2
                                    hoverFillColor: root.surface2
                                    borderColor: root.outlineSubtle
                                    hoverBorderColor: root.outlineActive
                                    onClicked: {
                                        if (passwordField.text.length > 0 || root.customUserMode)
                                            root.submitLogin();
                                        else
                                            passwordField.forceActiveFocus();
                                    }

                                    PixelIcon {
                                        anchors.centerIn: parent
                                        visible: passwordField.text.length > 0
                                        icon: "pixel-heart"
                                        size: 14
                                        tint: root.contrastOn(root.accentColor)
                                    }

                                    PixelIcon {
                                        anchors.centerIn: parent
                                        visible: passwordField.text.length === 0
                                        icon: "pixel-chevron-right"
                                        size: 14
                                        tint: root.textMuted
                                    }
                                }
                            }
                        }
                    }

                    // Caps Lock Warning Chip (appears cleanly when Caps Lock is detected)
                    Rectangle {
                        visible: root.capsLockOn
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredHeight: 24
                        Layout.preferredWidth: capsRow.implicitWidth + 16
                        radius: 12
                        color: root.surfaceDangerWarm
                        border.width: root.outlineWidth
                        border.color: root.dangerColor

                        Row {
                            id: capsRow
                            anchors.centerIn: parent
                            spacing: 6

                            PixelIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "pixel-warning"
                                size: 12
                                tint: root.dangerColor
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "CAPS LOCK IS ON"
                                font.family: root.monoFontFamily
                                font.pixelSize: 10
                                font.bold: true
                                font.letterSpacing: 0.8
                                color: root.dangerColor
                            }
                        }
                    }

                    // Keycap Hint Row / Status Badge
                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: root.statusMessage !== "" ? statusPill.implicitWidth : hintRow.implicitWidth
                        implicitHeight: 26

                        Rectangle {
                            id: statusPill
                            visible: root.statusMessage !== ""
                            anchors.centerIn: parent
                            height: 26
                            implicitWidth: statusInnerRow.implicitWidth + 20
                            width: implicitWidth
                            radius: 13
                            color: root.isError ? root.surfaceDangerWarm : root.surfaceAccentWarm
                            border.width: root.outlineWidth
                            border.color: root.isError ? root.dangerColor : root.outlineActive

                            Row {
                                id: statusInnerRow
                                anchors.centerIn: parent
                                spacing: 6

                                PixelIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: root.isError ? "pixel-warning" : "pixel-sparkles"
                                    size: 12
                                    tint: root.isError ? root.dangerColor : root.accentBright
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: root.statusMessage
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: root.isError ? root.dangerColor : root.accentBright
                                }
                            }
                        }

                        Row {
                            id: hintRow
                            visible: root.statusMessage === ""
                            anchors.centerIn: parent
                            spacing: 6

                            KeycapBadge { compact: true; accent: true; text: "Enter"; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "unlock"; font.family: root.fontFamily; font.pixelSize: 11; color: root.textMuted; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "•"; font.family: root.monoFontFamily; font.pixelSize: 11; color: root.outlineStrong; anchors.verticalCenter: parent.verticalCenter }
                            KeycapBadge { compact: true; text: "Esc"; anchors.verticalCenter: parent.verticalCenter }
                            Text { text: "clear"; font.family: root.fontFamily; font.pixelSize: 11; color: root.textMuted; anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
        }

        // Bottom-Left Compact Pixel Brand Pill
        Item {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 28
            height: 36 + root.pillShadowOffset
            width: brandRow.implicitWidth + 24

            Rectangle {
                x: 0
                y: root.pillShadowOffset
                width: parent.width
                height: 36
                radius: 18
                color: root.hardShadowColor
            }

            Rectangle {
                x: 0
                y: 0
                width: parent.width
                height: 36
                radius: 18
                color: root.surface0
                border.width: root.outlineWidth
                border.color: root.outlineStrong

                RowLayout {
                    id: brandRow
                    anchors.centerIn: parent
                    spacing: 8

                    PixelIcon {
                        icon: "pixel-ghost"
                        size: 15
                        tint: root.accentBright
                    }

                    Text {
                        text: "VEYRA OS"
                        font.family: root.monoFontFamily
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.4
                        color: root.textPrimary
                    }
                }
            }
        }

        // Bottom-Right Tactile Neo-Cartoon Power Dock
        Item {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.margins: 28
            height: 44 + root.pillShadowOffset
            width: powerRow.implicitWidth + 16

            Rectangle {
                x: 0
                y: root.pillShadowOffset
                width: parent.width
                height: 44
                radius: 18
                color: root.hardShadowColor
            }

            Rectangle {
                x: 0
                y: 0
                width: parent.width
                height: 44
                radius: 18
                color: root.surface0
                border.width: root.outlineWidth
                border.color: root.outlineStrong

                Row {
                    id: powerRow
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: [
                            { label: "Sleep", icon: "pixel-moon", action: "suspend", enabled: (typeof sddm !== "undefined") ? sddm.canSuspend : true, danger: false },
                            { label: "Reboot", icon: "pixel-reboot", action: "reboot", enabled: (typeof sddm !== "undefined") ? sddm.canReboot : true, danger: false },
                            { label: "Power Off", icon: "pixel-power", action: "poweroff", enabled: (typeof sddm !== "undefined") ? sddm.canPowerOff : true, danger: true }
                        ]

                        delegate: PixelPushButton {
                            id: pBtn
                            required property var modelData
                            height: 30 + 2
                            width: pContentRow.implicitWidth + 20
                            radius: 12
                            shadowOffset: 2
                            enabled: modelData.enabled
                            danger: modelData.danger
                            fillColor: modelData.danger ? root.surfaceDangerWarm : root.surface1
                            hoverFillColor: modelData.danger ? root.dangerColor : root.surfaceAccentWarm
                            borderColor: modelData.danger ? root.dangerColor : root.outlineSubtle
                            hoverBorderColor: modelData.danger ? root.outlineContrast : root.outlineActive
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

                            Row {
                                id: pContentRow
                                anchors.centerIn: parent
                                spacing: 6

                                PixelIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: pBtn.modelData.icon
                                    size: 13
                                    tint: pBtn.modelData.danger
                                        ? ((pBtn.enabled && pBtn.hovered) ? root.contrastOn(root.dangerColor) : root.dangerColor)
                                        : ((pBtn.enabled && pBtn.hovered) ? root.accentBright : root.textPrimary)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: pBtn.modelData.label
                                    font.family: root.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                    color: pBtn.modelData.danger
                                        ? ((pBtn.enabled && pBtn.hovered) ? root.contrastOn(root.dangerColor) : root.dangerColor)
                                        : ((pBtn.enabled && pBtn.hovered) ? root.textPrimary : root.textMuted)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
