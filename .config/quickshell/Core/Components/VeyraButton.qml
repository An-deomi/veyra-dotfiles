import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Unified Veyra button primitive with Neo-Cartoon outlines, hard-offset shadow, and physical push-down press.
Button {
    id: control

    property string variant: "secondary" // "primary" | "secondary" | "ghost" | "danger"
    property bool primary: false
    readonly property string effectiveVariant: primary ? "primary" : variant
    readonly property int _shadowOffset: effectiveVariant === "ghost" ? 0 : Tokens.buttonShadowOffset
    readonly property int _pressY: (down && enabled && effectiveVariant !== "ghost") ? Tokens.pressShiftY : 0

    implicitHeight: 36
    leftPadding: Tokens.spaceMd
    rightPadding: Tokens.spaceMd
    topPadding: 2
    bottomPadding: control._shadowOffset + 2
    font.family: Tokens.fontFamily
    font.pixelSize: Math.round((Constants.sizeXs + 2) * SettingsService.fontScale)
    font.weight: Font.DemiBold

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    contentItem: Item {
        implicitWidth: labelText.implicitWidth
        implicitHeight: labelText.implicitHeight

        Text {
            id: labelText

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: control._pressY
            text: control.text
            font: control.font
            color: {
                if (!control.enabled)
                    return Tokens.textMuted;
                switch (control.effectiveVariant) {
                case "primary":
                    return Tokens.surface0;
                case "danger":
                    return Tokens.danger;
                case "ghost":
                case "secondary":
                default:
                    return (control.hovered || control.down) ? Tokens.accent : Tokens.textPrimary;
                }
            }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight

            Behavior on anchors.verticalCenterOffset {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color { ColorAnimation { duration: Tokens.animFast } }
        }
    }

    background: Item {
        implicitWidth: 82
        implicitHeight: 36
        opacity: control.enabled ? 1 : 0.5

        // Solid hard-offset shadow (lightweight Neo-Cartoon depth, zero shader overhead)
        Rectangle {
            visible: control.effectiveVariant !== "ghost" && control.enabled
            x: 0
            y: Tokens.buttonShadowOffset
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
        }

        // Tactile button face
        Rectangle {
            x: 0
            y: control._pressY
            width: parent.width
            height: control.effectiveVariant === "ghost"
                ? parent.height
                : Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: {
                if (!control.enabled)
                    return control.effectiveVariant === "ghost" ? "transparent" : Tokens.surface2;
                switch (control.effectiveVariant) {
                case "primary":
                    return control.down ? Qt.darker(Tokens.accent, 1.12) : Tokens.accent;
                case "danger":
                    if (control.down)
                        return Tokens.surfaceDangerStrong;
                    if (control.hovered)
                        return Tokens.dangerTint;
                    return Tokens.surface1;
                case "ghost":
                    if (control.down)
                        return Chrome.accentTintStrong;
                    if (control.hovered)
                        return Tokens.surface1;
                    return "transparent";
                case "secondary":
                default:
                    if (control.down)
                        return Tokens.surfaceAccentStrong;
                    if (control.hovered)
                        return Tokens.surfaceAccentWarm;
                    return Tokens.surface1;
                }
            }
            border.width: control.activeFocus
                ? Tokens.outlineWidth
                : (control.effectiveVariant === "ghost"
                    ? ((control.hovered || control.down) && control.enabled ? Tokens.outlineWidth : 0)
                    : Tokens.outlineWidth)
            border.color: {
                if (control.activeFocus && control.effectiveVariant !== "primary")
                    return Tokens.outlineActive;
                switch (control.effectiveVariant) {
                case "primary":
                    return Tokens.outlineContrast;
                case "danger":
                    return control.enabled && (control.down || control.hovered) ? Tokens.danger : Tokens.dangerBorder;
                case "ghost":
                    return control.enabled && (control.down || control.hovered) ? Tokens.outlineActive : "transparent";
                case "secondary":
                default:
                    return control.enabled && (control.down || control.hovered) ? Tokens.outlineActive : Tokens.outlineSubtle;
                }
            }

            Behavior on y {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color { ColorAnimation { duration: Tokens.animFast } }
            Behavior on border.color { ColorAnimation { duration: Tokens.animFast } }
        }
    }
}
