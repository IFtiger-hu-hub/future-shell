import QtQuick
import Quickshell
import "../theme"
import "../../dock" as DockMod

// Hosts the unified AppLauncher directly inside PopupOverlay / Md3CellSplitHost
// within the same Quickshell process so switching between the launcher and any
// other TrayBar icon morphs in one surface with zero duplicate singletons.
Item {
    id: unifiedRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    // Signals PopoverPlate inside AppLauncher.qml to suppress its duplicate
    // backdrop/shadows since Md3CellSplitHost already renders the liquid plate.
    readonly property bool cellSplitActive: true

    readonly property bool horizontalBar: ThemeState.edgeFor(unifiedRoot.screenName) === "top"
        || ThemeState.edgeFor(unifiedRoot.screenName) === "bottom"
    readonly property int hostW: unifiedRoot.screen ? unifiedRoot.screen.width : 1280
    readonly property int hostH: unifiedRoot.screen ? unifiedRoot.screen.height : 800
    readonly property real preferredWidth: Math.min(hostW - ThemeState.sc(horizontalBar ? 32 : 96), 900)
    readonly property real preferredHeight: Math.max(420, Math.min(hostH - ThemeState.sc(horizontalBar ? 140 : 64), 610))
    readonly property int preferredCornerRadius: 24
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    function activateFocus() {
        appLauncher.opened = false;
        appLauncher.opened = true;
    }

    QtObject {
        id: dockViewAdapter
        readonly property var screen: unifiedRoot.screen
        readonly property bool settingsHere: false
        function toggleSettings() {
            ThemeState.togglePopup("settings", unifiedRoot.screenName);
        }
        function dismissPopups() {
            ThemeState.closePopups();
        }
    }

    DockMod.AppLauncher {
        id: appLauncher
        anchors.fill: parent
        dockView: dockViewAdapter
        opened: unifiedRoot.isOpen
    }
}
