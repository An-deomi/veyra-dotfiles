import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    property string label: ""
    property string description: ""
    property int labelSize: Constants.sizeSm + 1
    property bool isSubSetting: false
    property int minLabelWidth: 128
    property bool allowStacking: true
    default property alias content: controlContainer.data

    readonly property bool hasText: root.label !== "" || root.description !== ""
    readonly property real naturalControlWidth: controlContainer.children.length > 0
        ? Math.max(0, controlContainer.children[0].implicitWidth)
        : 0
    readonly property bool isStacked: root.allowStacking
        && root.hasText
        && root.width > 0
        && root.naturalControlWidth > 0
        && (root.width - root.naturalControlWidth - Constants.sizeMd) < root.minLabelWidth
    readonly property real availableControlWidth: (root.isStacked || !root.hasText)
        ? Math.max(0, root.width)
        : Math.max(0, root.width - root.minLabelWidth - Constants.sizeMd)

    implicitHeight: mainLayout.implicitHeight
    Layout.fillWidth: true

    GridLayout {
        id: mainLayout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        columns: (root.isStacked || !root.hasText) ? 1 : 2
        columnSpacing: Constants.sizeMd
        rowSpacing: Constants.sizeXs + 2

        // The text column takes the leftover width and wraps; when the control
        // would squeeze the label below minLabelWidth (e.g. narrow 2-col Bento cards),
        // the row automatically stacks so neither text nor control ever clips.
        ColumnLayout {
            visible: root.hasText
            spacing: 2
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter

            ThemedText {
                text: root.label
                customSize: root.labelSize
                font.weight: Font.DemiBold
                color: root.enabled ? Theme.fg : Theme.muted
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            ThemedText {
                text: root.description
                customSize: Constants.sizeXs + 1
                color: Theme.muted
                visible: root.description !== ""
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }

        Item {
            id: controlContainer

            Layout.fillWidth: root.isStacked || !root.hasText
            Layout.minimumWidth: 0
            Layout.alignment: (root.isStacked || !root.hasText)
                ? (Qt.AlignLeft | Qt.AlignVCenter)
                : (Qt.AlignRight | Qt.AlignVCenter)
            implicitWidth: (root.isStacked || !root.hasText)
                ? root.naturalControlWidth
                : Math.min(root.naturalControlWidth, root.width > 0 ? root.width : root.naturalControlWidth)
            implicitHeight: children.length > 0
                ? Math.max(children[0].implicitHeight, children[0].height)
                : childrenRect.height
        }
    }
}
