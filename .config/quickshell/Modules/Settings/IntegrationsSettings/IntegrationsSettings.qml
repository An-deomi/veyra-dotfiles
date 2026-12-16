import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Integrations & Apps"
    pageDescription: "Connect services and configure Veyra's media and content integrations."
    pageIcon: "pixel-apps"

    SettingsBentoGrid {
        id: integrationsGrid

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Default Applications"
            icon: "pixel-star"

            ThemedSelect {
                id: playerSelect

                function syncIndex() {
                    let current = SettingsService.musicPlayer;
                    if (!current || current === "")
                        current = "none";

                    let idx = model.indexOf(current);
                    playerSelect.currentIndex = idx !== -1 ? idx : 0;
                }

                label: "Default Music Player"
                description: "Choose a specific app, or follow any active MPRIS-compatible player with All Players."
                model: {
                    let players = ["none", "all"];
                    for (let i = 0; i < MprisService.availablePlayers.length; i++) {
                        let p = MprisService.availablePlayers[i];
                        if (players.indexOf(p.id) === -1)
                            players.push(p.id);
                    }
                    if (SettingsService.musicPlayer && players.indexOf(SettingsService.musicPlayer) === -1 && SettingsService.musicPlayer !== "custom" && SettingsService.musicPlayer !== "none" && SettingsService.musicPlayer !== "")
                        players.push(SettingsService.musicPlayer);

                    if (players.indexOf("custom") === -1)
                        players.push("custom");

                    return players;
                }
                Component.onCompleted: syncIndex()
                onModelChanged: syncIndex()
                onActivated: (index) => {
                    let player = model[index];
                    if (player === "none" || player === "all") {
                        SettingsService.musicPlayer = player;
                        SettingsService.musicPlayerCommand = "";
                    } else {
                        SettingsService.musicPlayer = player;
                        if (player !== "custom") {
                            let playerObj = MprisService.getPlayerById(player);
                            if (playerObj)
                                SettingsService.musicPlayerCommand = playerObj.exec;
                            else
                                SettingsService.musicPlayerCommand = player;
                        }
                    }
                }
                textMap: {
                    let map = {
                        "none": "None"
                    };
                    for (let i = 0; i < MprisService.availablePlayers.length; i++) {
                        let p = MprisService.availablePlayers[i];
                        map[p.id] = p.name;
                    }
                    map["all"] = "All Players (Automatic)";
                    map["custom"] = "Custom Command";
                    return map;
                }
                iconMap: {
                    "spotify": "spotify",
                    "youtube-music": "youtube",
                    "mpd": "pixel-music",
                    "kew": "pixel-music",
                    "vlc": "pixel-music",
                    "mpv": "pixel-music",
                    "all": "pixel-music",
                    "custom": "pixel-terminal"
                }

                Connections {
                    function onMusicPlayerChanged() {
                        playerSelect.syncIndex();
                    }

                    target: SettingsService
                }

                Connections {
                    function onAvailablePlayersChanged() {
                        playerSelect.syncIndex();
                    }

                    target: MprisService
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeMd
                visible: SettingsService.musicPlayer === "custom"

                VeyraTextField {
                    Layout.fillWidth: true
                    placeholderText: "Command to launch music player..."
                    text: SettingsService.musicPlayerCommand
                    showSubmitHint: true
                    onEditingFinished: {
                        SettingsService.musicPlayerCommand = text;
                    }
                }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            collapsible: true
            title: "Quotes"
            icon: "pixel-quote"
            showDividers: false

            ThemedSelect {
                label: "Quote Category"
                description: "Used by quote widget"
                model: QuoteService.categories
                currentIndex: {
                    let idx = model.indexOf(SettingsService.quoteCategory);
                    return idx !== -1 ? idx : 0;
                }
                onActivated: (index) => {
                    SettingsService.quoteCategory = model[index];
                }
            }
        }
    }
}
