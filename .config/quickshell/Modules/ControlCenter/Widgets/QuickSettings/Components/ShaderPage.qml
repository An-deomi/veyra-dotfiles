import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services

ColumnLayout {
    id: shaderPage

    signal backRequested()

    spacing: Constants.sizeSm

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: false
        spacing: 6

        SvgIconButton {
            icon: "pixel-chevron-left"
            crisp: true
            iconSize: Constants.sizeLg
            flat: true
            onClicked: shaderPage.backRequested()
        }

        ThemedText {
            text: "Screen Shader"
            customSize: Constants.sizeLg
            font.bold: true
            Layout.fillWidth: true
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: 2
        columnSpacing: 8
        rowSpacing: 8

        Repeater {
            model: [
                { id: "none", label: "Off", desc: "Clean native output" },
                { id: "vibrance", label: "Vibrance", desc: "Boosted anime color pop" },
                { id: "bloom", label: "Soft Bloom", desc: "Dreamy soft highlight glow" },
                { id: "film-grain", label: "Film Grain", desc: "Monochrome analog texture" },
                { id: "crt", label: "CRT", desc: "Retro scanlines & warmth" },
                { id: "warm", label: "Warm", desc: "Cozy golden tint" }
            ]

            delegate: Item {
                required property var modelData
                readonly property bool selected: SettingsService.hyprScreenShader === modelData.id

                Layout.fillWidth: true
                Layout.preferredHeight: 62

                Rectangle {
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusMd
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    width: parent.width
                    height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                    radius: Tokens.radiusMd
                    color: selected ? Tokens.surfaceAccentWarm : (shaderCardHover.hovered ? Tokens.surface2 : Tokens.surface1)
                    border.width: Tokens.outlineWidth
                    border.color: selected ? Tokens.outlineActive : (shaderCardHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 2

                        ThemedText {
                            text: modelData.label
                            customSize: Constants.sizeSm + 1
                            font.bold: true
                            color: selected ? Tokens.accent : Tokens.textPrimary
                        }

                        ThemedText {
                            text: modelData.desc
                            customSize: 10
                            color: Tokens.textMuted
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    HoverHandler {
                        id: shaderCardHover
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SettingsService.playUiSound("ui-tick");
                            SettingsService.hyprScreenShader = modelData.id;
                            IslandEventService.showEvent("shader", "Screen Shader", modelData.label, "sparkles", -1, 1450);
                        }
                    }
                }
            }
        }
    }

    Item { Layout.fillHeight: true }

}
