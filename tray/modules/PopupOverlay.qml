import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"
import "../../widgets" as WidgetsMod

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: overlayWin
        required property var modelData
        screen: modelData

        readonly property string screenName: screen ? screen.name : "0"
        readonly property bool isTrayMenuValid: ThemeState.activeTrayMenuHandle !== null
            || (ThemeState.activeTrayMenuActions || []).length > 0
        readonly property bool isOpen: ThemeState.activePopup !== ""
            && (ThemeState.activePopup !== "traymenu" || isTrayMenuValid)
            && (ThemeState.activeScreenName === "" || ThemeState.activeScreenName === screenName)
        readonly property string currentPopup: isOpen ? ThemeState.activePopup : ""

        property string latchedPopup: ""
        property bool keepAlive: false
        readonly property string effectivePopup: isOpen ? ThemeState.activePopup : latchedPopup

        property int kbFocusMode: WlrKeyboardFocus.None
        property real _lastW: ThemeState.sc(360)
        property real _lastH: ThemeState.sc(400)
        property int _lastRadius: ThemeState.sc(32)
        property int _lastEdgeOffset: ThemeState.sc(18)
        // Tiered cache policy: keep only lightweight frequent micro-panels warm
        // for 30s; free heavy popups (launcher, quicksettings, notifications) promptly.
        readonly property bool warmCachePopup: latchedPopup === "wifi"
            || latchedPopup === "bluetooth"
            || latchedPopup === "brightness"
            || latchedPopup === "brightness-osd"
            || latchedPopup === "sound"
            || latchedPopup === "sound-osd"
            || latchedPopup === "battery"

        readonly property bool isOsdPopup: ThemeState.activePopup === "sound-osd"
            || ThemeState.activePopup === "brightness-osd"
        readonly property bool interactivePopupOpen: overlayWin.isOpen && !isOsdPopup

        visible: true

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.namespace: "dock"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: overlayWin.kbFocusMode
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        readonly property bool validMaskBounds: overlayWin.isOpen
            && splitHost.visualBounds.width > 0
            && splitHost.visualBounds.height > 0

        readonly property rect inputBounds: {
            if (overlayWin.interactivePopupOpen && overlayWin.width > 1 && overlayWin.height > 1) {
                const e = splitHost.edge || ThemeState.edgeFor(overlayWin.screenName);
                const rim = splitHost.rimCoord;
                if (rim > 0 && isFinite(rim)) {
                    if (e === "bottom")
                        return Qt.rect(0, 0, overlayWin.width, Math.max(1, Math.floor(rim)));
                    if (e === "top") {
                        const y0 = Math.max(0, Math.ceil(rim));
                        return Qt.rect(0, y0, overlayWin.width, Math.max(1, overlayWin.height - y0));
                    }
                    if (e === "left") {
                        const x0 = Math.max(0, Math.ceil(rim));
                        return Qt.rect(x0, 0, Math.max(1, overlayWin.width - x0), overlayWin.height);
                    }
                    if (e === "right")
                        return Qt.rect(0, 0, Math.max(1, Math.floor(rim)), overlayWin.height);
                }
            }
            if (overlayWin.validMaskBounds)
                return splitHost.visualBounds;
            return Qt.rect(0, 0, 1, 1);
        }

        mask: Region {
            x: overlayWin.inputBounds.x
            y: overlayWin.inputBounds.y
            width: overlayWin.inputBounds.width
            height: overlayWin.inputBounds.height
        }

        BackgroundEffect.blurRegion: Region {
            x: splitHost.blurActive ? splitHost.blurBounds.x : 0
            y: splitHost.blurActive ? splitHost.blurBounds.y : 0
            width: splitHost.blurActive ? splitHost.blurBounds.width : 0
            height: splitHost.blurActive ? splitHost.blurBounds.height : 0
            radius: splitHost.blurActive ? splitHost.blurRadius : 0
        }

        function updateFocusFor(popupName, fromSwitch) {
            if (!overlayWin.isOpen || popupName === "sound-osd" || popupName === "brightness-osd") {
                overlayWin.kbFocusMode = WlrKeyboardFocus.None;
                return;
            }
            const wantExclusive = popupName === "clipboard"
                || popupName === "desktops"
                || popupName === "launcher";
            overlayWin.kbFocusMode = wantExclusive
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.OnDemand;
            Qt.callLater(() => {
                if (!overlayWin.isOpen)
                    return;
                if (contentLoader.item && contentLoader.item.activateFocus)
                    contentLoader.item.activateFocus();
                else
                    splitHost.restoreFocus();
            });
        }

        onCurrentPopupChanged: {
            if (currentPopup !== "") {
                idleUnloadTimer.stop();
                keepAlive = true;
                const switching = latchedPopup !== "" && latchedPopup !== currentPopup && splitHost.sUnfold >= 0.22;
                if (switching) {
                    switchFade.restart();
                    splitHost.resetSwitchGrace();
                } else {
                    switchFade.stop();
                    contentWrap.switchOpacity = 1.0;
                }
                latchedPopup = currentPopup;
                updateFocusFor(currentPopup, switching);
            } else {
                kbFocusMode = WlrKeyboardFocus.None;
                switchFade.stop();
            }
        }

        Timer {
            id: idleUnloadTimer
            interval: overlayWin.warmCachePopup ? 15000 : 350
            repeat: false
            onTriggered: {
                if (!overlayWin.isOpen && !splitHost.alive) {
                    const wasHeavy = !overlayWin.warmCachePopup;
                    overlayWin.keepAlive = false;
                    overlayWin.latchedPopup = "";
                    if (wasHeavy)
                        Qt.callLater(() => gc());
                }
            }
        }

        Component.onCompleted: {
            ThemeState.setPopupAlive("overlay:" + screenName, splitHost.alive);
            if (currentPopup !== "") {
                keepAlive = true;
                latchedPopup = currentPopup;
                updateFocusFor(currentPopup, false);
            }
        }
        Component.onDestruction: ThemeState.setPopupAlive("overlay:" + screenName, false)

        Connections {
            target: contentLoader.item
            ignoreUnknownSignals: true
            function onPreferredWidthChanged() {
                if (contentLoader.item && contentLoader.item.preferredWidth > 0)
                    overlayWin._lastW = contentLoader.item.preferredWidth;
            }
            function onPreferredHeightChanged() {
                if (contentLoader.item && contentLoader.item.preferredHeight > 0)
                    overlayWin._lastH = contentLoader.item.preferredHeight;
            }
        }

        // Click-outside catcher beneath splitHost: dismisses interactive popups
        // immediately even when clicking empty desktop wallpaper.
        MouseArea {
            id: outsideDismissArea
            anchors.fill: parent
            z: 0
            visible: overlayWin.interactivePopupOpen
            enabled: visible
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: mouse => {
                if (splitHost.resizing)
                    return;
                const vb = splitHost.visualBounds;
                const pad = splitHost.resizable ? 10 : 0;
                const inPopup = vb.width > 0 && vb.height > 0
                    && mouse.x >= (vb.x - pad) && mouse.x <= (vb.x + vb.width + pad)
                    && mouse.y >= (vb.y - pad) && mouse.y <= (vb.y + vb.height + pad);
                if (inPopup)
                    return;
                ThemeState.closePopups();
            }
        }

        Md3CellSplitHost {
            id: splitHost
            z: 1
            anchors.fill: parent
            open: overlayWin.isOpen
            popupKey: overlayWin.effectivePopup !== "" ? ("tray:" + overlayWin.effectivePopup) : ""
            resizable: overlayWin.interactivePopupOpen && overlayWin.effectivePopup !== "traymenu"
            cornerRadius: contentLoader.item ? contentLoader.item.preferredCornerRadius : overlayWin._lastRadius
            edgeOffset: contentLoader.item ? contentLoader.item.preferredEdgeOffset : overlayWin._lastEdgeOffset
            panelWidth: contentLoader.item ? contentLoader.item.preferredWidth : overlayWin._lastW
            panelHeight: contentLoader.item ? contentLoader.item.preferredHeight : overlayWin._lastH
            focus: overlayWin.isOpen
            Keys.onEscapePressed: ThemeState.closePopups()

            onAliveChanged: {
                ThemeState.setPopupAlive("overlay:" + overlayWin.screenName, alive);
                if (alive) {
                    idleUnloadTimer.stop();
                    overlayWin.keepAlive = true;
                } else if (!overlayWin.isOpen) {
                    idleUnloadTimer.restart();
                }
            }

            Item {
                id: contentWrap
                anchors.fill: parent
                property real switchOpacity: 1.0
                opacity: switchOpacity

                NumberAnimation {
                    id: switchFade
                    target: contentWrap
                    property: "switchOpacity"
                    from: 0.45
                    to: 1.0
                    duration: 135
                    easing.type: Easing.OutCubic
                }

                Loader {
                    id: contentLoader
                    anchors.fill: parent
                    active: splitHost.alive || overlayWin.keepAlive
                    sourceComponent: {
                        switch (overlayWin.effectivePopup) {
                        case "quicksettings": return quickSettingsComp;
                        case "wifi": return wifiComp;
                        case "bluetooth": return bluetoothComp;
                        case "brightness": return brightnessComp;
                        case "brightness-osd": return brightnessOsdComp;
                        case "sound": return soundComp;
                        case "sound-osd": return soundOsdComp;
                        case "battery": return batteryComp;
                        case "notifications": return notificationsComp;
                        case "clipboard": return clipboardComp;
                        case "desktops": return desktopsComp;
                        case "settings": return settingsComp;
                        case "widgetstore": return widgetStoreComp;
                        case "traymenu": return trayMenuComp;
                        case "launcher": return launcherComp;
                        default: return null;
                        }
                    }
                    onLoaded: {
                        if (item) {
                            if (item.preferredWidth > 0)
                                overlayWin._lastW = item.preferredWidth;
                            if (item.preferredHeight > 0)
                                overlayWin._lastH = item.preferredHeight;
                            if (item.preferredCornerRadius > 0)
                                overlayWin._lastRadius = item.preferredCornerRadius;
                            if (item.preferredEdgeOffset > 0)
                                overlayWin._lastEdgeOffset = item.preferredEdgeOffset;
                        }
                        if (overlayWin.isOpen) {
                            Qt.callLater(() => {
                                if (!overlayWin.isOpen)
                                    return;
                                if (contentLoader.item && contentLoader.item.activateFocus)
                                    contentLoader.item.activateFocus();
                            });
                        }
                    }
                }
            }
        }

        Component {
            id: quickSettingsComp
            QuickSettingsPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "quicksettings"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: wifiComp
            WifiPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "wifi"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: bluetoothComp
            BluetoothPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "bluetooth"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: brightnessComp
            BrightnessPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "brightness"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: soundComp
            SoundPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "sound"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: soundOsdComp
            QuickOsdPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                mode: "sound"
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "sound-osd"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: brightnessOsdComp
            QuickOsdPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                mode: "brightness"
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "brightness-osd"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: batteryComp
            BatteryPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "battery"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: notificationsComp
            NotificationPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "notifications"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: clipboardComp
            ClipboardPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "clipboard"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: desktopsComp
            VirtualDesktopPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "desktops"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: settingsComp
            TraySettingsPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "settings"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: widgetStoreComp
            WidgetsMod.WidgetStorePopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "widgetstore"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: trayMenuComp
            Md3TrayMenu {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "traymenu"
                hostSettled: splitHost.settled
            }
        }

        Component {
            id: launcherComp
            UnifiedLauncherPopup {
                screen: overlayWin.screen
                screenName: overlayWin.screenName
                isOpen: overlayWin.isOpen && ThemeState.activePopup === "launcher"
                hostSettled: splitHost.settled
            }
        }
    }
}
