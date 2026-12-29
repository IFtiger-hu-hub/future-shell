pragma Singleton

import QtQuick
import Quickshell

// Acyclic in-process event bus connecting tray/ and dock/ modules inside a single ShellRoot.
Singleton {
    id: root

    property bool helperReady: false

    // Lightweight UI Arbiter: enforces a single active expanded surface across dock/ and tray/.
    property string activeSurfaceOwner: ""   // "dock" | "tray" | ""
    property string activeSurfaceId: ""
    property string activeSurfaceScreen: ""

    signal launcherRequested(string action, string screenName, string edge, int rimCoord, int alongCoord, int barStart, int barSpan, int barRadius)
    signal shadeRequested(string action, var handles)
    signal morphFeelChangedExternally(string feel)
    signal raiseAppRequested(string appId, string title)
    signal surfacePreempted(string prevOwner, string prevId, string newOwner, string newId)
    signal surfaceReleased(string owner, string id)
    signal helperSendRequested(string jsonLine)
    signal launcherBadgeReceived(string uri, var props)
    signal sysMonitorReceived(var payload)
    signal stocksQuoteReceived(var payload)
    signal activityLinkingChanged()

    function sendHelperCommand(cmdObj) {
        if (!helperReady || !cmdObj)
            return false;
        helperSendRequested(JSON.stringify(cmdObj));
        return true;
    }

    function claimSurface(owner, id, screenName) {
        const nextOwner = String(owner || "").trim();
        const nextId = String(id || "").trim();
        const nextScreen = String(screenName || "").trim();
        if (nextOwner === "" || nextId === "")
            return;
        const prevOwner = root.activeSurfaceOwner;
        const prevId = root.activeSurfaceId;
        const prevScreen = root.activeSurfaceScreen;
        const changedOwner = prevOwner !== "" && (prevOwner !== nextOwner || (prevOwner === "dock" && prevScreen !== "" && nextScreen !== "" && prevScreen !== nextScreen));
        root.activeSurfaceOwner = nextOwner;
        root.activeSurfaceId = nextId;
        root.activeSurfaceScreen = nextScreen;
        if (changedOwner)
            root.surfacePreempted(prevOwner, prevId, nextOwner, nextId);
    }

    function releaseSurface(owner, id) {
        const own = String(owner || "").trim();
        const sid = String(id || "").trim();
        if (root.activeSurfaceOwner !== own)
            return;
        if (sid !== "" && root.activeSurfaceId !== sid)
            return;
        const prevId = root.activeSurfaceId;
        root.activeSurfaceOwner = "";
        root.activeSurfaceId = "";
        root.activeSurfaceScreen = "";
        root.surfaceReleased(own, prevId);
    }

    function isSurfaceActive(owner, id) {
        return root.activeSurfaceOwner === String(owner || "") && (id === undefined || root.activeSurfaceId === String(id || ""));
    }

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

    function requestRaiseApp(appId, title) {
        const a = String(appId || "").trim();
        const t = String(title || "").trim();
        if (a !== "" || t !== "")
            raiseAppRequested(a, t);
    }
}
