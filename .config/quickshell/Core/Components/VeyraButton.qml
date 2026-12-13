import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Unified Veyra button primitive with primary, secondary, ghost, and danger variants.
Button {
    id: control

    property string variant: "secondary" // "primary" | "secondary" | "ghost" | "danger"
    property bool primary: false
    readonly property string effectiveVariant: primary ? "primary" : variant

    implicitHeight: 36
    leftPadding: Tokens.spaceMd
    rightPadding: Tokens.spaceMd
    topPadding: Tokens.spaceXs
    bottomPadding: Tokens.spaceXs
    font.family: Tokens.fontFamily
    font.pixelSize: Math.round((Constants.sizeXs + 2) * SettingsService.fontScale)
    font.weight: Font.DemiBold
    scale: control.down && control.enabled ? 0.97 : 1

    Behavior on scale {
        NumberAnimation {
            duration: Tokens.animUltraFast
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

    background: Rectangle {
        implicitWidth: 82
        implicitHeight: 36
        radius: Tokens.radiusMd
        color: {
            if (!control.enabled)
                return control.effectiveVariant === "ghost" ? "transparent" : Tokens.surface2;
            switch (control.effectiveVariant) {
            case "primary":
                return control.down ? Chrome.accentTintStrong : Tokens.accent;
            case "danger":
                if (control.down)
                    return Qt.rgba(Tokens.danger.r, Tokens.danger.g, Tokens.danger.b, 0.28);
                if (control.hovered)
                    return Tokens.dangerTint;
                return Qt.rgba(Tokens.danger.r, Tokens.danger.g, Tokens.danger.b, 0.08);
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
                return Tokens.surface2;
            }
        }
        border.width: control.activeFocus
            ? Chrome.focusRingWidth
            : ((control.effectiveVariant === "primary" || control.effectiveVariant === "ghost") ? 0 : Chrome.borderWidth)
        border.color: {
            if (control.activeFocus)
                return Tokens.focusRing;
            if (control.effectiveVariant === "danger")
                return control.enabled && (control.down || control.hovered) ? Tokens.danger : Tokens.dangerBorder;
            return control.enabled && (control.down || control.hovered) ? Chrome.accentTintStrong : Tokens.borderSubtle;
        }
        opacity: control.enabled ? 1 : 0.5

        Behavior on color { ColorAnimation { duration: Tokens.animFast } }
        Behavior on border.color { ColorAnimation { duration: Tokens.animFast } }
    }
}
