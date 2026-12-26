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
    readonly property bool showBarCompanion: SettingsService.companionType !== "off" && SettingsService.companionMode === "island"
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

            visible: root.showBarCompanion
            Layout.preferredWidth: visible ? (SettingsService.companionType === "ren" ? 40 : 28) : 0
            Layout.preferredHeight: visible ? SettingsService.barWidgetHeight : 0
            Layout.alignment: Qt.AlignVCenter

            LazyLoader {
                id: shieroConvexLoader

                active: root.showBarCompanion

                component: Component {
                    Loader {
                        parent: shieroSlot
                        anchors.centerIn: parent
                        sourceComponent: SettingsService.companionType === "ren" ? convexRenComp : convexShieroComp
                    }
                }
            }

            Component {
                id: convexRenComp

                PixelRen {
                    barAnchor: "convex-left"
                    barBottomY: BarStyleConfig.barHeight("convex")
                }
            }

            Component {
                id: convexShieroComp

                PixelShiero {
                    barAnchor: "convex-left"
                    barBottomY: BarStyleConfig.barHeight("convex")
                }
            }
        }

    }

}
