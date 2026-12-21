import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property string rawQuery: ""
    property bool launcherOpen: true
    property bool isYawning: false
    property int resultCount: -1
    property string activeCategory: "All"

    readonly property string trimmedQuery: String(rawQuery || "").trim()
    readonly property var clerkState: {
        const q = root.trimmedQuery;
        const qLower = q.toLowerCase();
        if (q.startsWith("="))
            return { frame: 1, tag: "CALC", caption: "Checking the numbers..." };
        if (q.startsWith(">"))
            return { frame: 2, tag: "SHELL", caption: "Careful with that." };
        if (q.startsWith(":"))
            return { frame: 0, tag: "EMOJI", caption: "Expressing feelings?" };
        if (q.startsWith("!"))
            return { frame: 1, tag: "WEB", caption: "Sending a courier out..." };
        if (qLower === "cb" || qLower.startsWith("cb "))
            return { frame: 1, tag: "CLIP", caption: "Checking the back room..." };
        if (qLower === "g" || qLower.startsWith("g ") || root.activeCategory === "Games")
            return { frame: 2, tag: "ARCADE", caption: "Pick your cartridge." };
        if (qLower === "v" || qLower.startsWith("v "))
            return { frame: 0, tag: "VIBE", caption: "Swapping the mood cartridge..." };
        if (q !== "" && root.resultCount === 0)
            return { frame: 3, tag: "EMPTY", caption: "Nothing on the shelves..." };
        if (q === "" && root.isYawning)
            return { frame: 3, tag: "IDLE", caption: "Window shopping again?" };
        if (q === "")
            return { frame: 0, tag: "DESK", caption: "What are we opening today?" };
        return { frame: 0, tag: "FIND", caption: "Searching the shelves..." };
    }

    function resetIdle() {
        root.isYawning = false;
        if (root.launcherOpen && root.trimmedQuery === "")
            idleYawnTimer.restart();
        else
            idleYawnTimer.stop();
    }

    onTrimmedQueryChanged: {
        root.isYawning = false;
        if (root.launcherOpen && root.trimmedQuery === "")
            idleYawnTimer.restart();
        else
            idleYawnTimer.stop();
    }

    onLauncherOpenChanged: {
        if (root.launcherOpen)
            root.resetIdle();
        else {
            idleYawnTimer.stop();
            root.isYawning = false;
        }
    }

    implicitHeight: 64

    Timer {
        id: idleYawnTimer

        interval: 5000
        repeat: false
        running: root.launcherOpen && root.trimmedQuery === ""
        onTriggered: root.isYawning = true
    }

    Card {
        anchors.fill: parent
        backgroundColor: Tokens.surface1
        cardRadius: Tokens.radiusMd
        contentPadding: 4
        shadowOffset: Tokens.cardShadowOffset

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 8
            spacing: 10

            Rectangle {
                id: portraitFrame

                Layout.preferredWidth: 52
                Layout.preferredHeight: 52
                Layout.alignment: Qt.AlignVCenter
                radius: Tokens.radiusSm
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Theme.accent

                Item {
                    width: 48
                    height: 48
                    anchors.centerIn: parent
                    clip: true

                    Image {
                        source: "file://" + Quickshell.shellDir + "/assets/pixel/launcher_npc.png"
                        width: 192
                        height: 48
                        x: -root.clerkState.frame * 48
                        y: 0
                        smooth: false
                        mipmap: false
                        cache: false
                        asynchronous: false
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    ThemedText {
                        id: npcEyebrow

                        text: "CLERK"
                        customSize: 9
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        font.letterSpacing: 1
                        color: Tokens.textMuted
                    }

                    Rectangle {
                        implicitWidth: modeTagText.implicitWidth + 10
                        implicitHeight: 16
                        radius: Tokens.radiusXs
                        color: Tokens.surfaceAccentWarm
                        border.width: 1
                        border.color: Theme.accent

                        ThemedText {
                            id: modeTagText

                            anchors.centerIn: parent
                            text: root.clerkState.tag
                            customSize: 9
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: Theme.accent
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                ThemedText {
                    id: statusCaption

                    Layout.fillWidth: true
                    text: root.clerkState.caption
                    customSize: Constants.sizeMd - 1
                    font.weight: Font.DemiBold
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }
    }
}
