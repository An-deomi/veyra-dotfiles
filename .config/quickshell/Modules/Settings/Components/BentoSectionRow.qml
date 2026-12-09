import QtQuick
import QtQuick.Layouts
import qs.Core

GridLayout {
    id: root

    property int breakpoint: 740
    property int maxColumns: 2

    Layout.fillWidth: true
    columns: width >= breakpoint ? maxColumns : 1
    columnSpacing: Constants.sizeMd
    rowSpacing: Constants.sizeMd
}
