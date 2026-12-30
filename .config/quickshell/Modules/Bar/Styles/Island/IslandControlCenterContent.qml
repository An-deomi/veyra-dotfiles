import QtQuick
import QtQuick.Layouts
import Quickshell.Services.SystemTray
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Widgets.SystemTray as TrayModule
import qs.Modules.ControlCenter as ControlCenterModule

ColumnLayout {
    id: root

    property var widget: null
    property var notificationService: null
    property var activeTrayItem: null
    onVisibleChanged: {
        if (!visible)
            activeTrayItem = null;
    }
    spacing: Constants.sizeSm
    implicitWidth: Math.max(420, trayHeader.implicitWidth, activeTrayItem ? (trayMenuLoader.item ? trayMenuLoader.item.implicitWidth : 340) : controlCenter.implicitWidth)
    implicitHeight: (trayHeader.visible ? trayHeader.implicitHeight + spacing : 0) + (activeTrayItem ? (menuHeader.implicitHeight + spacing + (trayMenuLoader.item ? trayMenuLoader.item.implicitHeight : 380)) : controlCenter.implicitHeight)

    RowLayout {
        id: trayHeader
        visible: root.activeTrayItem === null && (trayRepeater.count > 0 || SystemInfoService.hasBattery)
        Layout.fillWidth: true
        spacing: Constants.sizeSm

        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignVCenter

            ThemedText {
                text: "CONTROL CENTER"
                customSize: 10
                font.family: Tokens.displayFontFamily
                font.bold: true
                font.letterSpacing: 0.9
                color: Tokens.textMuted
            }

            Rectangle {
                visible: SystemInfoService.hasBattery
                implicitWidth: batBadgeText.implicitWidth + 10
                implicitHeight: 18
                radius: Tokens.radiusXs
                color: Tokens.surface0
                border.width: 1
                border.color: Tokens.outlineSubtle

                ThemedText {
                    id: batBadgeText
                    anchors.centerIn: parent
                    text: SystemInfoService.batteryPercentage + (SystemInfoService.batteryStatus === "Charging" ? " ⚡" : "")
                    customSize: 9
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Tokens.textPrimary
                }
            }
        }

        Item { Layout.fillWidth: true; implicitWidth: 8; implicitHeight: 1 }

        Item {
            id: trayHost
            readonly property int iconHeight: Math.min(30, Math.round(22 * SettingsService.trayScale))
            readonly property int iconSpacing: Constants.sizeXs
            readonly property int visibleTrayCount: {
                let count = 0;
                const items = SystemTray.items && SystemTray.items.values ? SystemTray.items.values : [];
                for (let i = 0; i < items.length; i++) {
                    if (!SettingsService.isTrayItemHidden(items[i]))
                        count += 1;
                }
                return count;
            }
            implicitWidth: visibleTrayCount > 0 ? visibleTrayCount * iconHeight + (visibleTrayCount - 1) * iconSpacing : 0
            implicitHeight: iconHeight
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight
            Layout.alignment: Qt.AlignVCenter

            Row {
                anchors.fill: parent
                spacing: trayHost.iconSpacing
                visible: trayHost.visibleTrayCount > 0
                Repeater {
                    id: trayRepeater
                    model: SystemTray.items
                    delegate: TrayModule.TrayItem {
                        readonly property bool hiddenByUser: SettingsService.isTrayItemHidden(modelData)

                        visible: !hiddenByUser
                        trayItem: modelData
                        itemIndex: index
                        customHeight: trayHost.iconHeight
                        iconSize: Math.min(Math.round(16 * SettingsService.trayScale), trayHost.iconHeight - 4)
                        onClicked: (mouse) => {
                            const openMenu = mouse.button === Qt.RightButton || (mouse.button === Qt.LeftButton && modelData.onlyMenu)
                            if (openMenu)
                                root.activeTrayItem = modelData
                            else
                                root.activeTrayItem = null
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        id: menuHeader
        visible: root.activeTrayItem !== null
        Layout.fillWidth: true
        spacing: Constants.sizeSm
        Item {
            width: Constants.sizeXl
            height: Constants.sizeXl
            SvgIcon {
                anchors.centerIn: parent
                icon: "pixel-chevron-left"
                iconSize: Constants.sizeLg
                iconColor: backHover.hovered ? Theme.accent : Theme.muted
                flat: true
                HoverHandler { id: backHover }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.activeTrayItem = null
            }
        }
        ThemedText {
            text: root.activeTrayItem && root.activeTrayItem.title ? root.activeTrayItem.title.toString() : "System tray menu"
            customSize: Constants.sizeMd
            font.bold: true
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
    }

    Loader {
        id: trayMenuLoader

        active: root.activeTrayItem !== null
        visible: active
        Layout.fillWidth: true

        sourceComponent: Component {
            TrayModule.TrayMenu {
                implicitWidth: 340
                maxContentHeight: 380
                menuHandle: root.activeTrayItem ? root.activeTrayItem.menu : null
                title: (root.activeTrayItem && root.activeTrayItem.title && root.activeTrayItem.title.toString().trim() !== "") ? root.activeTrayItem.title.toString().trim() : "Menu"
                onMenuHandleChanged: resetToRoot()
                onCloseRequested: root.activeTrayItem = null
                onBackRequested: root.activeTrayItem = null
            }
        }
    }

    ControlCenterModule.ControlCenterContent {
        id: controlCenter
        widget: root.widget
        notificationService: root.notificationService
        visible: root.activeTrayItem === null
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
