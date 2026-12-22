import Quickshell
import QtQuick

// Popover for a dock app group (experimental 3×3 folders):
// editable name, app grid with running dots, per-app menu.
PopoverPlate {
    id: group

    required property var dockView
    property bool interactiveOpen: false
    property string token: ""
    property Item anchorItem: null

    onInteractiveOpenChanged: {
        if (interactiveOpen)
            Recents.touch();
        else {
            appMenu.close();
            if (dockView)
                dockView.overGroup = false;
        }
    }
    onTokenChanged: {
        if (interactiveOpen) {
            appMenu.close();
            nameInput.focus = false;
            Recents.touch();
        }
    }
    Component.onDestruction: if (dockView) dockView.overGroup = false

    HoverHandler {
        enabled: group.interactiveOpen
        onHoveredChanged: if (group.dockView) group.dockView.overGroup = group.interactiveOpen && hovered
    }

    readonly property var apps: {
        Config.appGroups;
        return token ? Config.groupApps(token) : [];
    }
    readonly property int hostW: dockView && dockView.screen ? dockView.screen.width : 1280
    readonly property int hostH: dockView && dockView.screen ? dockView.screen.height : 800
    readonly property string edge: dockView ? dockView.edge : "bottom"
    readonly property int cols: Math.max(3, Math.min(4, apps.length))
    readonly property int cellW: 104
    readonly property int cellH: 108
    readonly property int rows: Math.max(1, Math.ceil(apps.length / cols))

    width: Math.min(hostW - 24, cols * cellW + 28)
    height: Math.min(hostH - 140, 60 + 1 + Math.min(3, rows) * cellH + 18)
    radius: 22

    Component.onCompleted: {
        if (interactiveOpen)
            Recents.touch();
    }

    // The group was dissolved (e.g. last app moved out) while open.
    onAppsChanged: {
        if (interactiveOpen && token && apps.length === 0 && dockView)
            dockView.groupOpen = false;
    }

    function entryFor(id) {
        return Favorites.lookup(id) || Tasks.resolveEntry(id);
    }

    function launch(id) {
        const key = Tasks.key(id);
        const entry = group.entryFor(id);
        if (dockView)
            dockView.dismissPopups();
        if (Tasks.windowCount(key) > 0) {
            Tasks.activate(key);
            return;
        }
        if (entry) {
            Config.recordLaunch(entry.id || id);
            Launch.entry(entry);
        }
    }

    property string menuApp: ""
    property int dragFrom: -1
    onDragFromChanged: if (dragFrom >= 0 && dockView) dockView.groupPinned = true
    property int dragTo: -1
    property bool dragOut: false

    function openAppMenu(appId, entry, windows, item, x, y) {
        if (dockView)
            dockView.groupPinned = true;
        group.menuApp = appId;
        const items = [{ id: "open", label: windows > 0 ? "切换到窗口" : "打开", icon: "external" }];
        if (windows > 0)
            items.push({ id: "new", label: "新窗口", icon: "plus" });
        if (Launch.hasDiscreteGpu && entry)
            items.push({ id: "dgpu", label: "使用独立显卡运行", icon: "rocket" });
        const acts = entry && entry.actions ? entry.actions : [];
        const children = [];
        for (let i = 0; i < Math.min(6, acts.length); i++) {
            if (acts[i] && acts[i].name)
                children.push({ id: "action", actionIdx: i, label: String(acts[i].name), icon: "chevronRight" });
        }
        if (children.length > 0)
            items.push({ id: "actions", label: "应用操作", icon: "sliders", children: children });
        const recents = Recents.forApp(appId);
        if (recents.length > 0) {
            items.push({ divider: true });
            items.push({ header: true, label: "最近打开" });
            for (let i = 0; i < recents.length; i++)
                items.push({ id: "recent", url: recents[i].url, label: recents[i].title, icon: "clock" });
        }
        items.push({ divider: true });
        items.push({ id: "out", label: "移出分组", icon: "upload" });
        items.push({ id: "remove", label: "从程序坞移除", icon: "trash", destructive: true });
        appMenu.popupAt(item, x + 2, y + 2, items);
    }

    function runMenu(item) {
        if (!item)
            return;
        const id = group.menuApp;
        if (item.id === "open") {
            group.launch(id);
        } else if (item.id === "new") {
            const entry = group.entryFor(id);
            if (!Tasks.launchNew(Tasks.key(id)) && entry)
                Launch.entry(entry);
            if (dockView)
                dockView.dismissPopups();
        } else if (item.id === "dgpu") {
            const entry = group.entryFor(id);
            if (entry) {
                Config.recordLaunch(entry.id || id);
                if (dockView)
                    dockView.dismissPopups();
                Launch.entryOnDiscreteGpu(entry);
            }
        } else if (item.id === "out") {
            Config.removeFromGroup(group.token, id, true);
            Config.toast("已移出分组");
        } else if (item.id === "remove") {
            Config.removeFromGroup(group.token, id, false);
            Config.toast("已从程序坞移除");
        } else if (item.id === "recent") {
            if (dockView)
                dockView.dismissPopups();
            Recents.open(id, item.url);
        } else if (item.id === "action") {
            const entry = group.entryFor(id);
            if (entry && entry.actions && entry.actions[item.actionIdx]) {
                if (dockView)
                    dockView.dismissPopups();
                Launch.action(entry.actions[item.actionIdx], entry);
            }
        }
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => {
            nameInput.focus = false;
            mouse.accepted = true;
        }
    }

    // Header: editable group name
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 60

        Rectangle {
            id: nameField
            anchors.left: parent.left
            anchors.leftMargin: 14
            anchors.right: dissolveBtn.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            height: 36
            radius: 10
            color: nameInput.activeFocus ? (Theme.glassLight ? Qt.rgba(1, 1, 1, 0.7) : Qt.rgba(1, 1, 1, 0.08)) : (nameHover.hovered ? Theme.cardHover : "transparent")
            border.width: nameInput.activeFocus ? 1.5 : 0
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7)
            Behavior on color { ColorAnimation { duration: 120 } }

            TextInput {
                id: nameInput
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.right: editGlyph.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: Config.groupName(group.token)
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: "white"
                font.family: Theme.uiFont
                font.pixelSize: 15
                font.weight: Font.DemiBold
                maximumLength: 24
                clip: true
                selectByMouse: true
                onActiveFocusChanged: if (activeFocus && group.dockView) group.dockView.groupPinned = true
                onEditingFinished: {
                    if (text.trim() !== "" && text.trim() !== Config.groupName(group.token))
                        Config.renameGroup(group.token, text);
                    focus = false;
                }
                Keys.onEscapePressed: event => {
                    if (nameInput.inputMethodComposing)
                        return;
                    text = Config.groupName(group.token);
                    focus = false;
                    event.accepted = true;
                }
            }
            Glyph {
                id: editGlyph
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                name: "pencil"
                size: 13
                visible: false
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: !nameInput.activeFocus
                text: group.apps.length + " 个应用"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            HoverHandler {
                id: nameHover
                cursorShape: Qt.IBeamCursor
            }
            TapHandler {
                onTapped: {
                    nameInput.forceActiveFocus();
                    nameInput.selectAll();
                }
            }
        }

        PanelButton {
            id: dissolveBtn
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            compact: true
            variant: "ghost"
            icon: "apps"
            text: "解散"
            onClicked: {
                const t = group.token;
                if (group.dockView)
                    group.dockView.groupOpen = false;
                Config.dissolveGroup(t);
                Config.toast("已解散分组");
            }
        }
    }

    Rectangle {
        id: sep
        anchors.top: header.bottom
        x: 14
        width: parent.width - 28
        height: 1
        color: Theme.hairline
    }

    GridView {
        id: grid
        anchors.top: sep.bottom
        anchors.topMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 14
        anchors.bottomMargin: 10
        clip: group.dragFrom < 0
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(width / group.cols)
        cellHeight: group.cellH
        model: group.apps

        SmoothWheel { flick: grid }

        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property string appId: String(modelData)
            readonly property var entry: {
                DesktopEntries.applications.values.length;
                return group.entryFor(appId);
            }
            readonly property var sources: Icons.forEntry(entry)
            property int attempt: 0
            readonly property bool hot: cellHover.hovered
            readonly property bool dragging: cellDrag.active
            property real dragDx: 0
            property real dragDy: 0
            property bool suppressTap: false
            readonly property bool dropTarget: group.dragFrom >= 0 && group.dragFrom !== index && !group.dragOut && group.dragTo === index
            readonly property int windows: {
                Tasks.revision;
                return Tasks.windowCount(Tasks.key(appId));
            }

            width: grid.cellWidth
            height: grid.cellHeight
            z: dragging ? 20 : 1
            opacity: dragging && group.dragOut ? 0.72 : 1.0
            scale: dragging && group.dragOut ? 0.86 : 1.0
            onSourcesChanged: attempt = 0

            transform: Translate {
                x: cell.dragging ? cell.dragDx : 0
                y: cell.dragging ? cell.dragDy : 0
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: 14
                color: cell.dropTarget
                    ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.14)
                    : (cell.hot ? Theme.cardHover : Qt.rgba(Theme.cardHover.r, Theme.cardHover.g, Theme.cardHover.b, 0))
                border.width: (cell.hot || cell.dropTarget) ? 1.5 : 0
                border.color: cell.dropTarget ? Theme.accent : Theme.cardHoverBorder
                Behavior on color { ColorAnimation { duration: 120 } }
            }

            Image {
                id: icon
                anchors.horizontalCenter: parent.horizontalCenter
                y: cell.hot ? 10 : 12
                width: 52
                height: 52
                sourceSize: Qt.size(104, 104)
                source: cell.attempt < cell.sources.length ? cell.sources[cell.attempt] : ""
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: false
                asynchronous: true
                scale: cellTap.pressed ? 0.92 : (cell.hot ? 1.06 : 1)
                Behavior on y { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                onStatusChanged: {
                    if (status === Image.Error && cell.attempt + 1 < cell.sources.length)
                        cell.attempt++;
                }
            }

            Rectangle {
                visible: cell.windows > 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: 68
                width: cell.windows > 1 ? 10 : 4
                height: 4
                radius: 2
                color: Theme.dotActive
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                y: 76
                text: cell.entry && cell.entry.name ? cell.entry.name : cell.appId
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                lineHeight: 1.05
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }

            Rectangle {
                visible: cell.dragging && group.dragOut
                anchors.horizontalCenter: parent.horizontalCenter
                y: -16
                width: outTip.implicitWidth + 14
                height: 22
                radius: 11
                color: Theme.accent
                Text {
                    id: outTip
                    anchors.centerIn: parent
                    text: "松手移出分组"
                    color: "white"
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }

            HoverHandler {
                id: cellHover
                cursorShape: Qt.PointingHandCursor
            }
            DragHandler {
                id: cellDrag
                target: null
                enabled: !Config.lockLayout
                acceptedButtons: Qt.LeftButton
                dragThreshold: 12
                xAxis.enabled: true
                yAxis.enabled: true
                onActiveChanged: {
                    if (active) {
                        cell.suppressTap = true;
                        group.dragFrom = cell.index;
                        group.dragTo = cell.index;
                        group.dragOut = false;
                    } else {
                        const from = group.dragFrom;
                        const to = group.dragTo;
                        const out = group.dragOut;
                        group.dragFrom = -1;
                        group.dragTo = -1;
                        group.dragOut = false;
                        cell.dragDx = 0;
                        cell.dragDy = 0;
                        if (out) {
                            Config.removeFromGroup(group.token, cell.appId, true);
                            Config.toast("已移出分组");
                        } else if (to >= 0 && from >= 0 && to !== from) {
                            Config.moveInGroup(group.token, from, to);
                        }
                    }
                }
                onTranslationChanged: {
                    if (!active)
                        return;
                    cell.dragDx = activeTranslation.x;
                    cell.dragDy = activeTranslation.y;
                    const p = cell.mapToItem(group, cell.width * 0.5 + cell.dragDx, cell.height * 0.5 + cell.dragDy);
                    const outside = p.x < -24 || p.x > group.width + 24 || p.y < -24 || p.y > group.height + 24;
                    group.dragOut = outside;
                    if (!outside) {
                        const gp = cell.mapToItem(grid, cell.width * 0.5 + cell.dragDx, cell.height * 0.5 + cell.dragDy);
                        const c = Math.max(0, Math.min(group.cols - 1, Math.floor(gp.x / Math.max(1, grid.cellWidth))));
                        const r = Math.max(0, Math.floor((gp.y + grid.contentY) / Math.max(1, grid.cellHeight)));
                        group.dragTo = Math.max(0, Math.min(group.apps.length - 1, r * group.cols + c));
                    }
                }
            }
            TapHandler {
                id: cellTap
                acceptedButtons: Qt.LeftButton
                onPressedChanged: {
                    if (pressed)
                        cell.suppressTap = false;
                }
                onTapped: {
                    if (cell.suppressTap)
                        return;
                    group.launch(cell.appId);
                }
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                gesturePolicy: TapHandler.WithinBounds
                onTapped: (point, button) => group.openAppMenu(cell.appId, cell.entry, cell.windows, cell, point.position.x, point.position.y)
            }
        }
    }

    PopMenu {
        id: appMenu
        onTriggered: item => group.runMenu(item)
    }
}
