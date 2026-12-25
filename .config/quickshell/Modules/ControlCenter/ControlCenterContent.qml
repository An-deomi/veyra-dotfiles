import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.ControlCenter.Widgets.PerformanceWidget
import qs.Modules.ControlCenter.Widgets.QuickSettings

Item {
    id: root

    property var widget: null
    property var notificationService: null
    readonly property bool isWidgetOpen: root.visible && (widget ? (widget.isOpen !== undefined ? widget.isOpen : true) : true)
    property bool frameless: Boolean(
        (root.widget && (root.widget.activeBarStyle === "island" || root.widget.isHostPanel !== undefined))
        || (root.parent && root.parent.activeTrayItem !== undefined)
    )

    function resetViews() {
        if (quickSettings && typeof quickSettings.resetView === "function")
            quickSettings.resetView();
    }

    implicitWidth: root.frameless ? 592 : 620
    implicitHeight: innerCol.implicitHeight + (root.frameless ? 0 : (28 + Tokens.cardShadowOffset))
    Layout.fillWidth: true
    Layout.fillHeight: true

    Connections {
        function onFullyClosed() {
            root.resetViews();
        }

        target: root.widget
        ignoreUnknownSignals: true
    }

    // Hard-offset Neo-Cartoon outer shadow (zero shader/VRAM overhead)
    Rectangle {
        visible: !root.frameless
        x: 0
        y: Tokens.cardShadowOffset
        width: cardFrame.width
        height: cardFrame.height
        radius: cardFrame.radius
        color: Tokens.hardShadowColor
    }

    // Outer Neo-Cartoon Bento Frame (omitted when hosted inside Island/BarOverlayWindow)
    Rectangle {
        id: cardFrame

        anchors.fill: parent
        anchors.rightMargin: 0
        anchors.bottomMargin: root.frameless ? 0 : Tokens.cardShadowOffset
        color: root.frameless ? "transparent" : Tokens.surface0
        radius: root.frameless ? 0 : Tokens.radiusLg
        border.width: root.frameless ? 0 : Tokens.outlineWidth
        border.color: root.frameless ? "transparent" : Tokens.outlineActive

        ColumnLayout {
            id: innerCol

            anchors.fill: parent
            anchors.margins: root.frameless ? 0 : 14
            spacing: 10

            QuickSettings {
                id: quickSettings

                Layout.fillWidth: true
                Layout.fillHeight: true
                quickSettingsOpen: root.isWidgetOpen
                notificationService: root.notificationService
                extraExpandedHeight: footerRow.implicitHeight + innerCol.spacing
            }

            // Row 4: Compact Footer Bar (Performance pill + Settings + Power icon-pills)
            RowLayout {
                id: footerRow

                Layout.fillWidth: true
                Layout.fillHeight: false
                spacing: 8
                visible: quickSettings.activePageIndex === 0

                PerformanceWidget {
                    id: performanceWidget

                    Layout.fillWidth: true
                }

                Repeater {
                    model: [
                        { icon: "pixel-settings", tooltip: "Settings", danger: false, targetWidget: "veyra_settings" },
                        { icon: "pixel-power", tooltip: "Power Menu", danger: true, targetWidget: "powerMenu" }
                    ]

                    delegate: Item {
                        id: footerPill

                        required property var modelData

                        implicitWidth: 38
                        implicitHeight: 39
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 39

                        Rectangle {
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            x: 0
                            y: pillMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: {
                                if (footerPill.modelData.danger) {
                                    if (pillMouse.pressed)
                                        return Tokens.surfaceDangerStrong;
                                    if (pillMouse.containsMouse)
                                        return Tokens.dangerTint;
                                    return Tokens.surface1;
                                }
                                if (pillMouse.pressed)
                                    return Tokens.surfaceAccentStrong;
                                if (pillMouse.containsMouse)
                                    return Tokens.surfaceAccentWarm;
                                return Tokens.surface1;
                            }
                            border.width: Tokens.outlineWidth
                            border.color: pillMouse.containsMouse
                                ? (footerPill.modelData.danger ? Tokens.danger : Tokens.outlineActive)
                                : Tokens.outlineSubtle

                            Behavior on y {
                                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                            }

                            Behavior on color {
                                ColorAnimation { duration: Constants.animFast }
                            }

                            Behavior on border.color {
                                ColorAnimation { duration: Constants.animFast }
                            }

                            SvgIcon {
                                anchors.centerIn: parent
                                icon: footerPill.modelData.icon
                                crisp: true
                                iconSize: 18
                                flat: true
                                iconColor: pillMouse.containsMouse
                                    ? (footerPill.modelData.danger ? Tokens.danger : Tokens.accent)
                                    : Tokens.textPrimary
                            }
                        }

                        MouseArea {
                            id: pillMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AppState.closeWidget("controlCenter");
                                AppState.openWidget(footerPill.modelData.targetWidget);
                            }
                        }

                        ThemedTooltip {
                            visible: pillMouse.containsMouse
                            text: footerPill.modelData.tooltip
                        }
                    }
                }
            }
        }
    }
}
