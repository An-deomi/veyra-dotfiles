import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.Settings.Components
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool windowOpen: true
    property int maxContentWidth: 1000

    // Headless controller sharing the exact same hotspot.py backend as Control Center.
    HotspotControl {
        id: hotspotCtrl
        visible: false
        width: 0
        height: 0
        isVisible: root.windowOpen
    }

    Item {
        anchors.fill: parent
        anchors.margins: Constants.sizeLg

        ColumnLayout {
            width: Math.min(parent.width, root.maxContentWidth)
            height: parent.height
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Constants.sizeMd

            BentoCard {
                Layout.fillWidth: true
                Layout.fillHeight: true
                fillBody: true
                showHeaderDivider: true
                eyebrow: "CONNECTIVITY"
                title: "Hotspot Management"
                icon: "pixel-hotspot"

                headerActions: [
                    VeyraButton {
                        text: "Refresh"
                        implicitHeight: 30
                        onClicked: hotspotPage.refreshSnapshot(true)
                    }
                ]

                HotspotPage {
                    id: hotspotPage
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    isOpen: root.windowOpen
                    profileName: hotspotCtrl.profileName
                    hotspotActive: hotspotCtrl.isActive
                    busy: hotspotCtrl.busy
                    actionMessage: hotspotCtrl.statusMessage
                    actionError: hotspotCtrl.statusError
                    onToggleRequested: hotspotCtrl.clicked()
                    onSwitch24GHzStartRequested: hotspotCtrl.startWith24GHz()
                }
            }
        }
    }
}
