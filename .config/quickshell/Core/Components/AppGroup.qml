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
    // Concise live state shown on the header (ideal when sections start collapsed),
    // e.g. "Island", "Auto · Standard", "Geist · 1.00x", "22 synced".
    property string summary: ""
    property bool showDividers: true
    // Gap around each divider. Kept as one value so the dividers cannot drift
    // away from the rows they separate.
    property int rowGap: Constants.sizeLg
    property int columns: 1
    // Titled groups fold like folders by default; pages that want a fixed
    // section can still set collapsible: false.
    property bool collapsible: root.title !== ""
    property bool expanded: !root.collapsible
    // Opt-in per group: only worth showing where the children declare defaults.
    property bool showReset: false
    // Flat groups render as plain sub-sections (no card/border) inside a parent group.
    property bool flat: false
    // Count badges ("10 controls") are hidden by default to reduce clutter.
    property bool showBadge: false
    default property alias groupContent: contentLayout.data

    // Children reset through their own signals, which keeps the value bindings
    // on the page intact (assigning to a bound property would break them).
    function resetAll() {
        for (let i = 0; i < contentLayout.children.length; i++) {
            let child = contentLayout.children[i];
            if (child && typeof child.resetToDefault === "function")
                child.resetToDefault();
        }
    }

    Layout.fillWidth: true
    contentPadding: root.flat ? 0 : (root.collapsible && !root.expanded ? Constants.sizeMd : Constants.sizeLg)
    cardRadius: Chrome.radiusLg
    useBorder: !root.flat
    borderColor: (root.collapsible && root.expanded) ? Chrome.accentTintStrong : (headerHover.hovered && root.collapsible ? Chrome.accentTintStrong : Chrome.borderColor)
    backgroundColor: root.flat ? "transparent" : Theme.bgSecondary

    Behavior on borderColor {
        ColorAnimation { duration: Constants.animFast }
    }

    // Subtle top glass sheen hairline
    Rectangle {
        visible: !root.flat
        z: 1
        anchors.top: parent.top
        anchors.topMargin: -root.contentPadding
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Math.max(0, root.cardRadius - root.contentPadding)
        anchors.rightMargin: Math.max(0, root.cardRadius - root.contentPadding)
        height: 1
        color: Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, Theme.isDark ? 0.06 : 0.16)
    }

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
            radius: Chrome.radiusMd
            color: root.collapsible && headerHover.hovered ? Theme.bgTertiary : "transparent"
            visible: root.title !== ""

            Behavior on color {
                ColorAnimation { duration: Constants.animFast }
            }

            RowLayout {
                id: headerRow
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
                    radius: Chrome.radiusSm
                    color: chipActive ? Chrome.accentTint : Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: chipActive ? Chrome.accentTintStrong : Chrome.borderColor

                    Behavior on color {
                        ColorAnimation { duration: Constants.animFast }
                    }

                    Behavior on border.color {
                        ColorAnimation { duration: Constants.animFast }
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.icon
                        iconSize: 15
                        iconColor: parent.chipActive ? Theme.accent : (headerHover.hovered ? Theme.fg : Theme.muted)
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
                        font.weight: Font.DemiBold
                        color: Theme.fg
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    ThemedText {
                        visible: root.subtitle !== ""
                        text: root.subtitle
                        customSize: Constants.sizeXs
                        color: Theme.muted
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                Rectangle {
                    visible: root.summary !== "" && (!root.collapsible || !root.expanded)
                    radius: height / 2
                    implicitWidth: Math.min(240, summaryLabel.implicitWidth + Constants.sizeSm * 2)
                    implicitHeight: 24
                    color: Theme.bgTertiary
                    border.width: Chrome.borderWidth
                    border.color: Chrome.borderColor
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: summaryLabel
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - Constants.sizeSm * 2)
                        text: root.summary
                        customSize: Constants.sizeXs + 1
                        color: Theme.muted
                        font.weight: Font.Medium
                        elide: Text.ElideRight
                        font.features: ({ "tnum": 1 })
                    }
                }

                SvgIconButton {
                    visible: root.showReset
                    icon: "refresh-cw"
                    iconSize: Constants.sizeSm
                    flat: true
                    Layout.alignment: Qt.AlignVCenter
                    onClicked: root.resetAll()
                }

                Rectangle {
                    visible: root.showBadge && root.badge !== ""
                    radius: height / 2
                    implicitWidth: badgeLabel.implicitWidth + Constants.sizeSm * 2 + 2
                    implicitHeight: 22
                    color: Chrome.accentTint
                    border.width: Chrome.borderWidth
                    border.color: Chrome.accentTintStrong

                    ThemedText {
                        id: badgeLabel
                        anchors.centerIn: parent
                        text: root.badge
                        customSize: Constants.sizeXs + 1
                        color: Theme.accent
                        font.weight: Font.DemiBold
                        font.features: ({ "tnum": 1 })
                    }
                }

                SvgIcon {
                    visible: root.collapsible
                    icon: "chevron-down"
                    iconSize: 15
                    flat: true
                    iconColor: headerHover.hovered ? Theme.fg : Theme.muted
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

            TapHandler {
                enabled: root.collapsible
                onTapped: root.expanded = !root.expanded
            }

            HoverHandler {
                id: headerHover
                cursorShape: root.collapsible ? Qt.PointingHandCursor : Qt.ArrowCursor
            }
        }

        Divider {
            visible: !root.flat && root.title !== "" && (!root.collapsible || root.expanded)
            opacity: 0.7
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
