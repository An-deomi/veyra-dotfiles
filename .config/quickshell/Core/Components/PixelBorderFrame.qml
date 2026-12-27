import QtQuick
import QtQuick.Effects
import Quickshell
import qs.Core

// Crisp 9-slice stepped pixel border tinted with Theme.accent via MultiEffect.
Item {
    id: root

    property color tintColor: Theme.accent

    BorderImage {
        anchors.fill: parent
        source: "file://" + Quickshell.shellDir + "/assets/pixel/pixel_border.png"
        border {
            left: 8
            right: 8
            top: 8
            bottom: 8
        }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        cache: true
        layer.enabled: root.visible && width > 0 && height > 0
        layer.smooth: false
        layer.mipmap: false
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: root.tintColor
        }
    }
}
