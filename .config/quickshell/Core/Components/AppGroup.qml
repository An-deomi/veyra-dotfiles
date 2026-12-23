import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

Card {
    id: root

    property string title: ""
    property string subtitle: ""
    property string icon: ""
    property string badge: ""
    // Concise live state shown on the header (ideal when sections start collapsed).
    property string summary: ""
    property bool showDividers: true
    // Gap around each divider. Kept as one value so dividers stay aligned.
    property int rowGap: Constants.sizeLg
    property int columns: 1
    // Titled groups fold like folders by default; pages can set collapsible: false.
    property bool collapsible: root.title !== ""
    property bool expanded: !root.collapsible
    property bool showReset: false
    property bool flat: false
    property bool showBadge: false
    property bool advancedOnly: false
    default property alias groupContent: contentLayout.data

    function resetAll() {
        for (let i = 0; i < contentLayout.children.length; i++) {
            let child = contentLayout.children[i];
            if (child && typeof child.resetToDefault === "function")
                child.resetToDefault();
        }
    }

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    visible: !root.advancedOnly || SettingsService.settingsAdvancedMode
    contentPadding: root.flat ? 0 : (root.collapsible && !root.expanded ? Constants.sizeMd : Constants.sizeLg)
    cardRadius: Tokens.radiusLg
    useBorder: !root.flat
    useShadow: !root.flat
    shadowOffset: Tokens.cardShadowOffset
    borderColor: (root.collapsible && root.expanded)
        ? Tokens.outlineStrong
        : (headerMouse.containsMouse && root.collapsible ? Tokens.outlineActive : Tokens.outlineSubtle)
    backgroundColor: root.flat ? "transparent" : Tokens.surface1

    ColumnLayout {
        id: mainLayout

        width: parent.width
        spacing: (!root.collapsible || root.expanded) ? Constants.sizeMd : 0

        Behavior on spacing {
            NumberAnimation {
                duration: Constants.animNormal
                easing.type: Easing.OutCubic
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: headerRow.implicitHeight + (root.collapsible ? Constants.sizeXs * 2 : 0)
            radius: Tokens.radiusMd
            color: root.collapsible && headerMouse.containsMouse ? Tokens.surface2 : "transparent"
            visible: root.title !== ""

            Behavior on color {
                ColorAnimation { duration: Constants.animFast }
            }

            // Stationary header hitbox behind action buttons
            MouseArea {
                id: headerMouse

                z: 0
                anchors.fill: parent
                enabled: root.collapsible
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: root.expanded = !root.expanded
            }

            RowLayout {
                id: headerRow

                z: 1
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: root.collapsible ? Constants.sizeXs : 0
                anchors.rightMargin: root.collapsible ? Constants.sizeXs : 0
                spacing: Constants.sizeSm

                Rectangle {
                    readonly property bool chipActive: !root.collapsible || root.expanded

                    visible: root.icon !== "" && root.icon !== "ghost"
                    Layout.preferredWidth: 32
                    Layout.preferredHeight: 32
                    radius: Tokens.radiusSm
                    color: chipActive ? Tokens.surfaceAccentWarm : Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: chipActive ? Tokens.outlineActive : Tokens.outlineSubtle

                    Behavior on color {
                        ColorAnimation { duration: Constants.animFast }
                    }

                    Behavior on border.color {
                        ColorAnimation { duration: Constants.animFast }
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.icon
                        crisp: icon.startsWith("pixel-")
                        iconSize: 15
                        iconColor: parent.chipActive
                            ? Tokens.accent
                            : (headerMouse.containsMouse ? Tokens.textPrimary : Tokens.textMuted)
                        flat: true

                        Behavior on iconColor {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 1

                    ThemedText {
                        text: root.title
                        customSize: Constants.sizeMd
                        font.family: Tokens.displayFontFamily
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    ThemedText {
                        visible: root.subtitle !== ""
                        text: root.subtitle
                        customSize: Constants.sizeXs
                        color: Tokens.textMuted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    visible: root.summary !== "" && (!root.collapsible || !root.expanded)
                    radius: Tokens.radiusSm
                    implicitWidth: Math.min(240, summaryLabel.implicitWidth + Constants.sizeSm * 2)
                    implicitHeight: 24
                    color: Tokens.surface2
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: summaryLabel

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - Constants.sizeSm * 2)
                        text: root.summary
                        customSize: Constants.sizeXs + 1
                        font.family: Tokens.displayFontFamily
                        color: Tokens.textMuted
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        font.features: ({ "tnum": 1 })
                    }
                }

                SvgIconButton {
                    visible: root.showReset
                    icon: "pixel-refresh"
                    crisp: true
                    iconSize: Constants.sizeSm
                    iconColor: Tokens.textMuted
                    hoverColor: Tokens.accent
                    flat: true
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: root.resetAll()
                }

                Rectangle {
                    visible: root.showBadge && root.badge !== ""
                    radius: Tokens.radiusSm
                    implicitWidth: badgeLabel.implicitWidth + Constants.sizeSm * 2 + 2
                    implicitHeight: 22
                    color: Tokens.surfaceAccentWarm
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    ThemedText {
                        id: badgeLabel

                        anchors.centerIn: parent
                        text: root.badge
                        customSize: Constants.sizeXs + 1
                        font.family: Tokens.displayFontFamily
                        color: Tokens.accent
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                    }
                }

                SvgIcon {
                    visible: root.collapsible
                    icon: "pixel-chevron-down"
                    crisp: true
                    iconSize: 15
                    flat: true
                    iconColor: headerMouse.containsMouse ? Tokens.accent : Tokens.textMuted
                    rotation: root.expanded ? 0 : -90
                    Layout.alignment: Qt.AlignVCenter

                    Behavior on rotation {
                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on iconColor {
                        ColorAnimation { duration: Constants.animFast }
                    }
                }
            }
        }

        Rectangle {
            visible: !root.flat && root.title !== "" && (!root.collapsible || root.expanded)
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Tokens.outlineWidth
            radius: 1
            color: Tokens.outlineSubtle
        }

        Item {
            id: bodyDrawer

            readonly property bool isOpen: !root.collapsible || root.expanded

            Layout.fillWidth: true
            Layout.preferredHeight: isOpen ? contentLayout.implicitHeight : 0
            implicitHeight: Layout.preferredHeight
            clip: true
            opacity: isOpen ? 1 : 0
            visible: Layout.preferredHeight > 0.5 || isOpen

            Behavior on Layout.preferredHeight {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animFast
                    easing.type: Easing.OutCubic
                }
            }

            GridLayout {
                id: contentLayout

                anchors.left: parent.left
                anchors.right: parent.right
                y: bodyDrawer.isOpen ? 0 : -8
                columns: Math.max(1, root.columns)
                columnSpacing: Constants.sizeMd
                rowSpacing: root.columns > 1 ? Constants.sizeMd : root.rowGap

                Behavior on y {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Repeater {
                model: contentLayout.children.length

                Divider {
                    property var targetChild: contentLayout.children[index]

                    width: parent.width
                    y: targetChild ? contentLayout.y + targetChild.y + targetChild.height + ((root.rowGap - 1) / 2) : 0
                    visible: {
                        if (!root.showDividers || root.columns > 1)
                            return false;

                        if (!targetChild || !targetChild.visible || ('delegate' in targetChild && 'model' in targetChild))
                            return false;

                        for (let i = index + 1; i < contentLayout.children.length; i++) {
                            let c = contentLayout.children[i];
                            if (c.visible && !('delegate' in c && 'model' in c))
                                return true;
                        }
                        return false;
                    }
                }
            }
        }
    }
}
