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
    readonly property bool isWidgetOpen: widget ? (widget.isOpen !== undefined ? widget.isOpen : true) : true

    function resetViews() {
        if (quickSettings && typeof quickSettings.resetView === "function")
            quickSettings.resetView();
    }

    implicitWidth: 620
    implicitHeight: innerCol.implicitHeight + 28 + Tokens.cardShadowOffset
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
        x: Tokens.cardShadowOffset
        y: Tokens.cardShadowOffset
        width: cardFrame.width
        height: cardFrame.height
        radius: cardFrame.radius
        color: Tokens.cardShadowColor
    }

    // Outer Neo-Cartoon Bento Frame
    Rectangle {
        id: cardFrame

        anchors.fill: parent
        anchors.rightMargin: Tokens.cardShadowOffset
        anchors.bottomMargin: Tokens.cardShadowOffset
        color: Tokens.surface0
        radius: Tokens.radiusLg
        border.width: Tokens.outlineWidth
        border.color: Tokens.outlineActive

        ColumnLayout {
            id: innerCol

            anchors.fill: parent
            anchors.margins: 14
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
                spacing: 8
                visible: quickSettings.activePageIndex === 0

                PerformanceWidget {
                    id: performanceWidget

                    Layout.fillWidth: true
                }

                Repeater {
                    model: [
                        { icon: "settings-icon", tooltip: "Settings", danger: false, targetWidget: "veyra_settings" },
                        { icon: "power", tooltip: "Power Menu", danger: true, targetWidget: "powerMenu" }
                    ]

                    delegate: Item {
                        id: footerPill

                        required property var modelData

                        implicitWidth: 38
                        implicitHeight: 38
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        scale: pillMouse.pressed ? Tokens.pressScale : 1.0

                        Behavior on scale {
                            NumberAnimation {
                                duration: Tokens.pressDuration
                                easing.type: Easing.OutCubic
                            }
                        }

                        Rectangle {
                            x: 2
                            y: 2
                            width: 36
                            height: 36
                            radius: Tokens.radiusMd
                            color: Tokens.cardShadowColor
                        }

                        Rectangle {
                            x: pillMouse.pressed ? 2 : 0
                            y: pillMouse.pressed ? 2 : 0
                            width: 36
                            height: 36
                            radius: Tokens.radiusMd
                            color: {
                                if (footerPill.modelData.danger) {
                                    if (pillMouse.pressed)
                                        return Qt.rgba(Tokens.danger.r, Tokens.danger.g, Tokens.danger.b, 0.28);
                                    if (pillMouse.containsMouse)
                                        return Tokens.dangerTint;
                                    return Tokens.surface1;
                                }
                                if (pillMouse.pressed)
                                    return Chrome.accentTintStrong;
                                if (pillMouse.containsMouse)
                                    return Tokens.surfaceAccentWarm;
                                return Tokens.surface1;
                            }
                            border.width: Tokens.outlineWidth
                            border.color: pillMouse.containsMouse
                                ? (footerPill.modelData.danger ? Tokens.danger : Tokens.outlineActive)
                                : Tokens.outlineSubtle

                            Behavior on x {
                                NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                            }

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
