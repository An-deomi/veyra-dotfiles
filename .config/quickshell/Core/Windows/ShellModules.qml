import QtQuick
import qs.Core.Components
import qs.Modules.Clipboard
import qs.Modules.Emoji
import qs.Modules.KeybindsCheatSheet
import qs.Modules.Launcher
import qs.Modules.LockScreen
import qs.Modules.Settings
import qs.Modules.WallpaperSelector

Item {
    id: root

    // Pass the one live notification service instance to the Settings window.
    property var notificationService: null

    // Bar & media sockets — hosted by the active bar style overlay
    // (IslandBar / ConvexDesktop / GamingOverlay), never by standalone windows.

    // Application & drawer widgets
    WidgetLoader {
        widgetId: "launcher"
        asynchronous: true

        sourceComponent: Component {
            Launcher {
            }

        }

    }

    WidgetLoader {
        widgetId: "clipboard"
        asynchronous: true

        sourceComponent: Component {
            Clipboard {
            }

        }

    }

    WidgetLoader {
        widgetId: "wallpaper"
        asynchronous: true
        keepAlive: true

        sourceComponent: Component {
            WallpaperSelector {
            }

        }

    }

    WidgetLoader {
        widgetId: "emoji"
        asynchronous: true

        sourceComponent: Component {
            EmojiPicker {
            }

        }

    }

    // Standalone application windows
    WidgetLoader {
        widgetId: "veyra_keybinds"
        exclusive: false
        asynchronous: true

        sourceComponent: Component {
            KeybindsCheatSheet {
            }
        }
    }

    WidgetLoader {
        widgetId: "veyra_settings"
        exclusive: false
        asynchronous: true

        sourceComponent: Component {
            Settings {
                notificationService: root.notificationService
            }
        }
    }

    LockScreen {
        id: lockScreen
    }

}
