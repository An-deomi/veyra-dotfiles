import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Services
import qs.Core.Windows

Item {
    id: root

    property string widgetId: "quicknote"
    property bool isOpen: false
    property bool _closing: false
    readonly property bool _visible: contentLoader.item ? contentLoader.item._visible : false

    signal widgetOpened()
    signal widgetClosed()
    signal fullyClosed()

    onIsOpenChanged: {
        if (root.isOpen) {
            root._closing = false;
            if (contentLoader.item && contentLoader.item.isOpen !== true)
                contentLoader.item.isOpen = true;
        } else {
            if (contentLoader.item) {
                root._closing = true;
                if (contentLoader.item.isOpen !== false)
                    contentLoader.item.isOpen = false;
            } else {
                root._closing = false;
            }
        }
    }

    Loader {
        id: contentLoader

        anchors.fill: parent
        active: root.isOpen || root._closing
        sourceComponent: sidebarComponent
        onStatusChanged: {
            if (status === Loader.Ready && item)
                item.isOpen = root.isOpen;

        }
    }

    Connections {
        function onIsOpenChanged() {
            if (contentLoader.item && root.isOpen !== contentLoader.item.isOpen)
                root.isOpen = contentLoader.item.isOpen;

        }

        function onWidgetOpened() {
            root.widgetOpened();
        }

        function onWidgetClosed() {
            root.widgetClosed();
        }

        function onFullyClosed() {
            root._closing = false;
            root.fullyClosed();
        }

        target: contentLoader.item
        ignoreUnknownSignals: true
    }

    // SidebarWindow for convex mode (left side, vertical)
    Component {
        id: sidebarComponent

        SidebarWindow {
            id: sidebarWindow

            widgetId: root.widgetId
            isOpen: root.isOpen
            anchors.fill: parent
            positionAtLeft: true
            backgroundColor: Theme.bg
            preferredWidth: sideContent.implicitWidth + (Constants.sizeLg * 2) + 8
            contentHeight: sideContent.implicitHeight

            QuickNoteWidget {
                id: sideContent

                Layout.fillWidth: true
                Layout.fillHeight: false
            }

        }

    }

    Binding on isOpen {
        value: AppState.isWidgetOpen(root.widgetId)
    }

}
