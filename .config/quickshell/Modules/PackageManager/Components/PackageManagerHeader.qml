import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

AppHeader {
    id: headerRoot

    required property var managerRoot
    property var contentComp: null
    readonly property alias searchField: searchField

    title: {
        if (managerRoot.actionMode === "install") {
            if (managerRoot.selectedCategory === "all")
                return "Discover Packages";
            if (managerRoot.selectedCategory === "featured")
                return "Featured Packages";
            return managerRoot.selectedCategory.charAt(0).toUpperCase() + managerRoot.selectedCategory.slice(1);
        }

        if (managerRoot.actionMode === "remove")
            return "Installed Packages";

        return "System Updates";
    }
    category: "PACMAN & AUR"
    icon: managerRoot.actionMode === "update" ? "update" : (managerRoot.actionMode === "remove" ? "box" : "packagemanager-icon")
    subtitle: {
        if (managerRoot.isSearching)
            return "Searching packages...";

        if (managerRoot.actionMode === "update")
            return managerRoot.allResults.length > 0 ? (managerRoot.allResults.length + " updates available") : "All packages up to date";

        if (managerRoot.searchText.length > 0)
            return managerRoot.resultsModel.count + " packages found";

        if (managerRoot.actionMode === "remove")
            return managerRoot.resultsModel.count + " packages installed";

        return managerRoot.selectedCategory === "all"
            ? "Browse Veyra suggestions · search for any Pacman/AUR package"
            : "Curated software and community repositories";
    }
    showDivider: true

    Rectangle {
        Layout.preferredWidth: 260
        Layout.preferredHeight: 36
        color: "transparent"
        Layout.alignment: Qt.AlignVCenter

        ThemedSearchBar {
            id: searchField

            anchors.fill: parent
            preferredHeight: 36
            backgroundColor: Theme.bgTertiary
            backgroundRadius: Chrome.radiusMd
            customSize: Constants.sizeSm
            placeholderText: managerRoot.actionMode === "update" ? "Filter updates (/)..." : (managerRoot.actionMode === "remove" ? "Search installed (/)..." : "Search to install (/)...")
            text: managerRoot.searchText
            onSearchRequested: (text) => {
                managerRoot.searchText = text;
                managerRoot.stopSearchTimers();
                managerRoot.restartDebounceTimer();
            }
            textField.onTextChanged: {
                if (searchField.textField.text.length > 0 && !searchField.textField.activeFocus)
                    searchField.textField.forceActiveFocus();

            }
            textField.Keys.onPressed: function(event) {
                if (event.key === Qt.Key_Escape) {
                    if (managerRoot.searchText !== "") {
                        managerRoot.searchText = "";
                        event.accepted = true;
                        return ;
                    }
                    if (headerRoot.contentComp)
                        headerRoot.contentComp.focusListView();
                    else
                        searchField.textField.focus = false;
                    event.accepted = true;
                    return ;
                }
                managerRoot.handleKeyPress(event, true);
            }
        }

    }

}
