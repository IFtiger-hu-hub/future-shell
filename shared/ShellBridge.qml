pragma Singleton

import QtQuick
import Quickshell

// Acyclic in-process event bus connecting tray/ and dock/ modules inside a single ShellRoot.
Singleton {
    id: root

    property bool helperReady: false

    signal launcherRequested(string action, string screenName, string edge, int rimCoord, int alongCoord, int barStart, int barSpan, int barRadius)
    signal shadeRequested(string action, var handles)
    signal morphFeelChangedExternally(string feel)

    function requestLauncherMeta() {
        launcherRequested("meta", "", "", 0, 0, 0, 0, 26);
    }

    function requestLauncherOn(screenName) {
        launcherRequested("launcher", screenName || "", "", 0, 0, 0, 0, 26);
    }

    function requestLauncherAt(screenName, edge, rimCoord, alongCoord, barStart, barSpan, barRadius) {
        launcherRequested(
            "launcher-at",
            screenName || "",
            edge || "",
            Math.round(rimCoord || 0),
            Math.round(alongCoord || 0),
            Math.round(barStart || 0),
            Math.round(barSpan || 0),
            barRadius > 0 ? Math.round(barRadius) : 26
        );
    }

    function requestDismissDock() {
        launcherRequested("dismiss", "", "", 0, 0, 0, 0, 26);
    }

    function requestShade(action, handles) {
        shadeRequested(String(action || ""), handles || []);
    }

    function broadcastMorphFeel(feel) {
        if (feel === "smooth" || feel === "honey" || feel === "bouncy")
            morphFeelChangedExternally(feel);
    }
}
