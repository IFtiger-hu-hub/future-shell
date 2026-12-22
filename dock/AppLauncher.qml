import Quickshell
import QtQuick

// Application launcher: category sidebar, pinyin-aware search, grid or list
// view, usage-ranked "常用", inline pin toggles and a per-app action menu.
PopoverPlate {
    id: launcher

    required property var dockView
    property bool opened: false

    readonly property int hostW: dockView && dockView.screen ? dockView.screen.width : 1280
    readonly property int hostH: dockView && dockView.screen ? dockView.screen.height : 800
    readonly property int sidebarW: 200
    width: Math.min(hostW - 32, 900)
    height: Math.max(420, Math.min(hostH - 140, 610))
    radius: 24

    property string query: ""
    property int sel: 0
    readonly property string category: Config.launcherCategory
    readonly property bool listMode: Config.launcherView === "list"
    readonly property bool searching: query.trim() !== ""

    // Menu, hover & toast state
    property var menuEntry: null
    property string toastText: ""
    property string hoveredCategoryKey: ""
    property Item hoveredNavItem: null
    property string hoveredAppId: ""

    readonly property var categoryDefs: AppCatalog.categoryDefs
    readonly property var apps: AppCatalog.apps
    readonly property var categoryCounts: AppCatalog.categoryCounts
    readonly property var visibleCategories: AppCatalog.visibleCategories

    readonly property var frequent: {
        Config.launchStats;
        const scored = [];
        for (let i = 0; i < apps.length; i++) {
            const s = Config.launchScore(apps[i].id);
            if (s > 0)
                scored.push({ rec: apps[i], s: s });
        }
        scored.sort((a, b) => b.s - a.s);
        return scored.slice(0, 18).map(x => x.rec);
    }

    readonly property int pinnedCount: {
        Config.pinsCustom;
        Config.pinned;
        Favorites.resolvedIds;
        let n = 0;
        for (let i = 0; i < apps.length; i++) {
            if (Config.isPinned(apps[i].id))
                n++;
        }
        return n;
    }

    readonly property var results: {
        const q = query.trim().toLowerCase();
        Config.pinsCustom;
        Config.pinned;
        Favorites.resolvedIds;
        if (q !== "") {
            const hits = [];
            for (let i = 0; i < apps.length; i++) {
                const r = apps[i];
                let rank = -1;
                if (r.nameLower.indexOf(q) === 0 || r.idLower.indexOf(q) === 0 || r.initials.indexOf(q) === 0)
                    rank = 0;
                else if (r.nameLower.indexOf(q) >= 0)
                    rank = 1;
                else if (r.initials.indexOf(q) >= 0 || r.idLower.indexOf(q) >= 0
                        || r.genericLower.indexOf(q) >= 0 || r.kw.indexOf(q) >= 0)
                    rank = 2;
                else if (r.commentLower.indexOf(q) >= 0)
                    rank = 3;
                if (rank >= 0)
                    hits.push({ rec: r, rank: rank, score: Config.launchScore(r.id) });
            }
            hits.sort((a, b) => a.rank !== b.rank ? a.rank - b.rank : (b.score !== a.score ? b.score - a.score : a.rec.name.localeCompare(b.rec.name, "zh-CN")));
            return hits.map(h => h.rec);
        }
        if (category === "recent")
            return frequent;
        if (category === "pinned")
            return apps.filter(r => Config.isPinned(r.id));
        if (category === "all")
            return apps;
        return apps.filter(r => r.cat === category);
    }

    readonly property string resultTitle: {
        if (searching)
            return "搜索结果";
        if (category === "all")
            return "全部应用";
        if (category === "recent")
            return "常用";
        if (category === "pinned")
            return "已固定";
        const def = categoryDefs.find(d => d.key === category);
        return def ? def.label : "全部应用";
    }

    readonly property var navKeys: ["all", "recent", "pinned"].concat(visibleCategories.map(d => d.key))

    readonly property Item activeView: listMode ? listView : gridView
    readonly property int cols: gridView.cols

    onResultsChanged: sel = results.length > 0 ? 0 : -1
    onListModeChanged: Qt.callLater(() => moveSel(sel))

    function setCategory(key) {
        hoveredCategoryKey = "";
        hoveredNavItem = null;
        Config.launcherCategory = key;
        if (query !== "")
            searchInput.text = "";
        sel = 0;
        activeView.positionViewAtBeginning();
        searchInput.forceActiveFocus();
    }

    function cycleCategory(step) {
        const keys = navKeys;
        const at = Math.max(0, keys.indexOf(category));
        setCategory(keys[(at + step + keys.length) % keys.length]);
    }

    function moveSel(i) {
        if (results.length === 0) {
            sel = -1;
            return;
        }
        sel = Math.max(0, Math.min(results.length - 1, i));
        activeView.positionViewAtIndex(sel, listMode ? ListView.Contain : GridView.Contain);
    }

    function launchEntry(entry) {
        if (!entry)
            return;
        if (Launch.isSelfEntry(entry)) {
            Config.recordLaunch(entry.id);
            if (dockView) {
                if (!dockView.settingsHere)
                    dockView.toggleSettings();
                else
                    dockView.dismissPopups();
            } else {
                DockBus.request("settings-open");
            }
            return;
        }
        if (!entry.execute)
            return;
        Config.recordLaunch(entry.id);
        if (dockView)
            dockView.dismissPopups();
        Launch.entry(entry);
    }

    function launchAt(i) {
        if (i >= 0 && i < results.length)
            launchEntry(results[i].entry);
    }

    function togglePin(entry) {
        if (!entry || !entry.id)
            return;
        const id = String(entry.id);
        const was = Config.isPinned(id);
        Config.togglePin(id);
        showToast(was ? "已从程序坞移除「" + entry.name + "」" : "已固定「" + entry.name + "」到程序坞");
    }

    function showToast(msg) {
        toastText = msg;
        toastTimer.restart();
    }

    function openMenu(entry, item, x, y) {
        if (!entry)
            return;
        menuEntry = entry;
        const id = String(entry.id || "");
        const isPinned = Config.isPinned(id);
        const list = [
            { header: true, label: String(entry.name || id) },
            { id: "open", label: "打开", icon: "external" },
            { id: "pin", label: isPinned ? "从程序坞移除" : "固定到程序坞", icon: "pin" }
        ];
        if (Launch.hasDiscreteGpu)
            list.splice(2, 0, { id: "dgpu", label: "使用独立显卡运行", icon: "rocket" });
        if (entry.actions && entry.actions.length > 0) {
            const actChildren = [];
            const n = Math.min(8, entry.actions.length);
            for (let i = 0; i < n; i++) {
                const act = entry.actions[i];
                if (act && act.name)
                    actChildren.push({ id: "action:" + i, label: String(act.name), icon: "chevronRight", act: act });
            }
            if (actChildren.length > 0)
                list.push({ id: "actions", label: "应用操作", icon: "apps", children: actChildren });
        }
        const recs = Recents.forApp(id);
        if (recs.length > 0) {
            const recChildren = [];
            for (let i = 0; i < recs.length; i++)
                recChildren.push({ id: "recent:" + i, label: recs[i].title, icon: "clock", url: recs[i].url });
            list.push({ id: "recents", label: "最近打开", icon: "clock", children: recChildren });
        }
        list.push({ divider: true });
        list.push({ id: "hide", label: "在启动器中隐藏", icon: "eye" });
        appMenu.popupAt(item, x + 2, y + 2, list);
    }

    function runMenu(item) {
        const e = menuEntry;
        menuEntry = null;
        if (!item || !e)
            return;
        if (item.id === "open") {
            launchEntry(e);
            return;
        }
        if (item.id === "dgpu") {
            if (Launch.isSelfEntry(e)) {
                launchEntry(e);
                return;
            }
            Config.recordLaunch(e.id);
            if (dockView)
                dockView.dismissPopups();
            Launch.entryOnDiscreteGpu(e);
            return;
        }
        if (item.id === "pin") {
            togglePin(e);
            return;
        }
        if (item.id === "hide") {
            const id = String(e.id || "");
            if (id) {
                Config.hideApp(id);
                showToast("已在启动器隐藏「" + e.name + "」（可在设置中恢复）");
            }
            return;
        }
        if (item.act) {
            Config.recordLaunch(e.id);
            if (dockView)
                dockView.dismissPopups();
            Launch.action(item.act, e);
            return;
        }
        if (item.url) {
            Config.recordLaunch(e.id);
            if (dockView)
                dockView.dismissPopups();
            Recents.open(String(e.id || ""), item.url);
        }
    }

    function lockScreen() {
        if (dockView)
            dockView.dismissPopups();
        Quickshell.execDetached(["loginctl", "lock-session"]);
    }

    function openPowerMenu() {
        if (dockView)
            dockView.dismissPopups();
        Quickshell.execDetached(["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptAll"]);
    }

    Timer {
        id: toastTimer
        interval: 2200
        onTriggered: launcher.toastText = ""
    }

    Timer {
        id: deferredFocusTimer
        interval: 95
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    Timer {
        id: recentsTouchTimer
        interval: 320
        repeat: false
        onTriggered: Recents.touch()
    }

    function focusSearch() {
        if (!opened)
            return;
        Qt.callLater(() => {
            if (launcher.opened)
                searchInput.forceActiveFocus();
        });
        deferredFocusTimer.restart();
    }

    onOpenedChanged: {
        hoveredCategoryKey = "";
        hoveredNavItem = null;
        hoveredAppId = "";
        if (opened) {
            if (searchInput.text !== "")
                searchInput.text = "";
            sel = results.length > 0 ? 0 : -1;
            recentsTouchTimer.restart();
            Qt.callLater(() => searchInput.forceActiveFocus());
            deferredFocusTimer.restart();
        } else {
            menuEntry = null;
            deferredFocusTimer.stop();
            recentsTouchTimer.stop();
            appMenu.close();
        }
    }

    Component.onCompleted: {
        if (launcher.opened) {
            Qt.callLater(() => searchInput.forceActiveFocus());
            deferredFocusTimer.restart();
        }
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => mouse.accepted = true
    }

    // ───────────── Sidebar ─────────────
    Rectangle {
        id: sidebar
        x: launcher.hostedByCellSplit ? 12 : 1
        y: launcher.hostedByCellSplit ? 12 : 1
        width: launcher.hostedByCellSplit ? (launcher.sidebarW - 16) : launcher.sidebarW
        height: launcher.hostedByCellSplit ? (parent.height - 24) : (parent.height - 2)
        radius: launcher.hostedByCellSplit ? 18 : 0
        topLeftRadius: launcher.hostedByCellSplit ? 18 : 23
        bottomLeftRadius: launcher.hostedByCellSplit ? 18 : 23
        color: launcher.hostedByCellSplit
            ? Theme.cardBg
            : (Theme.glassLight ? Qt.rgba(0, 0, 0, 0.035) : Qt.rgba(1, 1, 1, 0.03))
        border.width: launcher.hostedByCellSplit ? 1 : 0
        border.color: Theme.cardBorder

        Rectangle {
            visible: !launcher.hostedByCellSplit
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: Theme.hairline
        }

        Column {
            x: launcher.hostedByCellSplit ? 14 : 20
            y: launcher.hostedByCellSplit ? 16 : 22
            spacing: 2
            Text {
                text: "应用"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 19
                font.weight: Font.DemiBold
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                text: "已安装 " + launcher.apps.length + " 个应用"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        HoverHandler {
            onHoveredChanged: if (!hovered) {
                launcher.hoveredCategoryKey = "";
                launcher.hoveredNavItem = null;
            }
        }

        Flickable {
            id: navFlick
            SmoothWheel { flick: navFlick }
            x: 10
            y: 76
            width: parent.width - 20
            height: parent.height - y - hintCard.height - powerCard.height - 32
            contentHeight: navCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            Rectangle {
                id: navHoverPill
                z: 0
                x: 0
                y: launcher.hoveredNavItem ? launcher.hoveredNavItem.y : 0
                width: navCol.width
                height: launcher.hoveredNavItem ? launcher.hoveredNavItem.height : 36
                radius: 10
                color: Theme.cardHover
                visible: launcher.opened && !!launcher.hoveredNavItem && !launcher.hoveredNavItem.current
            }

            Column {
                id: navCol
                z: 1
                width: parent.width
                spacing: 2

                NavItem {
                    itemKey: "all"
                    label: "全部应用"
                    icon: "apps"
                    count: launcher.apps.length
                    current: !launcher.searching && launcher.category === "all"
                    hovered: launcher.hoveredCategoryKey === "all"
                    onClicked: launcher.setCategory("all")
                }
                NavItem {
                    itemKey: "recent"
                    label: "常用"
                    icon: "clock"
                    count: launcher.frequent.length
                    current: !launcher.searching && launcher.category === "recent"
                    hovered: launcher.hoveredCategoryKey === "recent"
                    onClicked: launcher.setCategory("recent")
                }
                NavItem {
                    itemKey: "pinned"
                    label: "已固定"
                    icon: "pin"
                    count: launcher.pinnedCount
                    current: !launcher.searching && launcher.category === "pinned"
                    hovered: launcher.hoveredCategoryKey === "pinned"
                    onClicked: launcher.setCategory("pinned")
                }

                Item {
                    width: parent.width
                    height: 34
                    Text {
                        x: 12
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 7
                        text: "分类"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.5
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                }

                Repeater {
                    model: launcher.visibleCategories
                    NavItem {
                        required property var modelData
                        itemKey: modelData.key
                        label: modelData.label
                        icon: modelData.icon
                        count: launcher.categoryCounts[modelData.key] || 0
                        current: !launcher.searching && launcher.category === modelData.key
                        hovered: launcher.hoveredCategoryKey === modelData.key
                        onClicked: launcher.setCategory(modelData.key)
                    }
                }
            }
        }

        Rectangle {
            id: hintCard
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: powerCard.top
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.bottomMargin: 8
            height: hintCol.implicitHeight + 18
            radius: 12
            color: Theme.cardBg
            border.width: 1
            border.color: Theme.cardBorder

            Column {
                id: hintCol
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                KeyHint { keyText: "↵"; label: "打开所选应用" }
                KeyHint { keyText: "Tab"; label: "切换分类" }
                KeyHint { keyText: "右键"; label: "更多操作" }
            }
        }

        Rectangle {
            id: powerCard
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 12
            height: 40
            radius: 12
            color: Theme.cardBg
            border.width: 1
            border.color: Theme.cardBorder

            Row {
                id: powerRow
                anchors.fill: parent
                anchors.margins: 4
                spacing: 4
                Repeater {
                    model: [
                        { id: "lock", label: "锁屏", icon: "lock", danger: false },
                        { id: "power", label: "电源", icon: "power", danger: true }
                    ]
                    Rectangle {
                        id: pillBtn
                        required property var modelData
                        readonly property bool hot: pHover.hovered
                        width: (powerRow.width - powerRow.spacing) / 2
                        height: powerRow.height
                        radius: 8
                        color: hot ? (modelData.danger ? Theme.dangerTint : Theme.cardHover) : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Row {
                            anchors.centerIn: parent
                            spacing: 5
                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                name: pillBtn.modelData.icon
                                size: 13
                                color: pillBtn.modelData.danger ? Theme.danger : (pillBtn.hot ? Theme.accent : Theme.textMuted)
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: pillBtn.modelData.label
                                color: pillBtn.modelData.danger ? Theme.danger : Theme.text
                                font.family: Theme.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                font.hintingPreference: Font.PreferNoHinting
                                renderType: Text.QtRendering
                            }
                        }

                        HoverHandler {
                            id: pHover
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: {
                                if (pillBtn.modelData.id === "lock")
                                    launcher.lockScreen();
                                else
                                    launcher.openPowerMenu();
                            }
                        }
                    }
                }
            }
        }
    }

    // ───────────── Content ─────────────
    Item {
        id: content
        x: launcher.sidebarW + 1
        y: 1
        width: parent.width - launcher.sidebarW - 2
        height: parent.height - 2

        // Search bar
        Rectangle {
            id: searchBox
            x: 20
            y: 18
            width: parent.width - 40 - viewToggle.width - 10
            height: 42
            radius: 12
            color: Theme.glassLight ? Qt.rgba(1, 1, 1, 0.6) : Qt.rgba(1, 1, 1, 0.06)
            border.width: searchInput.activeFocus ? 1.5 : 1
            border.color: searchInput.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.7) : Theme.cardBorder
            Behavior on border.color { ColorAnimation { duration: 140 } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: 15
                color: "transparent"
                border.width: 3
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                opacity: searchInput.activeFocus ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }

            Glyph {
                id: searchGlyph
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: 17
                color: searchInput.activeFocus ? Theme.accent : Theme.textMuted
            }

            TextInput {
                id: searchInput
                anchors.left: searchGlyph.right
                anchors.leftMargin: 10
                anchors.right: searchTail.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: "white"
                font.family: Theme.uiFont
                font.pixelSize: 14
                clip: true
                onTextChanged: launcher.query = text

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "搜索应用、拼音首字母或关键词"
                    color: Theme.textMuted
                    font: searchInput.font
                    visible: searchInput.text === "" && !searchInput.inputMethodComposing && searchInput.preeditText === ""
                    elide: Text.ElideRight
                }

                Keys.onPressed: event => {
                    if (searchInput.inputMethodComposing)
                        return;
                    const k = event.key;
                    if (appMenu.shown && k === Qt.Key_Escape) {
                        appMenu.close();
                        event.accepted = true;
                        return;
                    }
                    if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                        launcher.launchAt(launcher.sel >= 0 ? launcher.sel : 0);
                    } else if (k === Qt.Key_Down) {
                        launcher.moveSel(launcher.sel + (launcher.listMode ? 1 : launcher.cols));
                    } else if (k === Qt.Key_Up) {
                        launcher.moveSel(launcher.sel - (launcher.listMode ? 1 : launcher.cols));
                    } else if (k === Qt.Key_Right && !launcher.listMode && (searchInput.text === "" || searchInput.cursorPosition === searchInput.text.length)) {
                        launcher.moveSel(launcher.sel + 1);
                    } else if (k === Qt.Key_Left && !launcher.listMode && searchInput.text === "") {
                        launcher.moveSel(launcher.sel - 1);
                    } else if (k === Qt.Key_PageDown) {
                        launcher.moveSel(launcher.sel + (launcher.listMode ? 8 : launcher.cols * 3));
                    } else if (k === Qt.Key_PageUp) {
                        launcher.moveSel(launcher.sel - (launcher.listMode ? 8 : launcher.cols * 3));
                    } else if (k === Qt.Key_Tab) {
                        launcher.cycleCategory(1);
                    } else if (k === Qt.Key_Backtab) {
                        launcher.cycleCategory(-1);
                    } else if (k === Qt.Key_Escape) {
                        if (searchInput.text !== "")
                            searchInput.text = "";
                        else if (launcher.dockView)
                            launcher.dockView.dismissPopups();
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
            }

            Row {
                id: searchTail
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                Rectangle {
                    visible: launcher.searching
                    anchors.verticalCenter: parent.verticalCenter
                    height: 22
                    width: Math.max(24, cntTxt.implicitWidth + 14)
                    radius: 7
                    color: Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder
                    Text {
                        id: cntTxt
                        anchors.centerIn: parent
                        text: launcher.results.length + " 项"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                }
                IconButton {
                    visible: launcher.searching
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26
                    height: 26
                    radius: 13
                    icon: "close"
                    iconSize: 12
                    onClicked: {
                        searchInput.text = "";
                        searchInput.forceActiveFocus();
                    }
                }
            }
        }

        // Grid / list toggle
        Rectangle {
            id: viewToggle
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: searchBox.verticalCenter
            width: 74
            height: 36
            radius: 11
            color: Theme.track

            Rectangle {
                x: launcher.listMode ? 37 : 3
                y: 3
                width: 34
                height: 30
                radius: 8
                color: Theme.glassLight ? "white" : Qt.rgba(1, 1, 1, 0.16)
                border.width: 1
                border.color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.1)
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            }
            Row {
                x: 3
                y: 3
                Repeater {
                    model: [{ key: "grid", icon: "apps" }, { key: "list", icon: "list" }]
                    Item {
                        required property var modelData
                        width: 34
                        height: 30
                        Glyph {
                            anchors.centerIn: parent
                            name: modelData.icon
                            size: 15
                            color: Config.launcherView === modelData.key ? Theme.text : Theme.textMuted
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                Config.set("launcherView", modelData.key);
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }
        }

        // Result heading
        Item {
            id: heading
            x: 24
            y: searchBox.y + searchBox.height + 14
            width: parent.width - 48
            height: 22

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: launcher.resultTitle
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: launcher.results.length
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: launcher.searching
                text: "按 Esc 清空搜索"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Item {
            id: stage
            x: 12
            y: heading.y + heading.height + 6
            width: parent.width - 24
            height: parent.height - y - 10
            clip: true

            GridView {
                id: gridView
                visible: !launcher.listMode
                anchors.fill: parent
                SmoothWheel { flick: gridView }
                readonly property int cols: Math.max(3, Math.floor(width / 118))
                cellWidth: Math.floor(width / cols)
                cellHeight: 118
                boundsBehavior: Flickable.StopAtBounds
                model: launcher.listMode ? [] : launcher.results
                cacheBuffer: 120
                HoverHandler {
                    onHoveredChanged: if (!hovered) launcher.hoveredAppId = ""
                }

                header: Item {
                    width: gridView.width
                    readonly property bool show: !launcher.searching && launcher.category === "all" && launcher.frequent.length > 0
                    height: show ? freqCol.implicitHeight + 6 : 0
                    visible: show

                    Column {
                        id: freqCol
                        width: parent.width
                        spacing: 0
                        Item {
                            width: parent.width
                            height: 26
                            Row {
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Glyph {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "clock"
                                    size: 13
                                    color: Theme.accent
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "最近常用"
                                    color: Theme.textMuted
                                    font.family: Theme.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.Medium
                                    font.hintingPreference: Font.PreferNoHinting
                                    renderType: Text.QtRendering
                                }
                            }
                        }
                        Row {
                            Repeater {
                                model: launcher.frequent.slice(0, gridView.cols)
                                AppTile {
                                    required property var modelData
                                    width: gridView.cellWidth
                                    height: gridView.cellHeight
                                    entry: modelData.entry
                                    hoverKey: "freq:" + modelData.id
                                    pinned: {
                                        Config.pinsCustom;
                                        Config.pinned;
                                        Favorites.resolvedIds;
                                        return Config.isPinned(modelData.id);
                                    }
                                    onLaunch: launcher.launchEntry(modelData.entry)
                                    onTogglePin: launcher.togglePin(modelData.entry)
                                    onMenu: (item, x, y) => launcher.openMenu(modelData.entry, item, x, y)
                                }
                            }
                        }
                        Rectangle {
                            x: 12
                            width: parent.width - 24
                            height: 1
                            color: Theme.hairline
                        }
                        Item {
                            width: parent.width
                            height: 30
                            Text {
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: "全部应用"
                                color: Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 12
                                font.weight: Font.Medium
                                font.hintingPreference: Font.PreferNoHinting
                                renderType: Text.QtRendering
                            }
                        }
                    }
                }

                delegate: AppTile {
                    required property var modelData
                    required property int index
                    width: gridView.cellWidth
                    height: gridView.cellHeight
                    entry: modelData.entry
                    hoverKey: "grid:" + modelData.id
                    selected: launcher.sel === index
                    pinned: {
                        Config.pinsCustom;
                        Config.pinned;
                        Favorites.resolvedIds;
                        return Config.isPinned(modelData.id);
                    }
                    onHovered: launcher.sel = index
                    onLaunch: launcher.launchAt(index)
                    onTogglePin: launcher.togglePin(modelData.entry)
                    onMenu: (item, x, y) => launcher.openMenu(modelData.entry, item, x, y)
                }
            }

            ListView {
                id: listView
                visible: launcher.listMode
                anchors.fill: parent
                SmoothWheel { flick: listView }
                boundsBehavior: Flickable.StopAtBounds
                model: launcher.listMode ? launcher.results : []
                spacing: 2
                cacheBuffer: 120
                HoverHandler {
                    onHoveredChanged: if (!hovered) launcher.hoveredAppId = ""
                }

                delegate: AppRow {
                    required property var modelData
                    required property int index
                    width: listView.width
                    entry: modelData.entry
                    hoverKey: "list:" + modelData.id
                    selected: launcher.sel === index
                    pinned: {
                        Config.pinsCustom;
                        Config.pinned;
                        Favorites.resolvedIds;
                        return Config.isPinned(modelData.id);
                    }
                    onHovered: launcher.sel = index
                    onLaunch: launcher.launchAt(index)
                    onTogglePin: launcher.togglePin(modelData.entry)
                    onMenu: (item, x, y) => launcher.openMenu(modelData.entry, item, x, y)
                }
            }

            // Scroll indicator shared by both views.
            Rectangle {
                readonly property Flickable f: launcher.listMode ? listView : gridView
                visible: f.contentHeight > f.height + 2
                x: parent.width - 4
                width: 3
                radius: 1.5
                y: (f.height - height) * Math.max(0, Math.min(1, (f.contentY - f.originY) / Math.max(1, f.contentHeight - f.height)))
                height: Math.max(28, f.height * f.height / Math.max(1, f.contentHeight))
                color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(1, 1, 1, 0.24)
                opacity: f.moving ? 0.9 : 0.35
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }

            // Empty state
            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: launcher.results.length === 0

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 56
                    height: 56
                    radius: 18
                    color: Theme.cardBg
                    border.width: 1
                    border.color: Theme.cardBorder
                    Glyph {
                        anchors.centerIn: parent
                        name: launcher.searching ? "search" : (launcher.category === "pinned" ? "pin" : "clock")
                        size: 24
                        color: Theme.textMuted
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: launcher.searching ? "没有找到「" + launcher.query.trim() + "」"
                        : (launcher.category === "pinned" ? "还没有固定的应用" : (launcher.category === "recent" ? "还没有使用记录" : "这个分类是空的"))
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 14
                    font.weight: Font.Medium
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: launcher.searching ? "试试拼音首字母，例如 wx 可以找到微信"
                        : (launcher.category === "pinned" ? "悬停在应用上点击图钉，即可固定到程序坞" : "从启动器打开的应用会按使用频率出现在这里")
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }
        }

        // Toast
        Rectangle {
            readonly property bool want: launcher.toastText !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: want ? parent.height - height - 18 : parent.height + 8
            opacity: want ? 1 : 0
            visible: opacity > 0.01
            height: 34
            width: Math.min(parent.width - 40, toastRow.implicitWidth + 30)
            radius: 17
            color: Theme.glassLight ? Qt.rgba(0.12, 0.13, 0.16, 0.92) : Qt.rgba(0.96, 0.97, 0.99, 0.95)
            Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Row {
                id: toastRow
                anchors.centerIn: parent
                spacing: 8
                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "pin"
                    size: 14
                    weight: 2
                    color: Theme.accent
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: launcher.toastText
                    color: Theme.glassLight ? "white" : "#14161b"
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }
        }
    }

    PopMenu {
        id: appMenu
        onTriggered: item => launcher.runMenu(item)
    }

    // ═══════════════════════ Building blocks ═══════════════════════

    component NavItem: Item {
        id: ni
        property string itemKey: ""
        property string label: ""
        property string icon: ""
        property int count: 0
        property bool current: false
        property bool hovered: false
        signal clicked

        width: parent ? parent.width : 0
        height: 36

        Rectangle {
            anchors.fill: parent
            radius: 10
            visible: ni.current
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.13 : 0.2)
            border.width: 1
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.22 : 0.3)
        }
        Glyph {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            name: ni.icon
            size: 16
            color: ni.current ? Theme.accent : Theme.textMuted
        }
        Text {
            x: 38
            anchors.verticalCenter: parent.verticalCenter
            text: ni.label
            color: ni.current ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.82)
            font.family: Theme.uiFont
            font.pixelSize: 13
            font.weight: ni.current ? Font.DemiBold : Font.Normal
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }
        Text {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: ni.count
            color: ni.current ? Theme.accent : Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: 11
            font.weight: Font.Medium
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }
        HoverHandler {
            id: niHover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (hovered) {
                    launcher.hoveredCategoryKey = ni.itemKey;
                    launcher.hoveredNavItem = ni;
                } else if (launcher.hoveredNavItem === ni || launcher.hoveredCategoryKey === ni.itemKey) {
                    launcher.hoveredCategoryKey = "";
                    launcher.hoveredNavItem = null;
                }
            }
            onPointChanged: {
                if (hovered && launcher.hoveredNavItem !== ni) {
                    launcher.hoveredCategoryKey = ni.itemKey;
                    launcher.hoveredNavItem = ni;
                }
            }
        }
        TapHandler { onTapped: ni.clicked() }
    }

    component KeyHint: Row {
        id: kh
        property string keyText: ""
        property string label: ""
        spacing: 7
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 18
            width: Math.max(22, khKey.implicitWidth + 10)
            radius: 5
            color: Theme.pillBg
            border.width: 1
            border.color: Theme.pillBorder
            Text {
                id: khKey
                anchors.centerIn: parent
                text: kh.keyText
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 10
                font.weight: Font.Medium
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: kh.label
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: 11
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }
    }

    component AppIcon: Image {
        id: ai
        property var entry: null
        readonly property var sources: Icons.forEntry(entry)
        property int attempt: 0
        onSourcesChanged: attempt = 0
        source: attempt < sources.length ? sources[attempt] : ""
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: false
        cache: true
        asynchronous: true
        sourceSize: Qt.size(96, 96)
        onStatusChanged: {
            if (status === Image.Error && attempt + 1 < sources.length)
                attempt++;
        }
    }

    component PinButton: Rectangle {
        id: pb
        property bool pinned: false
        property bool show: false
        signal clicked
        readonly property bool hot: pbHover.hovered

        width: 24
        height: 24
        radius: 12
        opacity: (show || pinned) ? 1 : 0
        visible: opacity > 0.01
        scale: show || pinned ? 1 : 0.8
        color: pinned ? Theme.accent : (hot ? Theme.pillHover : (Theme.glassLight ? Qt.rgba(1, 1, 1, 0.92) : Qt.rgba(0.2, 0.21, 0.25, 0.95)))
        border.width: pinned ? 0 : 1
        border.color: Theme.pillBorder
        Behavior on opacity { NumberAnimation { duration: 130 } }
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 130 } }

        Glyph {
            anchors.centerIn: parent
            name: pb.pinned && pb.hot ? "close" : "pin"
            size: 13
            weight: 1.9
            color: pb.pinned ? "white" : (pb.hot ? Theme.text : Theme.textMuted)
        }
        HoverHandler {
            id: pbHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            gesturePolicy: TapHandler.WithinBounds
            onTapped: pb.clicked()
        }
    }

    component AppTile: Item {
        id: tile
        property var entry: null
        property string hoverKey: ""
        property bool selected: false
        property bool pinned: false
        signal launch
        signal togglePin
        signal hovered
        signal menu(Item item, real x, real y)
        readonly property bool hot: hoverKey !== "" ? (launcher.hoveredAppId === hoverKey) : tileHover.hovered

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 16
            color: tile.hot || tile.selected ? Theme.cardHover : Qt.rgba(Theme.cardHover.r, Theme.cardHover.g, Theme.cardHover.b, 0)
            border.width: tile.hot || tile.selected ? 1 : 0
            border.color: tile.selected && !tile.hot
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
                : Theme.cardHoverBorder
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        AppIcon {
            id: tileIcon
            entry: tile.entry
            anchors.horizontalCenter: parent.horizontalCenter
            y: tile.hot ? 14 : 16
            width: 54
            height: 54
            sourceSize: Qt.size(96, 96)
            scale: (tileTap.pressed && !tilePinBtn.hot) ? 0.92 : (tile.hot ? 1.06 : 1)
            Behavior on y { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }

        Text {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            y: 78
            text: tile.entry ? tile.entry.name : ""
            color: Theme.text
            font.family: Theme.uiFont
            font.pixelSize: 12
            font.weight: tile.selected ? Font.Medium : Font.Normal
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeight: 1.1
            font.hintingPreference: Font.PreferNoHinting
            renderType: Text.QtRendering
        }

        HoverHandler {
            id: tileHover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (hovered) {
                    if (tile.hoverKey !== "")
                        launcher.hoveredAppId = tile.hoverKey;
                    tile.hovered();
                } else if (tile.hoverKey !== "" && launcher.hoveredAppId === tile.hoverKey) {
                    launcher.hoveredAppId = "";
                }
            }
            onPointChanged: {
                if (hovered && tile.hoverKey !== "" && launcher.hoveredAppId !== tile.hoverKey)
                    launcher.hoveredAppId = tile.hoverKey;
            }
        }
        TapHandler {
            id: tileTap
            acceptedButtons: Qt.LeftButton
            onTapped: point => {
                if (tilePinBtn.visible) {
                    const p = tile.mapToItem(tilePinBtn, point.position.x, point.position.y);
                    if (p.x >= 0 && p.x <= tilePinBtn.width && p.y >= 0 && p.y <= tilePinBtn.height)
                        return;
                }
                tile.launch();
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: (point, button) => tile.menu(tile, point.position.x, point.position.y)
        }

        PinButton {
            id: tilePinBtn
            z: 5
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            pinned: tile.pinned
            show: tile.hot
            onClicked: tile.togglePin()
        }
    }

    component AppRow: Item {
        id: arow
        property var entry: null
        property string hoverKey: ""
        property bool selected: false
        property bool pinned: false
        signal launch
        signal togglePin
        signal hovered
        signal menu(Item item, real x, real y)
        readonly property bool hot: hoverKey !== "" ? (launcher.hoveredAppId === hoverKey) : rowHover.hovered
        readonly property string detail: {
            if (!entry)
                return "";
            const g = String(entry.genericName || "");
            const c = String(entry.comment || "");
            if (g && c && g !== c)
                return g + " · " + c;
            return g || c || String(entry.id || "");
        }

        height: 56

        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 8
            radius: 12
            color: arow.hot || arow.selected ? Theme.cardHover : Qt.rgba(Theme.cardHover.r, Theme.cardHover.g, Theme.cardHover.b, 0)
            border.width: arow.hot || arow.selected ? 1 : 0
            border.color: arow.selected && !arow.hot
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.5)
                : Theme.cardHoverBorder
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        AppIcon {
            id: rowIcon
            entry: arow.entry
            x: 18
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            height: 36
            sourceSize: Qt.size(72, 72)
        }

        Column {
            anchors.left: rowIcon.right
            anchors.leftMargin: 12
            anchors.right: rowTail.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: arow.entry ? arow.entry.name : ""
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: arow.detail
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Row {
            id: rowTail
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                visible: arow.selected
                height: 20
                width: rowOpen.implicitWidth + 14
                radius: 6
                color: Theme.pillBg
                border.width: 1
                border.color: Theme.pillBorder
                Text {
                    id: rowOpen
                    anchors.centerIn: parent
                    text: "↵ 打开"
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }
            PinButton {
                id: rowPinBtn
                z: 5
                anchors.verticalCenter: parent.verticalCenter
                pinned: arow.pinned
                show: arow.hot
                onClicked: arow.togglePin()
            }
        }

        HoverHandler {
            id: rowHover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (hovered) {
                    if (arow.hoverKey !== "")
                        launcher.hoveredAppId = arow.hoverKey;
                    arow.hovered();
                } else if (arow.hoverKey !== "" && launcher.hoveredAppId === arow.hoverKey) {
                    launcher.hoveredAppId = "";
                }
            }
            onPointChanged: {
                if (hovered && arow.hoverKey !== "" && launcher.hoveredAppId !== arow.hoverKey)
                    launcher.hoveredAppId = arow.hoverKey;
            }
        }
        TapHandler {
            acceptedButtons: Qt.LeftButton
            onTapped: point => {
                if (rowPinBtn.visible) {
                    const p = arow.mapToItem(rowPinBtn, point.position.x, point.position.y);
                    if (p.x >= 0 && p.x <= rowPinBtn.width && p.y >= 0 && p.y <= rowPinBtn.height)
                        return;
                }
                arow.launch();
            }
        }
        TapHandler {
            acceptedButtons: Qt.RightButton
            onTapped: (point, button) => arow.menu(arow, point.position.x, point.position.y)
        }
    }


}
