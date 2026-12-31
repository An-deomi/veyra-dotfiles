import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Io
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services

Rectangle {
    id: itemRoot

    property var trayItem: null
    property int itemIndex: -1
    property int customHeight: SettingsService.barWidgetHeight
    property int iconSize: Constants.sizeSm
    property real contentOffsetY: 0
    readonly property string widgetId: itemIndex >= 0 ? ("systemTray_" + itemIndex) : ""
    readonly property bool isActive: (widgetId !== "" && AppState.isWidgetOpen(widgetId)) || (AppState.activeTrayItem === trayItem && AppState.activeWidget.startsWith("systemTray_"))
    readonly property bool isProtonVpn: {
        if (!trayItem)
            return false;
        const identity = [trayItem.id, trayItem.title, trayItem.iconName].filter(v => v !== undefined && v !== null).join(" ").toLowerCase();
        return identity.includes("proton.vpn") || identity.includes("protonvpn") || identity.includes("proton vpn") || identity.includes("pvpn-");
    }
    property bool protonConnected: false
    property bool protonStatusKnown: false
    property bool isHovered: mouseArea.containsMouse
    property bool isPressed: mouseArea.pressed
    readonly property string displayLabel: {
        if (!trayItem)
            return "";
        const tt = trayItem.tooltipTitle ? trayItem.tooltipTitle.toString().trim() : "";
        if (tt !== "")
            return tt;
        const t = trayItem.title ? trayItem.title.toString().trim() : "";
        if (t !== "")
            return t;
        const id = trayItem.id ? trayItem.id.toString().trim() : "";
        if (id !== "" && !id.startsWith("org.kde.StatusNotifier")) {
            let clean = id.replace(/_status_icon_\d+$/i, "").replace(/[-_]/g, " ");
            return clean.charAt(0).toUpperCase() + clean.slice(1);
        }
        return "";
    }

    function normalizeTraySource(raw) {
        if (raw === undefined || raw === null)
            return "";
        const s = raw.toString().trim();
        if (s === "")
            return "";
        if (s.startsWith("image://") || s.startsWith("file://"))
            return s;
        if (s.startsWith("/"))
            return "file://" + s;
        return "image://icon/" + s + "?fallback=false";
    }

    readonly property string primaryIconSource: {
        if (!trayItem)
            return "";
        if (isProtonVpn)
            return `${Quickshell.shellDir}/assets/${protonConnected ? "pixel-shield.svg" : "pixel-shield-off.svg"}`;
        try {
            // Prefer Quickshell's canonical resolved trayItem.icon first: it handles
            // custom IconThemePath, absolute file paths, AttentionIcon*, and IconPixmap
            // fallbacks automatically. Fall back to iconName only if icon is empty.
            const canonical = normalizeTraySource(trayItem.icon);
            if (canonical !== "")
                return canonical;
            return normalizeTraySource(trayItem.iconName);
        } catch (e) {
            return "";
        }
    }

    readonly property string secondaryIconSource: {
        if (!trayItem || isProtonVpn)
            return "";
        try {
            const fromName = normalizeTraySource(trayItem.iconName);
            if (fromName !== "" && fromName !== primaryIconSource)
                return fromName;
        } catch (e) {
        }
        return "";
    }

    property bool triedSecondarySource: false
    onPrimaryIconSourceChanged: triedSecondarySource = false

    signal clicked(var mouse)

    implicitHeight: customHeight
    implicitWidth: customHeight
    width: implicitWidth
    height: implicitHeight
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: implicitHeight
    Layout.alignment: Qt.AlignVCenter
    color: isActive ? Tokens.surfaceAccentWarm : (isHovered ? Tokens.surface1 : "transparent")
    radius: height / 2
    scale: isPressed ? 0.92 : (isHovered ? 1.05 : 1)

    SvgIcon {
        id: iconImage

        anchors.centerIn: parent
        anchors.verticalCenterOffset: itemRoot.contentOffsetY
        crisp: itemRoot.isProtonVpn
        iconSize: itemRoot.iconSize
        width: itemRoot.iconSize
        height: itemRoot.iconSize
        useOriginalColors: {
            if (!itemRoot.trayItem)
                return true;

            if (itemRoot.isProtonVpn)
                return false;

            const iconUrl = itemRoot.primaryIconSource.toLowerCase();
            let identifiers = [];
            if (itemRoot.trayItem.iconName !== undefined && itemRoot.trayItem.iconName !== null)
                identifiers.push(itemRoot.trayItem.iconName.toString().toLowerCase());
            if (itemRoot.trayItem.id !== undefined && itemRoot.trayItem.id !== null)
                identifiers.push(itemRoot.trayItem.id.toString().toLowerCase());
            if (itemRoot.trayItem.title !== undefined && itemRoot.trayItem.title !== null)
                identifiers.push(itemRoot.trayItem.title.toString().toLowerCase());

            const identString = identifiers.join(" ");

            // WARP ships white/gray monochrome tray PNGs: preserve connected vs
            // disconnected brightness on dark themes, tint on light themes for visibility.
            if (identString.includes("warp-taskbar") || identString.includes("/warp/"))
                return Theme.isDark;

            // Raw DBus IconPixmap (Electron/Chromium/Qt/GTK app icons like Antigravity,
            // Discord, Steam, Telegram, etc.) must keep original colors; tinting turns
            // full-bleed rounded-square app icons into blank monochrome blocks.
            if (iconUrl.startsWith("image://qsimage/"))
                return true;

            for (let i = 0; i < identifiers.length; i++) {
                let n = identifiers[i];
                if (n.endsWith("-symbolic") || n.endsWith("-panel") || n.endsWith("-indicator"))
                    return false;
            }

            const monoIcons = [
                "blueman", "nm-device", "network-wireless", "network-wired",
                "audio-volume", "microphone-sensitivity", "battery", "kdeconnect",
                "cbatticon", "indicator-sound", "indicator-bluetooth",
                "network-manager", "nm-applet", "fcitx", "ibus", "udiskie"
            ];
            for (let i = 0; i < monoIcons.length; i++) {
                if (identString.includes(monoIcons[i]))
                    return false;
            }

            // Default to original colors so third-party app tray icons (Antigravity,
            // Cachy-Update, Heroic, LocalSend, OBS, etc.) stay recognizable.
            return true;
        }
        iconColor: itemRoot.isProtonVpn && !itemRoot.protonConnected ? Tokens.textMuted : (itemRoot.isActive ? Tokens.accent : Tokens.textPrimary)
        flat: true
        icon: (itemRoot.triedSecondarySource && itemRoot.secondaryIconSource !== "")
            ? itemRoot.secondaryIconSource
            : itemRoot.primaryIconSource
        onStatusChanged: {
            if (status === Image.Error && !itemRoot.triedSecondarySource && itemRoot.secondaryIconSource !== "")
                itemRoot.triedSecondarySource = true;
        }

        Behavior on iconColor {
            ColorAnimation {
                duration: Constants.animFast
            }

        }

    }

    Process {
        id: protonStatusProc
        command: ["python3", Quickshell.shellDir + "/Scripts/system/protonvpn_status.py"]
        stdout: StdioCollector { id: protonStatusOutput }
        onExited: function(exitCode) {
            if (!itemRoot.isProtonVpn)
                return;
            if (exitCode === 0) {
                try {
                    const state = JSON.parse(protonStatusOutput.text || "{}");
                    itemRoot.protonConnected = state.connected === true;
                    itemRoot.protonStatusKnown = true;
                } catch (e) {
                    itemRoot.protonConnected = false;
                    itemRoot.protonStatusKnown = false;
                }
            } else {
                // Prefer a safe disconnected presentation when status cannot be verified.
                itemRoot.protonConnected = false;
                itemRoot.protonStatusKnown = false;
            }
        }
    }

    Timer {
        id: protonStatusTimer
        interval: 15000
        repeat: true
        running: itemRoot.isProtonVpn && itemRoot.visible && !AppState.screenLocked
        onTriggered: {
            if (!protonStatusProc.running)
                protonStatusProc.running = true;
        }
    }

    Component.onCompleted: {
        if (isProtonVpn)
            protonStatusProc.running = true;
    }

    onIsProtonVpnChanged: {
        if (isProtonVpn && !protonStatusProc.running)
            protonStatusProc.running = true;
        else if (!isProtonVpn)
            protonStatusTimer.stop();
    }

    SvgIcon {
        id: fallbackIcon
        anchors.centerIn: parent
        anchors.verticalCenterOffset: itemRoot.contentOffsetY
        iconSize: itemRoot.iconSize
        flat: true
        iconColor: itemRoot.isProtonVpn && !itemRoot.protonConnected ? Tokens.textMuted : (itemRoot.isActive ? Tokens.accent : Tokens.textPrimary)
        icon: itemRoot.isProtonVpn ? "pixel-shield" : "pixel-apps"
        crisp: true
        visible: !itemRoot.isProtonVpn && iconImage.status !== Image.Ready
    }

    MouseArea {
        id: mouseArea

        z: 10
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: (mouse) => {
            if (!itemRoot.trayItem)
                return ;

            if (mouse.button === Qt.LeftButton && !itemRoot.trayItem.onlyMenu)
                itemRoot.trayItem.activate();

            itemRoot.clicked(mouse);
        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animFast
        }

    }

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animFast
            easing.type: Easing.OutBack
        }

    }

}
