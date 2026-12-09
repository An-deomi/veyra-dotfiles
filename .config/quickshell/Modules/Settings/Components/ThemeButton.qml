import QtQuick
import QtQuick.Controls
import qs.Core
import qs.Core.Components
import qs.Core.Services

Button {
    id: control

    property bool primary: false

    implicitHeight: 36
    leftPadding: Constants.sizeMd
    rightPadding: Constants.sizeMd
    topPadding: Constants.sizeXs
    bottomPadding: Constants.sizeXs
    font.family: Constants.fontFamily
    font.pixelSize: Math.round((Constants.sizeXs + 2) * SettingsService.fontScale)
    font.weight: Font.DemiBold
    scale: control.down && control.enabled ? 0.97 : 1

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animUltraFast
            easing.type: Easing.OutCubic
        }
    }

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    contentItem: Text {
        text: control.text
        font: control.font
        color: !control.enabled
            ? Theme.muted
            : (control.primary ? Theme.opaqueBg : (control.hovered || control.down ? Theme.accent : Theme.fg))
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight

        Behavior on color { ColorAnimation { duration: Constants.animFast } }
    }

    background: Rectangle {
        implicitWidth: 82
        implicitHeight: 36
        radius: Chrome.radiusMd
        color: {
            if (!control.enabled)
                return Theme.bgTertiary;
            if (control.primary)
                return control.down ? Chrome.accentTintStrong : Theme.accent;
            if (control.down)
                return Chrome.accentTintStrong;
            if (control.hovered)
                return Chrome.accentTint;
            return Theme.bgTertiary;
        }
        border.width: control.activeFocus ? Chrome.focusRingWidth : (control.primary ? 0 : Chrome.borderWidth)
        border.color: control.activeFocus
            ? Chrome.focusRingColor
            : (control.enabled && (control.down || control.hovered) ? Chrome.accentTintStrong : Chrome.borderColor)
        opacity: control.enabled ? 1 : 0.5

        Behavior on color { ColorAnimation { duration: Constants.animFast } }
        Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
    }
}
