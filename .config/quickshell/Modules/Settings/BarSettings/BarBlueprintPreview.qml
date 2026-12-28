import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Components

// Interactive live mini-bar schematic mirroring Island capsules or Convex notches.
Rectangle {
    id: preview

    property string activeSlot: "left"
    property bool isIsland: false
    property string selectedWidgetId: ""

    signal slotSelected(string slotId)

    function iconForInstance(instanceId) {
        const base = BarWidgetRegistry.baseType(instanceId);
        const cfg = BarWidgetRegistry.resolvedConfig(instanceId, SettingsService.barWidgetConfigs);
        if (base === "custom_button" && String(cfg.icon || "").trim() !== "")
            return String(cfg.icon).trim();
        const meta = BarWidgetRegistry.metaFor(base);
        return meta ? meta.icon : "pixel-apps";
    }

    function shortLabelForInstance(instanceId) {
        const base = BarWidgetRegistry.baseType(instanceId);
        if (base === "control_center")
            return "CC";
        if (base === "active_window")
            return "Title";
        if (base === "auto_media")
            return "Auto";
        if (base === "workspaces")
            return "WS";
        if (base === "recording")
            return "Rec";
        if (base === "sysmon")
            return "Net";
        if (base === "spacer")
            return "Gap";
        return BarWidgetRegistry.displayName(instanceId, SettingsService.barWidgetConfigs);
    }

    Layout.fillWidth: true
    Layout.preferredHeight: 112
    implicitHeight: 112
    radius: Tokens.pixelMode ? 0 : Tokens.radiusLg
    antialiasing: !Tokens.pixelMode
    color: Tokens.surface0
    border.width: Tokens.outlineWidth
    border.color: Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle
    clip: true

    // Subtle desktop window hints at the bottom for spatial context
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 12
        opacity: 0.3

        Rectangle {
            width: 120
            height: 18
            radius: Tokens.pixelMode ? 0 : 4
            color: Tokens.surface2
            border.width: 1
            border.color: Tokens.outlineSubtle
        }

        Rectangle {
            width: 84
            height: 18
            radius: Tokens.pixelMode ? 0 : 4
            color: Tokens.surface2
            border.width: 1
            border.color: Tokens.outlineSubtle
        }
    }

    // Island Mode: 3 clickable capsules
    RowLayout {
        id: islandBlueprintRow

        visible: preview.isIsland
        anchors.top: parent.top
        anchors.topMargin: SettingsService.islandAttachment === "attached" ? 0 : 14
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Tokens.spaceLg
        anchors.rightMargin: Tokens.spaceLg
        spacing: Math.max(8, Math.min(20, SettingsService.islandGap))

        // Left Pill
        Item {
            readonly property bool selected: preview.activeSlot === "island_left"

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.preferredHeight: 62

            Rectangle {
                id: ilShadow

                visible: parent.selected
                x: Tokens.pixelMode ? 2 : 0
                y: 3
                width: parent.width
                height: 36
                radius: Tokens.pixelMode ? 0 : 18
                color: Tokens.hardShadowColor
            }

            Rectangle {
                width: parent.width
                height: 36
                radius: Tokens.pixelMode ? 0 : 18
                antialiasing: !Tokens.pixelMode
                color: parent.selected ? Tokens.surfaceAccentWarm : (ilMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                border.width: Tokens.outlineWidth
                border.color: parent.selected
                    ? Tokens.outlineActive
                    : (ilMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: (SettingsService.islandLeftWidgets || []).slice(0, 4)

                        delegate: Row {
                            required property string modelData
                            spacing: 3

                            SvgIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: preview.iconForInstance(parent.modelData)
                                iconSize: 12
                                iconColor: preview.activeSlot === "island_left" ? Tokens.accent : Tokens.textPrimary
                                flat: true
                            }

                            ThemedText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: preview.shortLabelForInstance(parent.modelData)
                                customSize: 10
                                font.weight: Font.DemiBold
                                color: Tokens.textPrimary
                            }
                        }
                    }

                    ThemedText {
                        visible: (SettingsService.islandLeftWidgets || []).length === 0
                        text: "Empty"
                        customSize: 10
                        color: Tokens.textMuted
                    }
                }

                MouseArea {
                    id: ilMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: preview.slotSelected("island_left")
                }
            }

            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 44
                text: "LEFT PILL"
                customSize: 9
                font.weight: Font.Bold
                color: parent.selected ? Tokens.accent : Tokens.textMuted
            }
        }

        // Center Island
        Item {
            readonly property bool selected: preview.activeSlot === "island_center"

            Layout.fillWidth: true
            Layout.preferredWidth: 1.45
            Layout.preferredHeight: 62

            Rectangle {
                visible: parent.selected
                x: Tokens.pixelMode ? 2 : 0
                y: 3
                width: parent.width
                height: 36
                radius: Tokens.pixelMode ? 0 : 18
                color: Tokens.hardShadowColor
            }

            Rectangle {
                width: parent.width
                height: 36
                radius: Tokens.pixelMode ? 0 : 18
                antialiasing: !Tokens.pixelMode
                color: parent.selected ? Tokens.surfaceAccentWarm : (icMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                border.width: Tokens.outlineWidth
                border.color: parent.selected
                    ? Tokens.outlineActive
                    : (icMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    SvgIcon {
                        visible: SettingsService.islandCenterWidget !== "workspaces"
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "pixel-timer"
                        iconSize: 12
                        iconColor: preview.activeSlot === "island_center" ? Tokens.accent : Tokens.textPrimary
                        flat: true
                    }

                    ThemedText {
                        visible: SettingsService.islandCenterWidget !== "workspaces"
                        anchors.verticalCenter: parent.verticalCenter
                        text: "12:34"
                        customSize: 10
                        font.family: Tokens.displayFontFamily
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                    }

                    Rectangle {
                        visible: SettingsService.islandCenterWidget === "clock_workspaces"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 1
                        height: 12
                        color: Tokens.outlineStrong
                    }

                    Row {
                        visible: SettingsService.islandCenterWidget !== "clock"
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 3

                        Rectangle {
                            width: 10
                            height: 5
                            radius: Tokens.pixelMode ? 0 : 2.5
                            color: Tokens.accent
                        }

                        Rectangle {
                            width: 5
                            height: 5
                            radius: Tokens.pixelMode ? 0 : 2.5
                            color: Tokens.textMuted
                        }

                        Rectangle {
                            width: 5
                            height: 5
                            radius: Tokens.pixelMode ? 0 : 2.5
                            color: Tokens.textMuted
                        }
                    }
                }

                MouseArea {
                    id: icMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: preview.slotSelected("island_center")
                }
            }

            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 44
                text: "CENTER ISLAND"
                customSize: 9
                font.weight: Font.Bold
                color: parent.selected ? Tokens.accent : Tokens.textMuted
            }
        }

        // Right Pill
        Item {
            readonly property bool selected: preview.activeSlot === "island_right"

            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.preferredHeight: 62

            Rectangle {
                visible: parent.selected
                x: Tokens.pixelMode ? 2 : 0
                y: 3
                width: parent.width
                height: 36
                radius: Tokens.pixelMode ? 0 : 18
                color: Tokens.hardShadowColor
            }

            Rectangle {
                width: parent.width
                height: 36
                radius: Tokens.pixelMode ? 0 : 18
                antialiasing: !Tokens.pixelMode
                color: parent.selected ? Tokens.surfaceAccentWarm : (irMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                border.width: Tokens.outlineWidth
                border.color: parent.selected
                    ? Tokens.outlineActive
                    : (irMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: (SettingsService.islandRightWidgets || []).slice(0, 4)

                        delegate: Row {
                            required property string modelData
                            spacing: 3

                            SvgIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: preview.iconForInstance(parent.modelData)
                                iconSize: 12
                                iconColor: preview.activeSlot === "island_right" ? Tokens.accent : Tokens.textPrimary
                                flat: true
                            }

                            ThemedText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: preview.shortLabelForInstance(parent.modelData)
                                customSize: 10
                                font.weight: Font.DemiBold
                                color: Tokens.textPrimary
                            }
                        }
                    }

                    ThemedText {
                        visible: (SettingsService.islandRightWidgets || []).length === 0
                        text: "Empty"
                        customSize: 10
                        color: Tokens.textMuted
                    }
                }

                MouseArea {
                    id: irMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: preview.slotSelected("island_right")
                }
            }

            ThemedText {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 44
                text: "RIGHT PILL"
                customSize: 9
                font.weight: Font.Bold
                color: parent.selected ? Tokens.accent : Tokens.textMuted
            }
        }
    }

    // Convex Mode: 3 sculpted top notches connected by a thin top bezel strip
    Item {
        visible: !preview.isIsland
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 76

        // Thin top bezel bar
        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 8
            color: Tokens.surface2
        }

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 8
            anchors.left: parent.left
            anchors.right: parent.right
            height: Tokens.pixelMode ? 2 : 1
            color: Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle
        }

        RowLayout {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Tokens.spaceMd
            anchors.rightMargin: Tokens.spaceMd
            spacing: Tokens.spaceLg

            // Left Notch
            Item {
                readonly property bool selected: preview.activeSlot === "left"

                Layout.fillWidth: true
                Layout.preferredWidth: 1.05
                Layout.preferredHeight: 62

                Rectangle {
                    visible: parent.selected
                    x: Tokens.pixelMode ? 2 : 0
                    y: 3
                    width: parent.width
                    height: 36
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    width: parent.width
                    height: 36
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                    antialiasing: !Tokens.pixelMode
                    color: parent.selected ? Tokens.surfaceAccentWarm : (clMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: parent.selected
                        ? Tokens.outlineActive
                        : (clMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                    // Flatten top edge into the bezel bar without erasing side borders
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: parent.border.width
                        anchors.rightMargin: parent.border.width
                        height: 10
                        color: parent.color
                    }

                    Row {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 2
                        spacing: 6

                        Repeater {
                            model: (SettingsService.barWidgetsLeft || []).slice(0, 4)

                            delegate: Row {
                                required property string modelData
                                spacing: 3

                                SvgIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: preview.iconForInstance(parent.modelData)
                                    iconSize: 12
                                    iconColor: preview.activeSlot === "left" ? Tokens.accent : Tokens.textPrimary
                                    flat: true
                                }

                                ThemedText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: preview.shortLabelForInstance(parent.modelData)
                                    customSize: 10
                                    font.weight: Font.DemiBold
                                    color: Tokens.textPrimary
                                }
                            }
                        }

                        ThemedText {
                            visible: (SettingsService.barWidgetsLeft || []).length === 0
                            text: "Empty"
                            customSize: 10
                            color: Tokens.textMuted
                        }
                    }

                    MouseArea {
                        id: clMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: preview.slotSelected("left")
                    }
                }

                ThemedText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 44
                    text: "LEFT NOTCH"
                    customSize: 9
                    font.weight: Font.Bold
                    color: parent.selected ? Tokens.accent : Tokens.textMuted
                }
            }

            // Center Notch
            Item {
                readonly property bool selected: preview.activeSlot === "center"

                Layout.fillWidth: true
                Layout.preferredWidth: 1.25
                Layout.preferredHeight: 68

                Rectangle {
                    visible: parent.selected
                    x: Tokens.pixelMode ? 2 : 0
                    y: 3
                    width: parent.width
                    height: 40
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    width: parent.width
                    height: 40
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                    antialiasing: !Tokens.pixelMode
                    color: parent.selected ? Tokens.surfaceAccentWarm : (ccMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: parent.selected
                        ? Tokens.outlineActive
                        : (ccMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: parent.border.width
                        anchors.rightMargin: parent.border.width
                        height: 10
                        color: parent.color
                    }

                    Row {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 2
                        spacing: 6

                        Repeater {
                            model: (SettingsService.barWidgetsCenter || []).slice(0, 4)

                            delegate: Row {
                                required property string modelData
                                required property int index
                                spacing: 6

                                Rectangle {
                                    visible: index > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 1
                                    height: 12
                                    color: Tokens.outlineStrong
                                }

                                Row {
                                    spacing: 3

                                    SvgIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        icon: preview.iconForInstance(parent.parent.modelData)
                                        iconSize: 12
                                        iconColor: preview.activeSlot === "center" ? Tokens.accent : Tokens.textPrimary
                                        flat: true
                                    }

                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: preview.shortLabelForInstance(parent.parent.modelData)
                                        customSize: 10
                                        font.weight: Font.DemiBold
                                        color: Tokens.textPrimary
                                    }
                                }
                            }
                        }

                        ThemedText {
                            visible: (SettingsService.barWidgetsCenter || []).length === 0
                            text: "Empty"
                            customSize: 10
                            color: Tokens.textMuted
                        }
                    }

                    MouseArea {
                        id: ccMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: preview.slotSelected("center")
                    }
                }

                ThemedText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 48
                    text: "CENTER NOTCH"
                    customSize: 9
                    font.weight: Font.Bold
                    color: parent.selected ? Tokens.accent : Tokens.textMuted
                }
            }

            // Right Notch
            Item {
                readonly property bool selected: preview.activeSlot === "right"

                Layout.fillWidth: true
                Layout.preferredWidth: 1.05
                Layout.preferredHeight: 62

                Rectangle {
                    visible: parent.selected
                    x: Tokens.pixelMode ? 2 : 0
                    y: 3
                    width: parent.width
                    height: 36
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    width: parent.width
                    height: 36
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                    antialiasing: !Tokens.pixelMode
                    color: parent.selected ? Tokens.surfaceAccentWarm : (crMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: parent.selected
                        ? Tokens.outlineActive
                        : (crMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: parent.border.width
                        anchors.rightMargin: parent.border.width
                        height: 10
                        color: parent.color
                    }

                    Row {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: 2
                        spacing: 6

                        Repeater {
                            model: (SettingsService.barWidgetsRight || []).slice(0, 4)

                            delegate: Row {
                                required property string modelData
                                spacing: 3

                                SvgIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: preview.iconForInstance(parent.modelData)
                                    iconSize: 12
                                    iconColor: preview.activeSlot === "right" ? Tokens.accent : Tokens.textPrimary
                                    flat: true
                                }

                                ThemedText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: preview.shortLabelForInstance(parent.modelData)
                                    customSize: 10
                                    font.weight: Font.DemiBold
                                    color: Tokens.textPrimary
                                }
                            }
                        }

                        ThemedText {
                            visible: (SettingsService.barWidgetsRight || []).length === 0
                            text: "Empty"
                            customSize: 10
                            color: Tokens.textMuted
                        }
                    }

                    MouseArea {
                        id: crMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: preview.slotSelected("right")
                    }
                }

                ThemedText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 44
                    text: "RIGHT NOTCH"
                    customSize: 9
                    font.weight: Font.Bold
                    color: parent.selected ? Tokens.accent : Tokens.textMuted
                }
            }
        }
    }
}
