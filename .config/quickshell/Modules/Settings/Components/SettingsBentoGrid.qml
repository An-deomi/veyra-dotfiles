import QtQuick
import QtQuick.Layouts
import qs.Core

// Responsive 2-column Bento layout grid for Settings pages.
// Half-width items set Layout.preferredWidth: 1; full-row items set Layout.columnSpan: grid.columns.
GridLayout {
    id: root

    property int breakpoint: 720
    property int maxColumns: 2
    property string subTabKey: ""

    Layout.fillWidth: true
    Layout.fillHeight: false
    columns: width >= breakpoint ? maxColumns : 1
    columnSpacing: Tokens.spaceMd
    rowSpacing: Tokens.spaceMd
}
