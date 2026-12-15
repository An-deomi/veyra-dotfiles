import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Unified Veyra button primitive with Neo-Cartoon outlines, offset bottom edge, and press squish.
Button {
    id: control

    property string variant: "secondary" // "primary" | "secondary" | "ghost" | "danger"
    property bool primary: false
    readonly property string effectiveVariant: primary ? "primary" : variant

    implicitHeight: 36
    leftPadding: Tokens.spaceMd
    rightPadding: Tokens.spaceMd
    topPadding: Math.max(2, Tokens.spaceXs - 1)
    bottomPadding: Math.max(4, Tokens.spaceXs + 1)
    font.family: Tokens.fontFamily
    font.pixelSize: Math.round((Constants.sizeXs + 2) * SettingsService.fontScale)
    font.weight: Font.DemiBold
    scale: control.down && control.enabled ? Tokens.pressScale : 1

    Behavior on scale {
        NumberAnimation {
            duration: Tokens.pressDuration
            easing.type: Easing.OutCubic
        }
    }

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    contentItem: Text {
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

        Behavior on color { ColorAnimation { duration: Tokens.animFast } }
    }

    background: Item {
        implicitWidth: 82
        implicitHeight: 36
        opacity: control.enabled ? 1 : 0.5

        // Offset bottom edge (lightweight hard-shadow depth, zero shader overhead)
        Rectangle {
            visible: control.effectiveVariant !== "ghost" && control.enabled
            anchors.left: parent.left
            anchors.right: parent.right
            y: 2
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusMd
            color: {
                switch (control.effectiveVariant) {
                case "primary":
                    return Qt.darker(Tokens.accent, 1.45);
                case "danger":
                    return Tokens.dangerBorder;
                case "secondary":
                default:
                    return Tokens.cardShadowColor;
                }
            }
        }

        // Tactile button face
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            y: (control.down && control.enabled && control.effectiveVariant !== "ghost") ? 2 : 0
            height: control.effectiveVariant === "ghost"
                ? parent.height
                : Math.max(0, parent.height - 2)
            radius: Tokens.radiusMd
            color: {
                if (!control.enabled)
                    return control.effectiveVariant === "ghost" ? "transparent" : Tokens.surface2;
                switch (control.effectiveVariant) {
                case "primary":
                    return control.down ? Qt.darker(Tokens.accent, 1.12) : Tokens.accent;
                case "danger":
                    if (control.down)
                        return Qt.rgba(Tokens.danger.r, Tokens.danger.g, Tokens.danger.b, 0.28);
                    if (control.hovered)
                        return Tokens.dangerTint;
                    return Qt.rgba(Tokens.danger.r, Tokens.danger.g, Tokens.danger.b, 0.10);
                case "ghost":
                    if (control.down)
                        return Chrome.accentTintStrong;
                    if (control.hovered)
                        return Tokens.surface1;
                    return "transparent";
                case "secondary":
                default:
                    if (control.down)
                        return Chrome.accentTintStrong;
                    if (control.hovered)
                        return Chrome.accentTint;
                    return Tokens.surface1;
                }
            }
            border.width: control.activeFocus
                ? Tokens.outlineWidth
                : (control.effectiveVariant === "ghost"
                    ? ((control.hovered || control.down) && control.enabled ? Tokens.outlineWidth : 0)
                    : Tokens.outlineWidth)
            border.color: {
                if (control.activeFocus)
                    return Tokens.outlineActive;
                switch (control.effectiveVariant) {
                case "primary":
                    return Theme.isDark ? Qt.lighter(Tokens.accent, 1.2) : Qt.darker(Tokens.accent, 1.3);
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
