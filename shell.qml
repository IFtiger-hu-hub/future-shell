//@ pragma RenderControl
//@ pragma UseQApplication

import QtQuick
import Quickshell
import Quickshell.Io
import "./dock" as DockMod
import "./tray/theme"
import "./tray/services"
import "./tray/modules"
import "./widgets" as WidgetsMod

ShellRoot {
    id: shellRoot

    IpcHandler {
        target: "md3"
        function popup(name: string): void {
            if (name === "" || name === "close") {
                ThemeState.closePopups();
            } else {
                const scr = ThemeState.activeScreenName !== ""
                    ? ThemeState.activeScreenName
                    : (Quickshell.screens.length > 0 && Quickshell.screens[0] ? Quickshell.screens[0].name : "");
                ThemeState.togglePopup(name, scr);
            }
        }
        function popupOn(name: string, screenName: string): void {
            if (name === "" || name === "close")
                ThemeState.closePopups();
            else
                ThemeState.togglePopup(name, screenName);
        }
        function setHideMode(mode: string): void {
            if (["always", "auto", "dodge-active", "dodge-maximized", "dodge-windows"].indexOf(mode) !== -1)
                ThemeState.setSetting("barHideMode", mode);
        }
        function setShape(shape: string): void {
            if (shape === "capsule" || shape === "inverted")
                ThemeState.setSetting("barShape", shape);
        }
        function setEdge(screenName: string, edge: string): void {
            if (!ThemeState.validEdge(edge))
                return;
            if (!screenName || screenName === "all")
                ThemeState.setAllScreensEdge(edge);
            else
                ThemeState.setScreenEdge(screenName, edge);
        }
        function setOffset(screenName: string, ratio: real): void {
            if (!screenName || screenName === "all")
                ThemeState.setAllScreensOffset(ratio);
            else
                ThemeState.setScreenOffset(screenName, ratio);
        }
    }

    Wallpaper {}
    WidgetsMod.DesktopWidgetsLayer {}

    Variants {
        model: DockMod.Screens.activeScreens
        DockMod.Dock {}
    }

    TrayBar {}
    PopupOverlay {}

    LazyLoader {
        active: SystemServices.activeToasts.length > 0
        NotificationToast {}
    }

    LazyLoader {
        active: DockMod.Config.widgetOn("Translate")
        DockMod.TranslateCursorPill {}
    }
}
