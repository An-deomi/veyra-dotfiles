import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Modules.ControlCenter.Widgets.QuickSettings.Components

Item {
    id: root

    property bool windowOpen: true
    property int maxContentWidth: 920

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
            spacing: Constants.sizeSm

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                ThemedText {
                    text: "HOTSPOT MANAGEMENT"
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    font.letterSpacing: 0.7
                    color: Theme.muted
                    Layout.fillWidth: true
                }

                Rectangle {
                    implicitWidth: refreshRow.implicitWidth + Constants.sizeSm * 2 + 4
                    implicitHeight: 28
                    radius: Chrome.radiusSm
                    color: refreshHover.hovered ? Chrome.accentTintStrong : Chrome.accentTint
                    border.width: Chrome.borderWidth
                    border.color: Chrome.accentTintStrong

                    RowLayout {
                        id: refreshRow
                        anchors.centerIn: parent
                        spacing: 5
                        SvgIcon { icon: "refresh"; iconSize: 13; flat: true; iconColor: Theme.accent }
                        ThemedText {
                            text: "Refresh"
                            customSize: Constants.sizeXs + 1
                            font.bold: true
                            color: Theme.accent
                        }
                    }

                    HoverHandler { id: refreshHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: hotspotPage.refreshSnapshot(true) }
                }
            }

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
