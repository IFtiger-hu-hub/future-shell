import QtQuick
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../components"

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
        readonly property bool needsFocusPulse: isOpen
            && (ThemeState.activePopup === "clipboard"
                || ThemeState.activePopup === "desktops"
                || ThemeState.activePopup === "launcher"
                || ThemeState.activePopup === "wifi")
        // Tiered cache policy (Eidos-inspired): keep lightweight frequent micro-panels
        // warm for 30s for instant re-open; free heavy popups right after close.
        readonly property bool warmCachePopup: latchedPopup === "wifi"
            || latchedPopup === "bluetooth"
            || latchedPopup === "brightness"
            || latchedPopup === "sound"
            || latchedPopup === "battery"
            || latchedPopup === "quicksettings"
            || latchedPopup === "notifications"
            || latchedPopup === "launcher"

        visible: splitHost.alive

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        WlrLayershell.namespace: "dock"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: overlayWin.kbFocusMode
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        mask: Region {
            x: splitHost.visualBounds.x
            y: splitHost.visualBounds.y
            width: splitHost.visualBounds.width
            height: splitHost.visualBounds.height
        }

        BackgroundEffect.blurRegion: Region {
            x: splitHost.blurActive ? splitHost.blurBounds.x : 0
            y: splitHost.blurActive ? splitHost.blurBounds.y : 0
            width: splitHost.blurActive ? splitHost.blurBounds.width : 0
            height: splitHost.blurActive ? splitHost.blurBounds.height : 0
            radius: splitHost.blurActive ? splitHost.blurRadius : 0
        }

        function updateFocusFor(popupName, fromSwitch) {
            if (!overlayWin.isOpen) {
                focusPulseTimer.stop();
                overlayWin.kbFocusMode = WlrKeyboardFocus.None;
                return;
            }
            const needPulse = popupName === "clipboard"
                || popupName === "desktops"
                || popupName === "launcher"
                || popupName === "wifi";
            if (needPulse) {
                overlayWin.kbFocusMode = WlrKeyboardFocus.Exclusive;
                focusPulseTimer.restart();
                Qt.callLater(() => {
                    if (!overlayWin.isOpen)
                        return;
                    if (contentLoader.item && contentLoader.item.activateFocus)
                        contentLoader.item.activateFocus();
                    else if (fromSwitch)
                        splitHost.restoreFocus();
                });
            } else {
                focusPulseTimer.stop();
                overlayWin.kbFocusMode = WlrKeyboardFocus.OnDemand;
            }
        }

        onCurrentPopupChanged: {
            if (currentPopup !== "") {
                idleUnloadTimer.stop();
                keepAlive = true;
                const switching = latchedPopup !== "" && latchedPopup !== currentPopup && splitHost.sUnfold >= 0.25;
                contentCloseAnim.stop();
                if (switching) {
                    // Smooth crossfade during continuous liquid glide between icons
                    contentEnterAnim.stop();
                    contentWrap.settle = 1.0;
                    switchFade.restart();
                    splitHost.resetSwitchGrace();
                } else {
                    switchFade.stop();
                    contentWrap.switchOpacity = 1.0;
                    contentEnterAnim.restart();
                }
                latchedPopup = currentPopup;
                updateFocusFor(currentPopup, switching);
            } else {
                focusPulseTimer.stop();
                kbFocusMode = WlrKeyboardFocus.None;
                switchFade.stop();
                contentEnterAnim.stop();
                contentCloseAnim.restart();
            }
        }

        Timer {
            id: focusPulseTimer
            interval: 75
            repeat: false
            onTriggered: {
                if (overlayWin.isOpen) {
                    overlayWin.kbFocusMode = WlrKeyboardFocus.OnDemand;
                    if (contentLoader.item && contentLoader.item.activateFocus)
                        contentLoader.item.activateFocus();
                    else
                        splitHost.restoreFocus();
                } else {
                    overlayWin.kbFocusMode = WlrKeyboardFocus.None;
                }
            }
        }

        Timer {
            id: idleUnloadTimer
            interval: overlayWin.warmCachePopup ? 30000 : 400
            repeat: false
            onTriggered: {
                if (!overlayWin.isOpen && !splitHost.alive) {
                    overlayWin.keepAlive = false;
                    overlayWin.latchedPopup = "";
                    Qt.callLater(gc);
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

        Md3CellSplitHost {
            id: splitHost
            anchors.fill: parent
            open: overlayWin.isOpen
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
                property real settle: 1.0
                property real switchOpacity: 1.0
                opacity: Math.min(1.0, settle * 1.35) * switchOpacity
                transform: [
                    Scale {
                        origin.x: contentWrap.width * 0.5
                        origin.y: 0
                        xScale: 0.94 + 0.06 * contentWrap.settle
                        yScale: xScale
                    },
                    Translate {
                        y: (1.0 - contentWrap.settle) * ThemeState.sc(14)
                    }
                ]

                NumberAnimation {
                    id: switchFade
                    target: contentWrap
                    property: "switchOpacity"
                    from: 0.45
                    to: 1.0
                    duration: 150
                    easing.type: Easing.OutCubic
                }

                SequentialAnimation {
                    id: contentEnterAnim
                    PropertyAction { target: contentWrap; property: "settle"; value: 0.0 }
                    PauseAnimation { duration: 55 }
                    NumberAnimation {
                        target: contentWrap
                        property: "settle"
                        to: 1.0
                        duration: 230
                        easing.type: Easing.OutBack
                        easing.overshoot: 0.65
                    }
                }

                NumberAnimation {
                    id: contentCloseAnim
                    target: contentWrap
                    property: "settle"
                    to: 0.0
                    duration: 110
                    easing.type: Easing.InCubic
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
                        case "sound": return soundComp;
                        case "battery": return batteryComp;
                        case "notifications": return notificationsComp;
                        case "clipboard": return clipboardComp;
                        case "desktops": return desktopsComp;
                        case "settings": return settingsComp;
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
