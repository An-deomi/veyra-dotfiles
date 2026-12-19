import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar
import qs.Modules.Bar.Components
import qs.Modules.Pixel

Rectangle {
    id: root

    property var mainPanelWidget: null
    property var notificationService: null
    property QtObject mainBar: null
    property real sidePadding: Constants.size3Xl
    property real contentMargin: Constants.sizeLg
    readonly property real targetWidth: contentRow.implicitWidth + root.sidePadding

    height: parent ? parent.height : implicitHeight
    width: targetWidth
    color: "transparent"

    RowLayout {
        id: contentRow

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: root.contentMargin
        spacing: Constants.sizeXs

        VeyraLogoButton {
            id: veyraBtn

            Layout.alignment: Qt.AlignVCenter
        }

        BarWidgetLoader {
            widgetType: SettingsService.barSlotL1
            mainBar: root.mainBar
            Layout.alignment: Qt.AlignVCenter
        }

        BarWidgetLoader {
            widgetType: SettingsService.barSlotL2
            mainBar: root.mainBar
            Layout.alignment: Qt.AlignVCenter
        }

        BarWidgetLoader {
            widgetType: SettingsService.barSlotL3
            mainBar: root.mainBar
            Layout.alignment: Qt.AlignVCenter
        }

        Item {
            id: shieroSlot

            visible: SettingsService.pixelShieroEnabled
            Layout.preferredWidth: visible ? 28 : 0
            Layout.preferredHeight: visible ? SettingsService.barWidgetHeight : 0
            Layout.alignment: Qt.AlignVCenter

            LazyLoader {
                id: shieroConvexLoader

                active: SettingsService.pixelShieroEnabled

                component: Component {
                    PixelShiero {
                        parent: shieroSlot
                        anchors.centerIn: parent
                        barAnchor: "convex-left"
                        barBottomY: BarStyleConfig.barHeight("convex")
                    }
                }
            }
        }

    }

}
