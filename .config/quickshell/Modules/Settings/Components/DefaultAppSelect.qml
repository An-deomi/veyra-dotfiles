import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property var pageRoot: null
    property string role: ""
    property string label: ""
    property string description: ""
    property string iconName: "pixel-apps"

    Layout.fillWidth: true
    implicitHeight: Math.max(82, rowLayout.implicitHeight + Constants.sizeSm * 2) + 2
    implicitWidth: 420

    function syncIndex() {
        if (!pageRoot || !appSelect)
            return;
        const options = pageRoot.optionsFor(role);
        const selected = pageRoot.currentFor(role);
        const index = options.indexOf(selected);
        appSelect.currentIndex = index >= 0 ? index : 0;
    }

    Rectangle {
        x: 0
        y: 2
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusMd
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: card
        x: 0
        y: 0
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusMd
        color: rowHover.hovered ? Tokens.surfaceAccentWarm : Tokens.surface1
        border.width: Tokens.outlineWidth
        border.color: rowHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

        Behavior on color {
            enabled: HyprlandService.enableAnimations
            ColorAnimation { duration: Constants.animFast }
        }
        Behavior on border.color {
            enabled: HyprlandService.enableAnimations
            ColorAnimation { duration: Constants.animFast }
        }
    }

    HoverHandler {
        id: rowHover
    }

    RowLayout {
        id: rowLayout
        anchors.fill: parent
        anchors.leftMargin: Constants.sizeMd
        anchors.rightMargin: Constants.sizeMd
        anchors.topMargin: Constants.sizeSm
        anchors.bottomMargin: Constants.sizeSm + 2
        spacing: Constants.sizeMd

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: Tokens.radiusSm
            color: rowHover.hovered ? Tokens.surfaceAccentStrong : Tokens.surface2
            border.width: Tokens.outlineWidth
            border.color: rowHover.hovered ? Tokens.outlineActive : Tokens.outlineSubtle

            Behavior on color { ColorAnimation { duration: Constants.animFast } }
            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

            SvgIcon {
                anchors.centerIn: parent
                icon: root.iconName
                iconSize: 18
                iconColor: rowHover.hovered ? Tokens.accent : Tokens.textMuted
                flat: true

                Behavior on iconColor { ColorAnimation { duration: Constants.animFast } }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 70
            Layout.alignment: Qt.AlignVCenter
            spacing: 3

            ThemedText {
                Layout.fillWidth: true
                text: root.label
                color: Theme.fg
                customSize: Constants.sizeSm
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            ThemedText {
                Layout.fillWidth: true
                text: root.description
                color: Theme.muted
                customSize: Constants.sizeXs + 2
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
            }
        }

        ThemedSelect {
            id: appSelect
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 230
            Layout.minimumWidth: 170
            Layout.maximumWidth: 260
            label: ""
            description: ""
            comboWidth: Math.max(135, width - Constants.sizeLg * 2)
            model: root.pageRoot ? root.pageRoot.optionsFor(root.role) : ["__none__"]
            textMap: root.pageRoot ? root.pageRoot.namesFor(root.role) : ({"__none__": "Loading apps…"})
            onActivated: (index) => {
                if (!root.pageRoot)
                    return;
                const options = root.pageRoot.optionsFor(root.role);
                const selected = options[index];
                if (selected !== undefined && selected !== "__none__")
                    root.pageRoot.chooseApp(root.role, selected);
            }
            Component.onCompleted: root.syncIndex()
            onModelChanged: root.syncIndex()
        }
    }

    Connections {
        target: root.pageRoot
        ignoreUnknownSignals: true
        function onAppInfoChanged() { root.syncIndex(); }
    }

    Connections {
        target: SettingsService
        function onDefaultTerminalCommandChanged() { if (root.role === "terminal") root.syncIndex(); }
        function onDefaultBrowserAppIdChanged() { if (root.role === "browser") root.syncIndex(); }
        function onDefaultCodingAppIdChanged() { if (root.role === "coding") root.syncIndex(); }
        function onDefaultFileManagerAppIdChanged() { if (root.role === "fileManager") root.syncIndex(); }
        function onDefaultTextEditorAppIdChanged() { if (root.role === "textEditor") root.syncIndex(); }
        function onDefaultImageViewerAppIdChanged() { if (root.role === "imageViewer") root.syncIndex(); }
        function onDefaultVideoPlayerAppIdChanged() { if (root.role === "videoPlayer") root.syncIndex(); }
        function onDefaultMusicPlayerAppIdChanged() { if (root.role === "musicPlayer") root.syncIndex(); }
        function onDefaultPdfViewerAppIdChanged() { if (root.role === "pdfViewer") root.syncIndex(); }
    }
}
