pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../shared"

// Routes `qs ipc call dock <action>` to the dock on the screen KWin
// considers active (the one holding the cursor / focused window).
//
//   qs -p /usr/share/future-dockbar ipc call dock launcher
//   qs -p /usr/share/future-dockbar ipc call dock settings
//   qs -p /usr/share/future-dockbar ipc call dock reveal
//   qs -p /usr/share/future-dockbar ipc call dock dismiss
//   qs -p /usr/share/future-dockbar ipc call dock folder ~/Downloads
//   qs -p /usr/share/future-dockbar ipc call dock slot 1
//   qs -p /usr/share/future-dockbar ipc call dock openSettings appearance
Singleton {
    id: root

    signal invoked(string action, string screenName)

    property string pendingAction: ""
    property string pendingArg: ""
    property string activeLauncherScreen: ""
    property string pendingLauncherEdge: ""
    property int pendingLauncherRim: 0
    property int pendingLauncherAlong: 0
    property int pendingLauncherBarStart: 0
    property int pendingLauncherBarSpan: 0
    property int pendingLauncherBarRadius: 26

    function request(action) {
        root.pendingAction = action;
        outputProc.running = false;
        outputProc.running = true;
    }

    function metaLauncher() {
        if (root.activeLauncherScreen !== "") {
            root.invoked("close-launcher", root.activeLauncherScreen);
            return;
        }
        root.request("launcher");
    }

    function launcherOn(screenName) {
        if (screenName !== "")
            root.invoked("launcher", screenName);
        else
            root.request("launcher");
    }

    function launcherAt(screenName, edge, rimCoord, alongCoord, barStart, barSpan, barRadius) {
        root.pendingLauncherEdge = edge || "";
        root.pendingLauncherRim = rimCoord;
        root.pendingLauncherAlong = alongCoord;
        root.pendingLauncherBarStart = barStart || 0;
        root.pendingLauncherBarSpan = barSpan || 0;
        root.pendingLauncherBarRadius = barRadius > 0 ? barRadius : 26;
        if (screenName !== "")
            root.invoked("launcher-at", screenName);
        else
            root.request("launcher-at");
    }

    function dismiss() {
        root.invoked("dismiss-all", "");
    }

    Connections {
        target: ShellBridge
        function onLauncherRequested(action, screenName, edge, rimCoord, alongCoord, barStart, barSpan, barRadius) {
            if (action === "meta")
                root.metaLauncher();
            else if (action === "launcher")
                root.launcherOn(screenName);
            else if (action === "launcher-at")
                root.launcherAt(screenName, edge, rimCoord, alongCoord, barStart, barSpan, barRadius);
            else if (action === "dismiss")
                root.dismiss();
        }
    }

    // Decide whether a dock on `screenName` should react to a routed action.
    function targets(target, screenName) {
        const list = Screens.activeScreens || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].name === target)
                return target === screenName;
        }
        return list.length > 0 && list[0] && list[0].name === screenName;
    }

    Process {
        id: outputProc
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector { id: outputOut }
        onExited: code => {
            const name = code === 0 ? outputOut.text.trim() : "";
            root.invoked(root.pendingAction, name);
        }
    }

    IpcHandler {
        target: "dock"

        function launcher(): void { root.metaLauncher(); }
        function launcherOn(screenName: string): void { root.launcherOn(screenName); }
        function launcherAt(screenName: string, edge: string, rimCoord: int, alongCoord: int, barStart: int, barSpan: int, barRadius: int): void {
            root.launcherAt(screenName, edge, rimCoord, alongCoord, barStart, barSpan, barRadius);
        }
        function settings(): void { root.request("settings"); }
        function openSettings(page: string): void {
            if (page !== "")
                Config.settingsPage = page;
            root.request("settings-open");
        }
        function reveal(): void { root.request("reveal"); }
        function dismiss(): void { root.dismiss(); }
        function folder(path: string): void {
            root.pendingArg = path;
            root.request("folder");
        }
        function group(name: string): void {
            root.pendingArg = name;
            root.request("group");
        }
        function slot(index: int): void {
            root.pendingArg = String(index);
            root.request("slot");
        }
        function widget(id: string): void {
            root.pendingArg = id;
            root.request("widget");
        }
    }
}
