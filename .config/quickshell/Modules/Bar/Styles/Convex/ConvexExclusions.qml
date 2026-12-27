import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Core.Services

Item {
    id: root

    property bool hasFullscreen: false
    property int barHeight: Constants.size4Xl
    property int bezelSize: DisplayProfileService.gameModeActive ? 0 : Constants.sizeXs
    property bool isExiting: false
    readonly property bool isExclusionActive: !DisplayProfileService.gameModeActive && SettingsService.barConvexMode && !root.hasFullscreen && !root.isExiting

    LazyLoader {
        active: root.isExclusionActive && root.bezelSize > 0

        component: Component {
            Scope {
                PanelWindow {
                    id: bottomExclusion

                    anchors.bottom: true
                    anchors.left: true
                    anchors.right: true
                    WlrLayershell.layer: WlrLayer.Bottom
                    color: "transparent"
                    focusable: false
                    WlrLayershell.exclusiveZone: root.bezelSize
                    implicitHeight: root.bezelSize
                    visible: true

                    mask: Region {
                    }
                }

                PanelWindow {
                    id: leftExclusion

                    anchors.top: true
                    anchors.bottom: true
                    anchors.left: true
                    WlrLayershell.layer: WlrLayer.Bottom
                    color: "transparent"
                    focusable: false
                    WlrLayershell.exclusiveZone: root.bezelSize
                    implicitWidth: root.bezelSize
                    visible: true

                    mask: Region {
                    }
                }

                PanelWindow {
                    id: rightExclusion

                    anchors.top: true
                    anchors.bottom: true
                    anchors.right: true
                    WlrLayershell.layer: WlrLayer.Bottom
                    color: "transparent"
                    focusable: false
                    WlrLayershell.exclusiveZone: root.bezelSize
                    implicitWidth: root.bezelSize
                    visible: true

                    mask: Region {
                    }
                }
            }
        }
    }

}
