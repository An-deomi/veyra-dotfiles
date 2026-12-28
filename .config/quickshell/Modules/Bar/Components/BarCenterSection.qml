import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Components

Item {
    id: root

    property QtObject mainBar: null
    property bool animateTransitions: true
    property int layoutVersion: 0

    readonly property int firstVisibleIndex: {
        const _v = root.layoutVersion;
        for (let i = 0; i < centerRepeater.count; i++) {
            const del = centerRepeater.itemAt(i);
            if (del && del.widgetItem && del.widgetItem.shouldShow)
                return i;
        }
        return -1 + (_v * 0);
    }
    readonly property bool shouldShow: root.firstVisibleIndex >= 0
    readonly property real targetWidth: {
        const _v = root.layoutVersion;
        let total = 0;
        let visCount = 0;
        for (let i = 0; i < centerRepeater.count; i++) {
            const del = centerRepeater.itemAt(i);
            if (del && del.widgetItem && del.widgetItem.shouldShow) {
                total += del.widgetItem.targetWidth;
                visCount += 1;
            }
        }
        if (visCount > 1)
            total += (visCount - 1) * (centerRow.spacing * 2 + 1);
        return total + (_v * 0);
    }

    implicitWidth: shouldShow ? targetWidth : 0
    implicitHeight: SettingsService.barWidgetHeight
    width: Layout.preferredWidth >= 0 ? Layout.preferredWidth : implicitWidth
    height: Layout.preferredHeight >= 0 ? Layout.preferredHeight : implicitHeight
    visible: (opacity > 0.001) && (Layout.preferredWidth > 0.5)
    clip: state !== "visible"
    Layout.alignment: Qt.AlignVCenter
    Layout.preferredHeight: SettingsService.barWidgetHeight
    state: (shouldShow && targetWidth > 0.5) ? "visible" : "hidden"
    states: [
        State {
            name: "visible"

            PropertyChanges {
                target: root
                Layout.preferredWidth: root.targetWidth
                opacity: 1
            }

        },
        State {
            name: "hidden"

            PropertyChanges {
                target: root
                Layout.preferredWidth: 0
                opacity: 0
            }

        }
    ]
    transitions: [
        Transition {
            NumberAnimation {
                properties: "Layout.preferredWidth,opacity"
                duration: root.animateTransitions ? Constants.animNormal : 0
                easing.type: Easing.OutCubic
            }

        }
    ]

    RowLayout {
        id: centerRow

        anchors.centerIn: parent
        spacing: Constants.sizeXs

        Repeater {
            id: centerRepeater

            model: SettingsService.barWidgetsCenter

            onItemAdded: root.layoutVersion += 1
            onItemRemoved: root.layoutVersion += 1
            onCountChanged: root.layoutVersion += 1

            delegate: RowLayout {
                id: centerSlotDelegate

                required property string modelData
                required property int index
                property alias widgetItem: widgetLoader

                spacing: centerRow.spacing
                visible: widgetLoader.shouldShow && widgetLoader.targetWidth > 0.5
                Layout.alignment: Qt.AlignVCenter

                Divider {
                    vertical: true
                    visible: widgetLoader.shouldShow && root.firstVisibleIndex >= 0 && centerSlotDelegate.index > root.firstVisibleIndex
                    opacity: visible ? 1 : 0
                    Layout.fillHeight: false
                    Layout.preferredHeight: Constants.sizeLg
                    Layout.preferredWidth: visible ? 1 : 0
                    Layout.alignment: Qt.AlignVCenter
                }

                BarWidgetLoader {
                    id: widgetLoader

                    widgetType: centerSlotDelegate.modelData
                    laneId: "center"
                    mainBar: root.mainBar
                    isCenterSlot: true
                    animateTransitions: false
                    onShouldShowChanged: root.layoutVersion += 1
                    onTargetWidthChanged: root.layoutVersion += 1
                }
            }
        }

    }

}
