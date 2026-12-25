import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

ColumnLayout {
    id: root

    property string text: "Nothing here..."
    property bool isAnimating: visible
        && HyprlandService.enableAnimations
        && !(SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max")
    property string icon: "pixel-ghost"
    property string iconColor: Tokens.textMuted
    property bool crisp: true
    property int iconSize: 72

    spacing: Constants.sizeMd

    SvgIcon {
        id: ghostIcon

        icon: root.icon
        crisp: root.crisp
        iconColor: root.iconColor
        iconSize: root.iconSize
        flat: true
        Layout.alignment: Qt.AlignHCenter

        SequentialAnimation {
            running: root.isAnimating
            loops: Animation.Infinite

            NumberAnimation {
                target: ghostTranslate
                property: "y"
                from: 0
                to: -10
                duration: Constants.animExpressive * 3
                easing.type: Easing.InOutSine
            }

            NumberAnimation {
                target: ghostTranslate
                property: "y"
                from: -10
                to: 0
                duration: Constants.animExpressive * 3
                easing.type: Easing.InOutSine
            }

        }

        transform: Translate {
            id: ghostTranslate

            y: 0
        }

    }

    ThemedText {
        id: msgText

        text: root.text
        color: Tokens.textMuted
        customSize: Constants.sizeMd
        Layout.alignment: Qt.AlignHCenter

        SequentialAnimation {
            running: root.isAnimating
            loops: Animation.Infinite

            PauseAnimation {
                duration: Constants.animFast
            }

            NumberAnimation {
                target: textTranslate
                property: "y"
                from: 0
                to: -8
                duration: Constants.animExpressive * 3
                easing.type: Easing.InOutSine
            }

            NumberAnimation {
                target: textTranslate
                property: "y"
                from: -8
                to: 0
                duration: Constants.animExpressive * 3
                easing.type: Easing.InOutSine
            }

        }

        transform: Translate {
            id: textTranslate

            y: 0
        }

    }

}
