import QtQuick
import qs.Core.Services

// Configurable transparent horizontal spacer for dynamic bar widget lanes.
Item {
    id: root

    property var widgetConfig: ({})
    property bool compact: false
    readonly property int spacerWidth: Math.max(4, Math.min(160, Math.round(Number(widgetConfig && widgetConfig.width) || (compact ? 8 : 16))))

    implicitWidth: spacerWidth
    implicitHeight: compact ? 20 : SettingsService.barWidgetHeight
    width: implicitWidth
    height: implicitHeight
}
