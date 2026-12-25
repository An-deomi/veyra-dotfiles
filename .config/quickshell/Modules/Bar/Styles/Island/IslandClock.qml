import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Components

Item {
    id: root

    property bool clickable: true
    property string clickWidget: "clock"

    implicitWidth: clockRow.implicitWidth
    implicitHeight: clockRow.implicitHeight
    width: implicitWidth
    height: implicitHeight

    TextMetrics {
        id: secondsMetrics

        font: secondsText.font
        text: ":88"
    }

    RowLayout {
        id: clockRow

        anchors.centerIn: parent
        spacing: RecorderService.running ? 8 : 0

        Item {
            id: clockBox

            implicitWidth: clockDateLayout.implicitWidth
            implicitHeight: clockDateLayout.implicitHeight
            width: implicitWidth
            height: implicitHeight
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight
            Layout.alignment: Qt.AlignVCenter

            RowLayout {
                id: clockDateLayout

                anchors.fill: parent
                spacing: Constants.size2Xs

                ThemedText {
                    id: baseTimeText

                    text: {
                        let t = SystemInfoService.currentTime;
                        if (SettingsService.clock24h)
                            return Qt.formatDateTime(t, "HH:mm");

                        let h = t.getHours() % 12 || 12;
                        let m = t.getMinutes().toString().padStart(2, "0");
                        return h + ":" + m;
                    }
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    font.features: ({ "tnum": 1 })
                    Layout.alignment: Qt.AlignVCenter
                }

                ThemedText {
                    id: secondsText

                    text: Qt.formatDateTime(SystemInfoService.currentTime, ":ss")
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    font.features: ({ "tnum": 1 })
                    color: Theme.muted
                    visible: SettingsService.clockSeconds
                    Layout.preferredWidth: Math.ceil(secondsMetrics.width)
                    Layout.alignment: Qt.AlignVCenter
                }

                ThemedText {
                    id: apText

                    text: SystemInfoService.currentTime.getHours() >= 12 ? "PM" : "AM"
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: Theme.accent
                    visible: !SettingsService.clock24h
                    Layout.alignment: Qt.AlignVCenter
                }

                ThemedText {
                    id: dateSeparator

                    text: "•"
                    customSize: Constants.sizeXs - 2
                    color: Theme.muted
                    visible: SettingsService.clockShowDate
                    Layout.alignment: Qt.AlignVCenter
                }

                ThemedText {
                    id: dateText

                    text: Qt.formatDateTime(SystemInfoService.currentTime, "ddd, d MMM")
                    font.family: Tokens.displayFontFamily
                    color: Theme.muted
                    font.bold: true
                    visible: SettingsService.clockShowDate
                    Layout.alignment: Qt.AlignVCenter
                }

            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                enabled: root.clickable
                onClicked: (mouse) => AppState.toggleWidget(
                    mouse.button === Qt.RightButton ? "controlCenter" : root.clickWidget
                )
            }

        }

        RecordingIndicator {
            id: recIndicator

            customHeight: Constants.size2Xl
            Layout.alignment: Qt.AlignVCenter
        }

    }

}
