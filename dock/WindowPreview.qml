import QtQuick
import QtQuick.Effects

// Grounded frosted-glass window switcher popover with rounded thumbnail masks,
// compact header actions, and subtle card elevation.
Item {
    id: root

    property var dockView: null
    property bool opened: false
    property bool interactiveOpen: false
    property string appId: ""
    property string appName: ""
    property Item anchorItem: null
    property string iconSource: ""
    property bool hadWindows: false
    property var cachedWindows: []

    property int menuChild: -1

    readonly property var liveWindows: {
        Tasks.revision;
        Config.filterByScreen;
        root.opened;
        root.appId;
        if (!root.opened || root.appId === "")
            return [];
        return Tasks.windowsFor(root.appId, dockView ? dockView.screen : null);
    }
    readonly property var windows: liveWindows.length > 0 ? liveWindows : (opened ? cachedWindows : [])
    readonly property int activeIndex: {
        const list = root.windows || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].active)
                return i;
        }
        return -1;
    }
    readonly property int hostW: dockView && dockView.screen ? dockView.screen.width : 1600
    readonly property int hostH: dockView && dockView.screen ? dockView.screen.height : 900
    readonly property string edge: dockView ? dockView.edge : "bottom"

    readonly property real thumbW: Math.round(176 * Config.previewSize / 100)
    readonly property real thumbH: Math.round(thumbW * 0.625)
    readonly property real cardPad: 8
    readonly property real cardW: thumbW + cardPad * 2
    readonly property real cardH: thumbH + 42
    readonly property real cardSpacing: 10
    readonly property real cardsW: Math.max(cardW, windows.length * cardW + Math.max(0, windows.length - 1) * cardSpacing)
    readonly property real stripW: Math.min(hostW - 16, Math.max(cardsW + 24, windows.length > 1 ? 392 : 210))
    readonly property real stripH: 48 + (cardH + 4) + 10

    readonly property bool lightMode: Theme.glassLight
    readonly property color dividerColor: lightMode ? Qt.rgba(0, 0, 0, 0.07) : Qt.rgba(1, 1, 1, 0.08)

    visible: opened && windows.length > 0
    width: stripW
    height: stripH

    function refresh() {
        if (!opened)
            return;
        const list = liveWindows;
        for (let i = 0; i < list.length; i++)
            Thumbs.request(list[i].handle);
    }

    function scheduleRefreshHandle(handle) {
        if (handle)
            Thumbs.invalidate(handle);
        if (root.opened)
            delayedRefreshTimer.restart();
    }

    function ensureCardVisible(idx) {
        if (idx < 0 || cardFlick.contentWidth <= cardFlick.width)
            return;
        const itemX = idx * (root.cardW + root.cardSpacing);
        const itemRight = itemX + root.cardW;
        const maxScroll = Math.max(0, cardFlick.contentWidth - cardFlick.width);
        let nextX = cardFlick.contentX;
        if (itemX < cardFlick.contentX)
            nextX = itemX;
        else if (itemRight > cardFlick.contentX + cardFlick.width)
            nextX = itemRight - cardFlick.width;
        nextX = Math.max(0, Math.min(maxScroll, nextX));
        if (Math.abs(nextX - cardFlick.contentX) > 1) {
            cardScrollAnim.stop();
            cardScrollAnim.to = nextX;
            cardScrollAnim.start();
        }
    }

    onActiveIndexChanged: {
        if (!opened || activeIndex < 0)
            return;
        ensureCardVisible(activeIndex);
        const w = root.windows[activeIndex];
        if (w && w.handle)
            scheduleRefreshHandle(w.handle);
    }

    onInteractiveOpenChanged: {
        if (!interactiveOpen) {
            winMenu.close();
            if (root.dockView)
                root.dockView.overPreview = false;
        } else {
            Thumbs.cancelClear();
            refresh();
        }
    }

    onOpenedChanged: {
        if (!opened) {
            hadWindows = false;
            cachedWindows = [];
            Thumbs.scheduleClear();
            return;
        }
        Thumbs.cancelClear();
        refresh();
    }
    Component.onCompleted: {
        if (opened)
            Thumbs.cancelClear();
    }
    Component.onDestruction: {
        if (root.dockView)
            root.dockView.overPreview = false;
        Thumbs.scheduleClear();
    }
    onLiveWindowsChanged: {
        if (liveWindows.length > 0) {
            cachedWindows = liveWindows;
            hadWindows = true;
            refresh();
        } else if (interactiveOpen && hadWindows && dockView) {
            dockView.previewOpen = false;
        }
    }

    Timer {
        interval: 2200
        repeat: true
        running: root.interactiveOpen
        onTriggered: root.refresh()
    }

    Timer {
        id: delayedRefreshTimer
        interval: 280
        repeat: false
        onTriggered: root.refresh()
    }

    Timer {
        interval: 220
        repeat: true
        running: root.opened && root.interactiveOpen
        onTriggered: Tasks.syncNow()
    }

    Connections {
        target: Tasks
        enabled: root.opened
        function onShadeRequested(handles) {
            if (handles && handles.length) {
                for (let i = 0; i < handles.length; i++)
                    Thumbs.invalidate(handles[i]);
            }
            delayedRefreshTimer.restart();
        }
    }

    Item {
        id: shell
        anchors.fill: parent

        // Shared frosted popover surface (same material as menus and panels).
        PopoverPlate {
            anchors.fill: parent
            radius: 18
            z: 0
        }

        HoverHandler {
            enabled: root.interactiveOpen
            onHoveredChanged: {
                if (root.dockView)
                    root.dockView.overPreview = root.interactiveOpen && hovered;
            }
        }

        MouseArea {
            z: -1
            anchors.fill: parent
            onPressed: mouse => mouse.accepted = true
        }

        // Compact header bar: app identity + count pill on left, batch pills on right.
        Item {
            id: headerBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 40
            z: 3

            Row {
                id: headerLeft
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Image {
                    visible: root.iconSource !== ""
                    width: 18
                    height: 18
                    anchors.verticalCenter: parent.verticalCenter
                    source: root.iconSource
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: false
                }

                Text {
                    id: appTitle
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Math.max(60, headerBar.width - (root.iconSource !== "" ? 26 : 0) - countPill.width - (batchActions.visible ? batchActions.width + 20 : 0) - 42))
                    text: root.appName !== "" ? root.appName : "窗口预览"
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }

                Rectangle {
                    id: countPill
                    anchors.verticalCenter: parent.verticalCenter
                    height: 18
                    width: Math.max(20, countLabel.implicitWidth + 10)
                    radius: 6
                    color: root.lightMode ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)
                    border.width: 1
                    border.color: root.lightMode ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.08)

                    Text {
                        id: countLabel
                        anchors.centerIn: parent
                        text: String(root.windows.length)
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                }
            }

            Row {
                id: batchActions
                visible: root.windows.length > 1
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                PanelButton {
                    compact: true
                    variant: "ghost"
                    icon: "arrowUp"
                    text: "全部恢复"
                    onClicked: {
                        Tasks.setAllMinimized(root.appId, false);
                        Tasks.setAllShaded(root.appId, false, root.dockView ? root.dockView.screen : null);
                        for (let i = 0; i < root.windows.length; i++)
                            Thumbs.invalidate(root.windows[i].handle);
                        delayedRefreshTimer.restart();
                    }
                }
                PanelButton {
                    compact: true
                    variant: "ghost"
                    icon: "minus"
                    text: "全部最小化"
                    onClicked: Tasks.setAllMinimized(root.appId, true)
                }
            }
        }

        // Hairline header separator.
        Rectangle {
            anchors.top: headerBar.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            height: 1
            color: root.dividerColor
            z: 3
        }

        Flickable {
            id: cardFlick
            x: 12
            y: 48
            width: parent.width - 24
            height: root.cardH + 4
            contentWidth: cardRow.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.HorizontalFlick
            interactive: contentWidth > width
            z: 3

            NumberAnimation {
                id: cardScrollAnim
                target: cardFlick
                property: "contentX"
                duration: 160
                easing.type: Easing.OutCubic
            }

            Row {
                id: cardRow
                y: 2
                spacing: root.cardSpacing
                height: root.cardH

                Repeater {
                    model: root.windows.length
                    Rectangle {
                        id: card
                        required property int index
                        readonly property var win: {
                            Tasks.revision;
                            return root.windows[index];
                        }
                        readonly property string shot: {
                            Thumbs.revision;
                            return card.win ? Thumbs.pathFor(card.win.handle) : "";
                        }
                        readonly property bool isActive: !!(card.win && card.win.active)
                        readonly property bool isMin: !!(card.win && card.win.minimized)
                        readonly property bool hot: cardHover.hovered || closeMouse.containsMouse
                        property double lastWheelMs: 0

                        width: root.cardW
                        height: root.cardH
                        radius: 12
                        scale: hot ? 1.016 : 1.0
                        color: {
                            if (hot)
                                return root.lightMode ? Qt.rgba(0, 0, 0, 0.065) : Qt.rgba(1, 1, 1, 0.105);
                            if (isActive)
                                return Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, root.lightMode ? 0.10 : 0.14);
                            return root.lightMode ? Qt.rgba(0, 0, 0, 0.03) : Qt.rgba(1, 1, 1, 0.04);
                        }
                        border.width: isActive ? 2 : 1
                        border.color: {
                            if (isActive)
                                return Theme.accent;
                            if (hot)
                                return root.lightMode ? Qt.rgba(0, 0, 0, 0.15) : Qt.rgba(1, 1, 1, 0.22);
                            return root.lightMode ? Qt.rgba(0, 0, 0, 0.07) : Qt.rgba(1, 1, 1, 0.08);
                        }

                        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        HoverHandler {
                            id: cardHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            enabled: Config.wheelSwitch && !!card.win
                            onWheel: event => {
                                const dx = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.angleDelta.x;
                                const dy = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y;
                                if (dy === 0 || Math.abs(dx) > Math.abs(dy)) {
                                    event.accepted = false;
                                    return;
                                }
                                const now = Date.now();
                                if (now - card.lastWheelMs < 180) {
                                    event.accepted = true;
                                    return;
                                }
                                card.lastWheelMs = now;
                                event.accepted = true;
                                if (root.dockView)
                                    root.dockView.lastWheelSwitchMs = now;
                                Tasks.shadeChild(root.appId, card.win.child, dy > 0);
                                root.scheduleRefreshHandle(card.win.handle);
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            onClicked: mouse => {
                                if (!card.win)
                                    return;
                                if (mouse.button === Qt.MiddleButton) {
                                    Tasks.closeChild(root.appId, card.win.child);
                                    return;
                                }
                                if (mouse.button === Qt.RightButton) {
                                    root.menuChild = card.win.child;
                                    if (root.dockView && !root.dockView.previewPinned)
                                        root.dockView.previewPinned = true;
                                    const items = [
                                        { id: "activate", label: "切换到窗口", icon: "external" },
                                        { id: "min", label: card.win.minimized ? "恢复窗口" : "最小化", icon: card.win.minimized ? "arrowUp" : "minus" },
                                        { id: "shade", label: "折叠 / 展开窗口", icon: "chevronUp" },
                                        { id: "max", label: card.win.maximized ? "取消最大化" : "最大化", icon: "windows" },
                                        { id: "above", label: card.win.keepAbove ? "取消置顶" : "窗口置顶", icon: "pin" },
                                        { id: "below", label: card.win.keepBelow ? "取消置底" : "窗口置底", icon: "chevronDown" },
                                        { id: "full", label: card.win.fullScreen ? "退出全屏" : "全屏显示", icon: "monitor" }
                                    ];
                                    const deskChildren = Tasks.desktopChildren(card.win);
                                    if (deskChildren.length > 0)
                                        items.push({ id: "to-desktop", label: "移至桌面", icon: "windows", children: deskChildren });
                                    const actChildren = Tasks.activityChildren(card.win);
                                    if (actChildren.length > 0)
                                        items.push({ id: "to-activity", label: "移至活动", icon: "sparkles", children: actChildren });
                                    items.push({ divider: true });
                                    items.push({ id: "close", label: "关闭窗口", icon: "close", destructive: true });
                                    winMenu.popupAt(card, mouse.x + 2, mouse.y + 2, items);
                                    return;
                                }
                                Tasks.activateChild(root.appId, card.win.child);
                                if (root.dockView)
                                    root.dockView.previewOpen = false;
                            }
                        }

                        // Thumbnail stage with true rounded-corner clipping via MultiEffect.
                        Item {
                            id: thumbStage
                            x: root.cardPad
                            y: root.cardPad
                            width: root.thumbW
                            height: root.thumbH

                            Rectangle {
                                anchors.fill: parent
                                radius: 9
                                color: root.lightMode ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(0.03, 0.035, 0.05, 0.72)
                            }

                            Rectangle {
                                id: thumbMask
                                anchors.fill: parent
                                radius: 9
                                visible: false
                                layer.enabled: true
                                layer.smooth: true
                            }

                            Image {
                                id: thumbImg
                                anchors.fill: parent
                                visible: false
                                source: card.shot
                                fillMode: Image.PreserveAspectCrop
                                cache: false
                                asynchronous: true
                                smooth: true
                                mipmap: false
                            }

                            MultiEffect {
                                anchors.fill: thumbImg
                                visible: card.shot !== "" && thumbImg.status === Image.Ready
                                source: thumbImg
                                opacity: card.isMin ? 0.74 : 1.0
                                maskEnabled: true
                                maskSource: thumbMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                                Behavior on opacity { NumberAnimation { duration: 140 } }
                            }

                            Image {
                                anchors.centerIn: parent
                                visible: card.shot === "" || thumbImg.status !== Image.Ready
                                width: Math.min(52, root.thumbW * 0.34)
                                height: width
                                source: root.iconSource
                                fillMode: Image.PreserveAspectFit
                                opacity: card.isMin ? 0.62 : 0.92
                                smooth: true
                                mipmap: false
                            }

                            // Crisp inner frame over the masked screenshot.
                            Rectangle {
                                anchors.fill: parent
                                radius: 9
                                color: "transparent"
                                border.width: 1
                                border.color: root.lightMode ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.11)
                            }

                            // Compact frosted minimized badge in bottom-left of thumbnail.
                            Rectangle {
                                visible: card.isMin
                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 7
                                anchors.bottomMargin: 7
                                height: 18
                                width: minLabel.implicitWidth + 12
                                radius: 6
                                color: Qt.rgba(0.05, 0.06, 0.08, 0.76)
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.14)

                                Text {
                                    id: minLabel
                                    anchors.centerIn: parent
                                    text: "已最小化"
                                    color: Qt.rgba(1, 1, 1, 0.88)
                                    font.family: Theme.uiFont
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    font.hintingPreference: Font.PreferNoHinting
                                    renderType: Text.QtRendering
                                }
                            }

                            // Subtle frosted close button in top-right corner of thumbnail.
                            Rectangle {
                                id: closeBtn
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: 6
                                anchors.rightMargin: 6
                                width: 22
                                height: 22
                                radius: 11
                                opacity: card.hot ? 1.0 : 0.0
                                scale: card.hot ? 1.0 : 0.85
                                visible: opacity > 0.01
                                color: closeMouse.containsMouse ? "#ff5f57" : Qt.rgba(0.06, 0.07, 0.09, 0.72)
                                border.width: 1
                                border.color: closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(1, 1, 1, 0.18)

                                Behavior on opacity { NumberAnimation { duration: 120 } }
                                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 110 } }

                                Glyph {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: 11
                                    weight: 2.2
                                    color: "white"
                                }
                                MouseArea {
                                    id: closeMouse
                                    anchors.fill: parent
                                    anchors.margins: -3
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        mouse.accepted = true;
                                        if (!card.win)
                                            return;
                                        Tasks.closeChild(root.appId, card.win.child);
                                    }
                                }
                            }
                        }

                        // Single-line title row with optional active accent dot.
                        Row {
                            anchors.top: thumbStage.bottom
                            anchors.topMargin: 8
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 6

                            Rectangle {
                                visible: card.isActive
                                width: 5
                                height: 5
                                radius: 2.5
                                anchors.verticalCenter: parent.verticalCenter
                                color: Theme.accent
                            }

                            Text {
                                width: Math.min(implicitWidth, root.thumbW - (card.isActive ? 14 : 4))
                                anchors.verticalCenter: parent.verticalCenter
                                text: card.win ? card.win.title : ""
                                color: card.isActive || card.hot ? Theme.text : Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 12
                                font.weight: card.isActive ? Font.Medium : Font.Normal
                                elide: Text.ElideMiddle
                                horizontalAlignment: Text.AlignHCenter
                                font.hintingPreference: Font.PreferNoHinting
                                renderType: Text.QtRendering
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }
                        }
                    }
                }
            }
        }
    }

    PopMenu {
        id: winMenu
        onTriggered: item => {
            if (!item || root.menuChild < 0)
                return;
            const c = root.menuChild;
            if (item.id === "activate") {
                Tasks.activateChild(root.appId, c);
                if (root.dockView)
                    root.dockView.previewOpen = false;
            } else if (item.id === "min") {
                Tasks.toggleMinimizedChild(root.appId, c);
            } else if (item.id === "shade") {
                Tasks.toggleShadeChild(root.appId, c);
                const w = root.windows[c];
                root.scheduleRefreshHandle(w ? w.handle : "");
            } else if (item.id === "max") {
                Tasks.toggleMaximizedChild(root.appId, c);
            } else if (item.id === "above") {
                Tasks.toggleKeepAboveChild(root.appId, c);
            } else if (item.id === "below") {
                Tasks.toggleKeepBelowChild(root.appId, c);
            } else if (item.id === "full") {
                Tasks.toggleFullScreenChild(root.appId, c);
            } else if (item.desktopId !== undefined) {
                Tasks.moveToDesktopChild(root.appId, c, item.desktopId);
            } else if (item.activityId !== undefined) {
                Tasks.moveToActivityChild(root.appId, c, item.activityId);
            } else if (item.id === "close") {
                Tasks.closeChild(root.appId, c);
            }
        }
    }
}
