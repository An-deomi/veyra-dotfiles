import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Card {
    id: root

    contentPadding: Constants.sizeMd
    cardRadius: Chrome.radiusLg
    useBorder: true
    backgroundColor: Theme.bgSecondary
    borderColor: clickArea.containsMouse ? Chrome.accentTintStrong : Chrome.borderColor
    implicitHeight: mainLayout.implicitHeight + root.contentPadding * 2
    implicitWidth: 350
    Layout.fillWidth: true
    state: "visible"
    states: [
        State {
            name: "visible"

            PropertyChanges {
                target: mainLayout
                opacity: 1
            }

        },
        State {
            name: "hidden"

            PropertyChanges {
                target: mainLayout
                opacity: 0
            }

        }
    ]
    transitions: [
        Transition {
            from: "visible"
            to: "hidden"

            NumberAnimation {
                property: "opacity"
                duration: Constants.animFast
            }

        },
        Transition {
            from: "hidden"
            to: "visible"

            NumberAnimation {
                property: "opacity"
                duration: Constants.animNormal
                easing.type: Easing.OutQuad
            }

        }
    ]

    Timer {
        id: cycleTimer

        interval: Constants.animFast
        repeat: false
        onTriggered: {
            QuoteService.generateRandomQuote();
            root.state = "visible";
        }
    }

    ThemedText {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.leftMargin: -Constants.size2Xs
        anchors.topMargin: -Constants.sizeSm
        text: "“"
        customSize: Constants.size4Xl * 1.35
        font.family: Constants.fontFamily
        font.bold: true
        color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.20)
    }

    MouseArea {
        id: clickArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (root.state === "visible") {
                root.state = "hidden";
                cycleTimer.start();
            }
        }
    }

    ColumnLayout {
        id: mainLayout

        anchors.fill: parent
        spacing: Constants.sizeXs

        TypewriterText {
            text: "“" + QuoteService.currentQuote.text + "”"
            customSize: Constants.sizeSm + 1
            font.family: Constants.fontFamily
            font.italic: true
            color: Theme.fg
            opacity: clickArea.containsMouse ? 1 : 0.88
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignLeft
            lineHeight: 1.25
            typeInterval: 20

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animFast
                }

            }

        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Constants.sizeXs

            Item {
                Layout.fillWidth: true
            }

            Rectangle {
                width: Constants.sizeSm
                height: 2
                radius: 1
                color: Theme.accentComplementary
                Layout.alignment: Qt.AlignVCenter
            }

            TypewriterText {
                text: QuoteService.currentQuote.author
                customSize: Constants.sizeXs + 2
                color: Theme.muted
                Layout.alignment: Qt.AlignVCenter
                typeInterval: 40

                Behavior on opacity {
                    NumberAnimation {
                        duration: Constants.animFast
                    }

                }

            }

        }

    }

}
