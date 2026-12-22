import Quickshell
import Quickshell.Io
import QtQuick

// Folder stack popover: browse into subfolders in place, sort by time /
// name / type, image thumbnails, and drag items out to other apps.
PopoverPlate {
    id: stack

    required property var dockView
    property bool interactiveOpen: false
    property string folderPath: ""
    property Item anchorItem: null

    onInteractiveOpenChanged: {
        if (interactiveOpen) {
            currentPath = folderPath;
            refresh();
            restartWatch();
            if (dockView && dockView.folderPinned)
                Qt.callLater(() => stack.forceActiveFocus());
        } else {
            fileMenu.close();
            dirWatcher.running = false;
            if (dockView)
                dockView.overFolder = false;
        }
    }

    onFolderPathChanged: {
        currentPath = folderPath;
        if (interactiveOpen) {
            fileMenu.close();
            if (dockView && dockView.folderPinned)
                Qt.callLater(() => stack.forceActiveFocus());
        }
    }

    Connections {
        target: dockView
        function onFolderPinnedChanged() {
            if (stack.interactiveOpen && dockView && dockView.folderPinned)
                Qt.callLater(() => stack.forceActiveFocus());
        }
    }

    property string currentPath: folderPath
    property var entries: []
    property int total: 0
    property bool loading: false
    property string searchQuery: ""
    property int selIndex: -1
    property bool draggingOwn: false
    onDraggingOwnChanged: if (draggingOwn && dockView) dockView.folderPinned = true
    property bool dropHot: false

    HoverHandler {
        enabled: stack.interactiveOpen
        onHoveredChanged: if (stack.dockView) stack.dockView.overFolder = stack.interactiveOpen && hovered
    }

    focus: interactiveOpen
    onSearchQueryChanged: selIndex = -1

    readonly property bool listMode: Config.folderView === "list"
    readonly property var filteredEntries: {
        const q = searchQuery.trim().toLowerCase();
        if (!q)
            return entries;
        return entries.filter(it => it && String(it.name || "").toLowerCase().indexOf(q) >= 0);
    }

    readonly property int hostW: dockView && dockView.screen ? dockView.screen.width : 1280
    readonly property int hostH: dockView && dockView.screen ? dockView.screen.height : 800
    readonly property string edge: dockView ? dockView.edge : "bottom"
    readonly property int cols: 4
    readonly property int cellH: 104
    readonly property int listRowH: 44
    readonly property int filterBarH: 38
    readonly property int rowsVisible: Math.max(1, Math.min(4, Math.ceil(Math.max(1, filteredEntries.length) / cols)))
    readonly property int bodyContentH: listMode
        ? (Math.max(3, Math.min(8, Math.max(1, filteredEntries.length))) * listRowH)
        : (rowsVisible * cellH)
    readonly property bool nested: currentPath !== folderPath && currentPath !== ""
    readonly property string home: Quickshell.env("HOME")
    readonly property Flickable activeView: listMode ? list : grid

    width: Math.min(hostW - 24, 480)
    height: Math.min(hostH - 140, 56 + filterBarH + 1 + bodyContentH + 16 + 1 + 44)
    radius: 20

    function baseName(p) {
        if (!p)
            return "";
        if (p === "/")
            return "/";
        if (p === home)
            return "主目录";
        const slash = p.lastIndexOf("/");
        return slash >= 0 ? p.slice(slash + 1) : p;
    }

    function prettyPath(p) {
        return String(p || "").replace(home, "~");
    }

    readonly property var breadcrumbs: {
        const root = String(folderPath || "");
        const cur = String(currentPath || "");
        if (!cur)
            return [];
        if (!root || cur === root || cur.indexOf(root + "/") !== 0)
            return [{ label: baseName(cur), path: cur }];
        const out = [{ label: baseName(root), path: root }];
        const rel = cur.slice(root.length + 1).split("/");
        let acc = root;
        for (let i = 0; i < rel.length; i++) {
            if (!rel[i])
                continue;
            acc += "/" + rel[i];
            out.push({ label: rel[i], path: acc });
        }
        return out;
    }

    readonly property string listerScript:
        "import hashlib, json, os, pathlib, struct, sys\n"
        + "root, mode, show_h = sys.argv[1], sys.argv[2], (len(sys.argv) > 3 and sys.argv[3] == '1')\n"
        + "cache_dir = os.path.join(os.path.expanduser('~'), '.cache', 'thumbnails')\n"
        + "img_exts = {'.png', '.jpg', '.jpeg', '.webp', '.gif', '.bmp', '.svg', '.avif'}\n"
        + "try:\n"
        + "    from PIL import Image as _PILImage\n"
        + "except Exception:\n"
        + "    _PILImage = None\n"
        + "def thumb_for(p):\n"
        + "    try:\n"
        + "        uri = pathlib.Path(os.path.abspath(p)).as_uri()\n"
        + "        dig = hashlib.md5(uri.encode('utf-8')).hexdigest()\n"
        + "        for sub in ('large', 'normal'):\n"
        + "            cand = os.path.join(cache_dir, sub, dig + '.png')\n"
        + "            if os.path.exists(cand):\n"
        + "                return cand\n"
        + "    except Exception:\n"
        + "        pass\n"
        + "    return ''\n"
        + "def safe_img(p, ext, sz):\n"
        + "    if ext not in img_exts:\n"
        + "        return False\n"
        + "    if ext == '.svg':\n"
        + "        return sz < 4 * 1024 * 1024\n"
        + "    if sz <= 0 or sz >= 8 * 1024 * 1024:\n"
        + "        return False\n"
        + "    try:\n"
        + "        if ext == '.png':\n"
        + "            with open(p, 'rb') as f:\n"
        + "                h = f.read(24)\n"
        + "            if len(h) == 24 and h[:8] == b'\\x89PNG\\r\\n\\x1a\\n' and h[12:16] == b'IHDR':\n"
        + "                w, hh = struct.unpack('>II', h[16:24])\n"
        + "                return w > 0 and hh > 0 and (w * hh) <= 16000000\n"
        + "        if _PILImage is not None:\n"
        + "            with _PILImage.open(p) as im:\n"
        + "                w, hh = im.size\n"
        + "            return w > 0 and hh > 0 and (w * hh) <= 16000000\n"
        + "    except Exception:\n"
        + "        return False\n"
        + "    return sz < 4 * 1024 * 1024\n"
        + "rows = []\n"
        + "try:\n"
        + "    for name in os.listdir(root):\n"
        + "        if not show_h and name.startswith('.'):\n"
        + "            continue\n"
        + "        full = os.path.join(root, name)\n"
        + "        try:\n"
        + "            st = os.stat(full)\n"
        + "            is_dir = os.path.isdir(full)\n"
        + "            ext = '' if is_dir else os.path.splitext(name)[1].lower()\n"
        + "            sz = 0 if is_dir else st.st_size\n"
        + "            th = '' if is_dir else (thumb_for(full) if ext in img_exts or ext in {'.mp4', '.mkv', '.webm', '.pdf'} else '')\n"
        + "            rows.append({'name': name, 'path': full, 'isDir': is_dir, 'ext': ext, 'mtime': st.st_mtime, 'size': sz, 'thumb': th, 'safeImg': (False if is_dir else safe_img(full, ext, sz))})\n"
        + "        except OSError:\n"
        + "            pass\n"
        + "except OSError:\n"
        + "    pass\n"
        + "if mode == 'name':\n"
        + "    rows.sort(key=lambda r: (0 if r['isDir'] else 1, r['name'].lower()))\n"
        + "elif mode == 'type':\n"
        + "    rows.sort(key=lambda r: (0 if r['isDir'] else 1, r['ext'], r['name'].lower()))\n"
        + "else:\n"
        + "    rows.sort(key=lambda r: -r['mtime'])\n"
        + "print(json.dumps({'total': len(rows), 'rows': rows[:160]}, ensure_ascii=False))\n"

    readonly property string watchScript:
        "import ctypes, os, shutil, signal, sys\n"
        + "exe = shutil.which('inotifywait')\n"
        + "if not exe:\n"
        + "    raise SystemExit(0)\n"
        + "ctypes.CDLL('libc.so.6').prctl(1, signal.SIGTERM)\n"
        + "os.execv(exe, [exe, '-m', '-q', '-e', 'create,delete,moved_to,moved_from,close_write,attrib', sys.argv[1]])\n"

    function refresh() {
        if (!currentPath) {
            entries = [];
            total = 0;
            return;
        }
        loading = true;
        lister.running = false;
        lister.command = ["python3", "-c", listerScript, currentPath, Config.folderSort, Config.folderShowHidden ? "1" : "0"];
        lister.running = true;
    }

    function restartWatch() {
        dirWatcher.running = false;
        if (!currentPath)
            return;
        dirWatcher.command = ["python3", "-c", watchScript, currentPath];
        dirWatcher.running = true;
    }

    function enter(path) {
        if (dockView)
            dockView.folderPinned = true;
        currentPath = path;
        activeView.positionViewAtBeginning();
    }

    function goUp() {
        if (!nested)
            return;
        const slash = currentPath.lastIndexOf("/");
        const parentPath = slash > 0 ? currentPath.slice(0, slash) : "/";
        currentPath = (parentPath.length < folderPath.length) ? folderPath : parentPath;
    }

    property string menuPath: ""

    function openMenuFor(path, item, x, y, isCurrent) {
        if (!path)
            return;
        if (dockView)
            dockView.folderPinned = true;
        menuPath = path;
        FileActions.query(path, info => {
            let items = FileActions.menuFor(info, isCurrent && stack.nested
                ? [{ id: "up", label: "返回上一级", icon: "chevronLeft" }]
                : []);
            if (isCurrent)
                items = items.filter(it => it.id !== "enter");
            fileMenu.popupAt(item, x + 2, y + 2, items);
        });
    }

    function runMenu(item) {
        if (!item)
            return;
        if (item.id === "enter") {
            stack.enter(menuPath);
            return;
        }
        if (item.id === "up") {
            stack.goUp();
            return;
        }
        const close = FileActions.run(item, menuPath);
        if (item.id === "trash" || item.id === "compress" || item.id === "extract")
            refreshLater.restart();
        if (close && stack.dockView)
            stack.dockView.dismissPopups();
    }

    Timer {
        id: refreshLater
        interval: 900
        onTriggered: stack.refresh()
    }

    function thumbSource(item) {
        if (!item)
            return "";
        if (item.thumb)
            return "file://" + item.thumb;
        if (item.safeImg)
            return "file://" + item.path;
        return "";
    }

    function openItem(item) {
        if (!item)
            return;
        if (item.isDir) {
            enter(item.path);
            return;
        }
        const target = item.path;
        if (dockView)
            dockView.dismissPopups();
        Launch.openUrl(target);
    }

    function fmtSize(bytes) {
        const b = Number(bytes) || 0;
        if (b < 1024)
            return b + " B";
        if (b < 1024 * 1024)
            return Math.round(b / 102.4) / 10 + " KB";
        if (b < 1024 * 1024 * 1024)
            return Math.round(b / (1024 * 102.4)) / 10 + " MB";
        return Math.round(b / (1024 * 1024 * 102.4)) / 10 + " GB";
    }

    function fmtTime(mtime) {
        const sec = Number(mtime) || 0;
        if (!sec)
            return "";
        const d = new Date(sec * 1000);
        const now = new Date();
        const pad = n => (n < 10 ? "0" + n : "" + n);
        if (d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth() && d.getDate() === now.getDate())
            return "今天 " + pad(d.getHours()) + ":" + pad(d.getMinutes());
        if (d.getFullYear() === now.getFullYear())
            return (d.getMonth() + 1) + "/" + d.getDate();
        return d.getFullYear() + "/" + (d.getMonth() + 1) + "/" + d.getDate();
    }

    function isImage(item) {
        return !!item && [".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".svg", ".avif"].indexOf(item.ext) >= 0;
    }

    function iconCandidates(item) {
        if (!item)
            return Icons.named(["text-x-generic"]);
        if (item.isDir)
            return Icons.named(["folder"]);
        const ext = item.ext || "";
        if (stack.isImage(item))
            return Icons.named(["image-x-generic"]);
        if (ext === ".pdf")
            return Icons.named(["application-pdf", "x-office-document"]);
        if ([".doc", ".docx", ".odt", ".rtf"].indexOf(ext) >= 0)
            return Icons.named(["x-office-document", "application-vnd.oasis.opendocument.text"]);
        if ([".xls", ".xlsx", ".ods", ".csv"].indexOf(ext) >= 0)
            return Icons.named(["x-office-spreadsheet"]);
        if ([".ppt", ".pptx", ".odp"].indexOf(ext) >= 0)
            return Icons.named(["x-office-presentation"]);
        if ([".mp4", ".mkv", ".webm", ".mov", ".avi"].indexOf(ext) >= 0)
            return Icons.named(["video-x-generic"]);
        if ([".mp3", ".flac", ".wav", ".ogg", ".m4a"].indexOf(ext) >= 0)
            return Icons.named(["audio-x-generic"]);
        if ([".zip", ".tar", ".gz", ".xz", ".7z", ".rar", ".bz2", ".zst"].indexOf(ext) >= 0)
            return Icons.named(["package-x-generic", "application-x-archive"]);
        if ([".rpm", ".deb", ".appimage", ".flatpakref"].indexOf(ext) >= 0)
            return Icons.named(["application-x-rpm", "package-x-generic"]);
        if ([".md", ".txt", ".log", ".json", ".yaml", ".yml", ".toml", ".qml", ".py", ".sh", ".js", ".ts", ".cpp", ".h"].indexOf(ext) >= 0)
            return Icons.named(["text-x-generic"]);
        return Icons.named(["text-x-generic", "application-octet-stream"]);
    }

    onCurrentPathChanged: {
        searchQuery = "";
        selIndex = -1;
        if (interactiveOpen) {
            refresh();
            restartWatch();
        }
    }
    Component.onCompleted: {
        if (interactiveOpen) {
            refresh();
            restartWatch();
            if (dockView && dockView.folderPinned)
                Qt.callLater(() => stack.forceActiveFocus());
        }
    }
    Component.onDestruction: {
        dirWatcher.running = false;
        if (dockView)
            dockView.overFolder = false;
    }

    function moveSelection(delta) {
        const len = filteredEntries ? filteredEntries.length : 0;
        if (len === 0) {
            selIndex = -1;
            return;
        }
        if (selIndex < 0)
            selIndex = delta >= 0 ? 0 : len - 1;
        else
            selIndex = Math.max(0, Math.min(len - 1, selIndex + delta));
        activeView.positionViewAtIndex(selIndex, listMode ? ListView.Contain : GridView.Contain);
    }

    function handleKey(event) {
        const k = event.key;
        if (k === Qt.Key_Escape) {
            if (fileMenu.shown)
                fileMenu.close();
            else if (searchQuery !== "") {
                searchQuery = "";
                searchEdit.text = "";
            } else if (dockView)
                dockView.dismissPopups();
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Backspace && (!searchEdit.activeFocus || searchEdit.text === "")) {
            if (stack.nested) {
                stack.goUp();
                event.accepted = true;
            }
            return;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            const len = filteredEntries ? filteredEntries.length : 0;
            if (len > 0) {
                const idx = (selIndex >= 0 && selIndex < len) ? selIndex : 0;
                openItem(filteredEntries[idx]);
                event.accepted = true;
            }
            return;
        }
        if (k === Qt.Key_Down) {
            moveSelection(listMode ? 1 : cols);
            event.accepted = true;
        } else if (k === Qt.Key_Up) {
            moveSelection(listMode ? -1 : -cols);
            event.accepted = true;
        } else if (k === Qt.Key_Right && !listMode && (!searchEdit.activeFocus || searchEdit.text === "")) {
            moveSelection(1);
            event.accepted = true;
        } else if (k === Qt.Key_Left && !listMode && (!searchEdit.activeFocus || searchEdit.text === "")) {
            moveSelection(-1);
            event.accepted = true;
        }
    }

    Keys.onPressed: event => stack.handleKey(event)

    Connections {
        target: Config
        function onFolderSortChanged() { stack.refresh(); }
        function onFolderShowHiddenChanged() { stack.refresh(); }
    }

    Timer {
        id: watchDebounce
        interval: 280
        onTriggered: stack.refresh()
    }

    Process {
        id: dirWatcher
        stdout: SplitParser {
            onRead: watchDebounce.restart()
        }
    }

    Process {
        id: lister
        stdout: StdioCollector {
            onStreamFinished: {
                stack.loading = false;
                try {
                    const parsed = JSON.parse(this.text || "{}");
                    stack.entries = Array.isArray(parsed.rows) ? parsed.rows : [];
                    stack.total = Number(parsed.total) || stack.entries.length;
                } catch (e) {
                    stack.entries = [];
                    stack.total = 0;
                }
            }
        }
    }

    function hasItemAt(sx, sy) {
        if (!stack.listMode) {
            const gp = stack.mapToItem(grid, sx, sy);
            if (gp.x < 0 || gp.x > grid.width || gp.y < 0 || gp.y > grid.height)
                return false;
            return !!grid.itemAt(gp.x, gp.y + grid.contentY);
        }
        const lp = stack.mapToItem(list, sx, sy);
        if (lp.x < 0 || lp.x > list.width || lp.y < 0 || lp.y > list.height)
            return false;
        return !!list.itemAt(lp.x, lp.y + list.contentY);
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => mouse.accepted = true
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton && !stack.hasItemAt(mouse.x, mouse.y))
                stack.openMenuFor(stack.currentPath, stack, mouse.x, mouse.y, true);
        }
    }

    // Header
    Item {
        id: header
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 56

        IconButton {
            id: backBtn
            visible: stack.nested
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            icon: "chevronLeft"
            onClicked: stack.goUp()
        }

        Rectangle {
            id: folderBadge
            x: stack.nested ? backBtn.x + backBtn.width + 4 : 14
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            height: 30
            radius: 9
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.13 : 0.2)
            Glyph {
                anchors.centerIn: parent
                name: "folder"
                size: 16
                color: Theme.accent
            }
        }

        Column {
            anchors.left: folderBadge.right
            anchors.leftMargin: 10
            anchors.right: sortGroup.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: stack.baseName(stack.currentPath)
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 14
                font.weight: Font.DemiBold
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: stack.loading ? "正在读取…" : (stack.total + " 个项目" + (stack.total > stack.entries.length ? " · 显示前 " + stack.entries.length + " 个" : ""))
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 11
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Rectangle {
            id: sortGroup
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: sortRow.implicitWidth + 6
            height: 30
            radius: 9
            color: Theme.track

            Row {
                id: sortRow
                x: 3
                y: 3
                spacing: 0
                Repeater {
                    model: [
                        { key: "time", label: "最近" },
                        { key: "name", label: "名称" },
                        { key: "type", label: "类型" }
                    ]
                    Rectangle {
                        required property var modelData
                        readonly property bool active: Config.folderSort === modelData.key
                        width: sortLbl.implicitWidth + 16
                        height: 24
                        radius: 7
                        color: active ? (Theme.glassLight ? "white" : Qt.rgba(1, 1, 1, 0.16)) : "transparent"
                        border.width: active ? 1 : 0
                        border.color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.06) : Qt.rgba(1, 1, 1, 0.1)
                        Behavior on color { ColorAnimation { duration: 140 } }
                        Text {
                            id: sortLbl
                            anchors.centerIn: parent
                            text: modelData.label
                            color: parent.active ? Theme.text : Theme.textMuted
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.weight: parent.active ? Font.DemiBold : Font.Normal
                            font.hintingPreference: Font.PreferNoHinting
                            renderType: Text.QtRendering
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Config.set("folderSort", modelData.key) }
                    }
                }
            }
        }
    }

    // Filter + Hidden + View bar
    Item {
        id: filterBar
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: stack.filterBarH

        Rectangle {
            id: searchField
            x: 12
            anchors.right: hiddenBtn.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            radius: 9
            color: Theme.track
            border.width: searchEdit.activeFocus ? 1 : 0
            border.color: Theme.accent

            Glyph {
                x: 9
                anchors.verticalCenter: parent.verticalCenter
                name: "search"
                size: 13
                color: Theme.textMuted
            }

            TextInput {
                id: searchEdit
                anchors.left: parent.left
                anchors.leftMargin: 28
                anchors.right: clearFilterBtn.visible ? clearFilterBtn.left : parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text
                selectionColor: Theme.accent
                font.family: Theme.uiFont
                font.pixelSize: 12
                clip: true
                text: stack.searchQuery
                onActiveFocusChanged: if (activeFocus && stack.dockView) stack.dockView.folderPinned = true
                onTextChanged: if (stack.searchQuery !== text) stack.searchQuery = text
                Keys.onPressed: event => {
                    if (searchEdit.inputMethodComposing)
                        return;
                    stack.handleKey(event);
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: searchEdit.text === "" && !searchEdit.inputMethodComposing && searchEdit.preeditText === ""
                    text: "筛选当前文件夹…"
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }

            Item {
                id: clearFilterBtn
                visible: stack.searchQuery !== ""
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                Glyph {
                    anchors.centerIn: parent
                    name: "close"
                    size: 11
                    color: Theme.textMuted
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        stack.searchQuery = "";
                        searchEdit.text = "";
                    }
                }
            }
        }

        Rectangle {
            id: hiddenBtn
            anchors.right: viewGroup.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 9
            color: Config.folderShowHidden
                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.14 : 0.22)
                : Theme.track
            border.width: Config.folderShowHidden ? 1 : 0
            border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.35)
            Glyph {
                anchors.centerIn: parent
                name: "eye"
                size: 14
                color: Config.folderShowHidden ? Theme.accent : Theme.textMuted
            }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Config.set("folderShowHidden", !Config.folderShowHidden) }
        }

        Rectangle {
            id: viewGroup
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 58
            height: 28
            radius: 9
            color: Theme.track

            Row {
                x: 3
                y: 3
                spacing: 0
                Repeater {
                    model: [
                        { key: "grid", icon: "apps" },
                        { key: "list", icon: "list" }
                    ]
                    Rectangle {
                        required property var modelData
                        readonly property bool active: Config.folderView === modelData.key
                        width: 26
                        height: 22
                        radius: 6
                        color: active ? (Theme.glassLight ? "white" : Qt.rgba(1, 1, 1, 0.16)) : "transparent"
                        Glyph {
                            anchors.centerIn: parent
                            name: modelData.icon
                            size: 13
                            color: parent.active ? Theme.text : Theme.textMuted
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Config.set("folderView", modelData.key) }
                    }
                }
            }
        }
    }

    Rectangle {
        id: headerSep
        anchors.top: filterBar.bottom
        x: 14
        width: parent.width - 28
        height: 1
        color: Theme.hairline
    }

    Item {
        id: body
        anchors.top: headerSep.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footerSep.top
        anchors.margins: 8

        DropArea {
            anchors.fill: parent
            enabled: !stack.draggingOwn
            onEntered: drag => {
                if (!stack.draggingOwn && FileActions.hasDropUrls(drag)) {
                    stack.dropHot = true;
                    drag.accept(Qt.CopyAction);
                } else {
                    drag.accepted = false;
                }
            }
            onPositionChanged: drag => {
                if (!stack.draggingOwn)
                    drag.accept(Qt.CopyAction);
            }
            onExited: stack.dropHot = false
            onDropped: drop => {
                stack.dropHot = false;
                const urls = FileActions.extractDropUrls(drop);
                if (!stack.draggingOwn && urls.length > 0 && stack.currentPath) {
                    drop.accept(Qt.CopyAction);
                    if (FileActions.moveToFolder(urls, stack.currentPath))
                        Config.toast("已移动到「" + stack.baseName(stack.currentPath) + "」");
                }
            }
        }

        Rectangle {
            visible: stack.dropHot
            anchors.fill: parent
            radius: 12
            z: 20
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.10)
            border.width: 2
            border.color: Theme.accent
        }

        GridView {
            id: grid
            visible: !stack.listMode
            anchors.fill: parent
            SmoothWheel { flick: grid }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: Math.floor(width / stack.cols)
            cellHeight: stack.cellH
            model: stack.listMode ? [] : stack.filteredEntries

            delegate: Item {
                id: cell
                required property var modelData
                required property int index
                readonly property var item: modelData
                readonly property string resolvedThumb: stack.thumbSource(item)
                readonly property bool hasThumb: resolvedThumb !== ""
                readonly property var sources: stack.iconCandidates(item)
                property int attempt: 0
                readonly property bool selected: stack.selIndex === index
                readonly property bool hot: cellHover.hovered

                width: grid.cellWidth
                height: grid.cellHeight
                onSourcesChanged: attempt = 0

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: 12
                    color: (cell.hot || cell.selected) ? Theme.cardHover : Qt.rgba(Theme.cardHover.r, Theme.cardHover.g, Theme.cardHover.b, 0)
                    border.width: cell.selected ? 1.5 : (cell.hot ? 1 : 0)
                    border.color: cell.selected ? Theme.accent : Theme.cardHoverBorder
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                Item {
                    id: visual
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 10
                    width: 50
                    height: 50
                    scale: cellTap.pressed ? 0.93 : (cell.hot ? 1.06 : 1.0)
                    Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                    Image {
                        anchors.fill: parent
                        visible: !cell.hasThumb || thumb.status !== Image.Ready
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: false
                        asynchronous: true
                        source: cell.attempt < cell.sources.length ? cell.sources[cell.attempt] : ""
                        sourceSize: Qt.size(96, 96)
                        onStatusChanged: {
                            if (status === Image.Error && cell.attempt + 1 < cell.sources.length)
                                cell.attempt++;
                        }
                    }

                    Rectangle {
                        visible: cell.hasThumb && thumb.status === Image.Ready
                        anchors.centerIn: parent
                        width: thumb.paintedWidth + 4
                        height: thumb.paintedHeight + 4
                        radius: 4
                        color: "white"
                        border.width: 1
                        border.color: Qt.rgba(0, 0, 0, 0.12)
                    }
                    Image {
                        id: thumb
                        anchors.fill: parent
                        anchors.margins: 2
                        visible: cell.hasThumb && status === Image.Ready
                        source: cell.resolvedThumb
                        fillMode: Image.PreserveAspectFit
                        sourceSize: Qt.size(112, 112)
                        asynchronous: true
                        smooth: true
                        cache: false
                    }
                }

                Text {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: visual.bottom
                    anchors.topMargin: 7
                    anchors.leftMargin: 7
                    anchors.rightMargin: 7
                    text: cell.item ? cell.item.name : ""
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    lineHeight: 1.1
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WrapAnywhere
                    maximumLineCount: 2
                    elide: Text.ElideMiddle
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }

                // Drag a file out to another app (Dolphin, browsers, chat apps…).
                Item {
                    id: dragProxy
                    Drag.active: cellDrag.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction | Qt.LinkAction
                    Drag.mimeData: ({ "text/uri-list": "file://" + encodeURI(cell.item ? cell.item.path : "") })
                }

                HoverHandler {
                    id: cellHover
                    cursorShape: Qt.PointingHandCursor
                }
                DragHandler {
                    id: cellDrag
                    target: null
                    dragThreshold: 12
                    onActiveChanged: stack.draggingOwn = active
                }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    gesturePolicy: TapHandler.WithinBounds
                    onTapped: (point, button) => {
                        if (cell.item)
                            stack.openMenuFor(cell.item.path, cell, point.position.x, point.position.y, false);
                    }
                }
                TapHandler {
                    id: cellTap
                    acceptedButtons: Qt.LeftButton
                    onTapped: stack.openItem(cell.item)
                }
            }
        }

        ListView {
            id: list
            visible: stack.listMode
            anchors.fill: parent
            SmoothWheel { flick: list }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: stack.listMode ? stack.filteredEntries : []

            delegate: Item {
                id: rowCell
                required property var modelData
                required property int index
                readonly property var item: modelData
                readonly property string resolvedThumb: stack.thumbSource(item)
                readonly property bool hasThumb: resolvedThumb !== ""
                readonly property var sources: stack.iconCandidates(item)
                property int attempt: 0
                readonly property bool selected: stack.selIndex === index
                readonly property bool hot: rowHover.hovered

                width: list.width
                height: stack.listRowH
                onSourcesChanged: attempt = 0

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 10
                    color: (rowCell.hot || rowCell.selected) ? Theme.cardHover : Qt.rgba(Theme.cardHover.r, Theme.cardHover.g, Theme.cardHover.b, 0)
                    border.width: rowCell.selected ? 1.5 : (rowCell.hot ? 1 : 0)
                    border.color: rowCell.selected ? Theme.accent : Theme.cardHoverBorder
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                Item {
                    id: rowIconBox
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    Image {
                        anchors.fill: parent
                        visible: !rowCell.hasThumb || rowThumb.status !== Image.Ready
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: false
                        asynchronous: true
                        source: rowCell.attempt < rowCell.sources.length ? rowCell.sources[rowCell.attempt] : ""
                        sourceSize: Qt.size(64, 64)
                        onStatusChanged: {
                            if (status === Image.Error && rowCell.attempt + 1 < rowCell.sources.length)
                                rowCell.attempt++;
                        }
                    }
                    Image {
                        id: rowThumb
                        anchors.fill: parent
                        visible: rowCell.hasThumb && status === Image.Ready
                        source: rowCell.resolvedThumb
                        fillMode: Image.PreserveAspectFit
                        sourceSize: Qt.size(64, 64)
                        asynchronous: true
                        smooth: true
                        cache: false
                    }
                }

                Text {
                    anchors.left: rowIconBox.right
                    anchors.leftMargin: 10
                    anchors.right: rowMeta.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: rowCell.item ? rowCell.item.name : ""
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    elide: Text.ElideMiddle
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }

                Text {
                    id: rowMeta
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: !rowCell.item ? "" : (rowCell.item.isDir ? stack.fmtTime(rowCell.item.mtime) : (stack.fmtSize(rowCell.item.size) + " · " + stack.fmtTime(rowCell.item.mtime)))
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }

                Item {
                    Drag.active: rowDrag.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction | Qt.LinkAction
                    Drag.mimeData: ({ "text/uri-list": "file://" + encodeURI(rowCell.item ? rowCell.item.path : "") })
                }
                HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
                DragHandler { id: rowDrag; target: null; dragThreshold: 12; onActiveChanged: stack.draggingOwn = active }
                TapHandler {
                    acceptedButtons: Qt.RightButton
                    gesturePolicy: TapHandler.WithinBounds
                    onTapped: (point, button) => {
                        if (rowCell.item)
                            stack.openMenuFor(rowCell.item.path, rowCell, point.position.x, point.position.y, false);
                    }
                }
                TapHandler {
                    acceptedButtons: Qt.LeftButton
                    onTapped: stack.openItem(rowCell.item)
                }
            }
        }

        Rectangle {
            visible: stack.activeView.contentHeight > stack.activeView.height + 2
            x: parent.width - 3
            width: 3
            radius: 1.5
            y: (stack.activeView.height - height) * Math.max(0, Math.min(1, stack.activeView.contentY / Math.max(1, stack.activeView.contentHeight - stack.activeView.height)))
            height: Math.max(24, stack.activeView.height * stack.activeView.height / Math.max(1, stack.activeView.contentHeight))
            color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(1, 1, 1, 0.24)
            opacity: stack.activeView.moving ? 0.9 : 0.35
        }

        Column {
            anchors.centerIn: parent
            spacing: 8
            visible: !stack.loading && stack.filteredEntries.length === 0
            Glyph {
                anchors.horizontalCenter: parent.horizontalCenter
                name: stack.searchQuery.trim() !== "" ? "search" : "folder"
                size: 26
                color: Theme.textMuted
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: stack.searchQuery.trim() !== "" ? "没有匹配的项目" : "文件夹为空"
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Medium
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }
    }

    Rectangle {
        id: footerSep
        anchors.bottom: footer.top
        x: 14
        width: parent.width - 28
        height: 1
        color: Theme.hairline
    }

    Item {
        id: footer
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 44

        Flickable {
            x: 14
            anchors.right: openBtn.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            clip: true
            contentWidth: crumbRow.implicitWidth
            contentHeight: 26
            boundsBehavior: Flickable.StopAtBounds
            onContentWidthChanged: contentX = Math.max(0, contentWidth - width)

            Row {
                id: crumbRow
                height: 26
                spacing: 2
                Repeater {
                    model: stack.breadcrumbs
                    Row {
                        required property int index
                        required property var modelData
                        readonly property bool last: index === stack.breadcrumbs.length - 1
                        height: 26
                        spacing: 2

                        Text {
                            visible: index > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "/"
                            color: Theme.textMuted
                            opacity: 0.6
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                        }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: crumbLbl.implicitWidth + 10
                            height: 22
                            radius: 6
                            color: !last && crumbHover.hovered ? Theme.cardHover : "transparent"
                            Text {
                                id: crumbLbl
                                anchors.centerIn: parent
                                text: modelData.label
                                color: last ? Theme.text : Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: last ? Font.DemiBold : Font.Normal
                                font.hintingPreference: Font.PreferNoHinting
                                renderType: Text.QtRendering
                            }
                            HoverHandler {
                                id: crumbHover
                                enabled: !last
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler {
                                enabled: !last
                                onTapped: stack.enter(modelData.path)
                            }
                        }
                    }
                }
            }
        }

        PanelButton {
            id: openBtn
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            compact: true
            variant: "ghost"
            icon: "external"
            text: "在文件管理器中打开"
            onClicked: {
                const p = stack.currentPath;
                if (stack.dockView)
                    stack.dockView.dismissPopups();
                if (p)
                    Launch.openUrl(p);
            }
        }
    }

    PopMenu {
        id: fileMenu
        onTriggered: item => stack.runMenu(item)
    }
}
