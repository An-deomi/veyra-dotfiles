import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

// Sticky Neo-Cartoon segmented pill tab bar for multi-section Settings pages.
Item {
    id: root

    // Array of single-line objects: [{ id: "...", label: "...", icon: "...", badge: "..." }]
    property var tabs: []
    property string currentTab: ""

    signal tabSelected(string tabId)

    Layout.fillWidth: true
    Layout.fillHeight: false
    implicitHeight: trackRect.implicitHeight

    Rectangle {
        id: trackRect

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        implicitHeight: 48
        radius: Tokens.radiusLg
        color: Tokens.surface0
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineSubtle

        RowLayout {
            anchors.fill: parent
            anchors.margins: 5
            spacing: 6

            Repeater {
                model: root.tabs

                delegate: Item {
                    id: tabSlot

                    required property var modelData
                    readonly property bool isActive: root.currentTab === String(modelData.id || "")

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 36
                    Layout.maximumHeight: 36
                    Layout.fillHeight: false

                    // Solid hard-offset shadow on active/hovered pill
                    Rectangle {
                        z: 0
                        visible: tabSlot.isActive || tabMouse.containsMouse
                        x: 0
                        y: Tokens.buttonShadowOffset
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: Tokens.hardShadowColor
                    }

                    // Push-down Neo-Cartoon pill face
                    Rectangle {
                        z: 1
                        x: 0
                        y: tabMouse.pressed ? Tokens.pressShiftY : 0
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                        radius: Tokens.radiusMd
                        color: tabSlot.isActive
                            ? Tokens.accent
                            : (tabMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1)
                        border.width: Tokens.outlineWidth
                        border.color: tabSlot.isActive
                            ? Tokens.outlineContrast
                            : (tabMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)

                        Behavior on y {
                            NumberAnimation {
                                duration: Tokens.pressDuration
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on color {
                            ColorAnimation { duration: Tokens.animFast }
                        }

                        Behavior on border.color {
                            ColorAnimation { duration: Tokens.animFast }
                        }

                        RowLayout {
                            id: pillContentRow

                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            Item {
                                Layout.fillWidth: true
                            }

                            SvgIcon {
                                visible: String(tabSlot.modelData.icon || "") !== ""
                                icon: String(tabSlot.modelData.icon || "")
                                crisp: icon.startsWith("pixel-")
                                iconSize: 14
                                flat: true
                                iconColor: tabSlot.isActive
                                    ? Tokens.surface0
                                    : (tabMouse.containsMouse ? Tokens.accent : Tokens.textMuted)
                                Layout.alignment: Qt.AlignVCenter
                            }

                            ThemedText {
                                text: String(tabSlot.modelData.label || "")
                                customSize: Constants.sizeXs + 2
                                font.weight: tabSlot.isActive ? Font.Bold : Font.DemiBold
                                color: tabSlot.isActive
                                    ? Tokens.surface0
                                    : (tabMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                                elide: Text.ElideRight
                                Layout.maximumWidth: Math.max(0, pillContentRow.width - 36)
                                Layout.alignment: Qt.AlignVCenter
                            }

                            Rectangle {
                                visible: String(tabSlot.modelData.badge || "") !== ""
                                implicitWidth: badgeText.implicitWidth + 10
                                implicitHeight: 16
                                radius: Tokens.radiusXs
                                color: tabSlot.isActive ? Tokens.surface0 : Tokens.surface2
                                border.width: 1
                                border.color: tabSlot.isActive ? Tokens.outlineContrast : Tokens.outlineSubtle
                                Layout.alignment: Qt.AlignVCenter

                                ThemedText {
                                    id: badgeText

                                    anchors.centerIn: parent
                                    text: String(tabSlot.modelData.badge || "")
                                    customSize: 9
                                    font.bold: true
                                    font.features: ({ "tnum": 1 })
                                    color: tabSlot.isActive ? Tokens.accent : Tokens.textMuted
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // Stationary hitbox
                    MouseArea {
                        id: tabMouse

                        z: 2
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!tabSlot.isActive)
                                root.tabSelected(String(tabSlot.modelData.id || ""));
                        }
                    }
                }
            }
        }
    }
}
