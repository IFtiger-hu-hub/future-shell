import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

Item {
    id: clipRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    property int selectedIndex: 0
    property string activeCategory: "all"
    property string searchQuery: ""

    readonly property var categoryDefs: [
        { key: "all",        label: "全部",     icon: "apps" },
        { key: "pinned",     label: "收藏",     icon: "keep" },
        { key: "text",       label: "文本",     icon: "notes" },
        { key: "link",       label: "链接",     icon: "link" },
        { key: "image",      label: "图片",     icon: "image" },
        { key: "code_color", label: "代码/色值", icon: "code" }
    ]

    function itemCategory(it) {
        if (!it || typeof it !== "object")
            return "text";
        if (it.kind === "image" || it.category === "image")
            return "image";
        return String(it.category || "text");
    }

    function matchCategory(it, catKey) {
        if (!it)
            return false;
        if (catKey === "all")
            return true;
        if (catKey === "pinned")
            return !!it.pinned;
        const c = itemCategory(it);
        if (catKey === "code_color")
            return c === "code" || c === "color";
        return c === catKey;
    }

    function countForCategory(catKey) {
        const all = SystemServices.clipboardHistory || [];
        let cnt = 0;
        for (let i = 0; i < all.length; i++) {
            if (matchCategory(all[i], catKey))
                cnt++;
        }
        return cnt;
    }

    readonly property int unpinnedCount: {
        const all = SystemServices.clipboardHistory || [];
        let cnt = 0;
        for (let i = 0; i < all.length; i++) {
            if (all[i] && !all[i].pinned)
                cnt++;
        }
        return cnt;
    }

    readonly property var filteredList: {
        const all = SystemServices.clipboardHistory || [];
        const cat = clipRoot.activeCategory;
        const q = clipRoot.searchQuery.trim().toLowerCase();
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const it = all[i];
            if (!matchCategory(it, cat))
                continue;
            if (q !== "") {
                const hay = [
                    it.text || "",
                    it.preview || "",
                    it.domain || "",
                    it.label || "",
                    it.colorHex || ""
                ].join(" ").toLowerCase();
                if (hay.indexOf(q) < 0)
                    continue;
            }
            out.push(it);
        }
        return out;
    }

    onFilteredListChanged: {
        if (selectedIndex >= filteredList.length)
            selectedIndex = Math.max(0, filteredList.length - 1);
    }

    readonly property real preferredWidth: ThemeState.sc(420)
    readonly property real preferredHeight: {
        const list = clipRoot.filteredList || [];
        const maxAvail = (clipRoot.screen ? clipRoot.screen.height : 800) - ThemeState.sc((ThemeState.edgeFor(clipRoot.screenName) === "top" || ThemeState.edgeFor(clipRoot.screenName) === "bottom") ? 96 : 48);
        let est = 0;
        if (list.length === 0) {
            est = ThemeState.sc(140);
        } else if (list.length <= 4 && clipList.contentHeight > 0) {
            est = clipList.contentHeight;
        } else {
            for (let i = 0; i < list.length; i++) {
                const it = list[i];
                const isImg = typeof it === "object" && it !== null && it.kind === "image";
                est += isImg ? ThemeState.sc(156) : ThemeState.sc(64);
                if (i > 0)
                    est += ThemeState.sc(4);
            }
        }
        return Math.min(maxAvail, Math.min(ThemeState.sc(580), Math.max(ThemeState.sc(280), ThemeState.sc(138) + est + ThemeState.sc(28))));
    }
    readonly property int preferredCornerRadius: ThemeState.sc(32)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    function activateFocus() {
        searchInput.forceActiveFocus();
    }

    function ensureIndexVisible(idx) {
        if (idx >= 0 && idx < clipList.count)
            clipList.positionViewAtIndex(idx, ListView.Contain);
    }

    function stepCategory(delta) {
        const defs = clipRoot.categoryDefs;
        let idx = 0;
        for (let i = 0; i < defs.length; i++) {
            if (defs[i].key === clipRoot.activeCategory) {
                idx = i;
                break;
            }
        }
        const next = (idx + delta + defs.length) % defs.length;
        clipRoot.activeCategory = defs[next].key;
        clipRoot.selectedIndex = 0;
    }

    onIsOpenChanged: {
        if (isOpen) {
            selectedIndex = 0;
            searchQuery = "";
            searchInput.text = "";
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            selectedIndex = 0;
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    FocusScope {
        id: navScope
        anchors.fill: parent
        focus: clipRoot.isOpen

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: ThemeState.sc(14)
            spacing: ThemeState.sc(8)

            // 1. Header Card
            Rectangle {
                id: headerCard
                Layout.fillWidth: true
                Layout.preferredHeight: ThemeState.sc(52)
                radius: ThemeState.sc(18)
                color: ThemeState.tileBg

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: ThemeState.sc(8)
                    spacing: ThemeState.sc(10)

                    Rectangle {
                        width: ThemeState.sc(36)
                        height: ThemeState.sc(36)
                        radius: ThemeState.sc(12)
                        color: ThemeState.m3primaryContainer

                        Md3Icon {
                            anchors.centerIn: parent
                            name: "content_paste"
                            size: ThemeState.sc(19)
                            fill: 1.0
                            color: ThemeState.m3onPrimaryContainer
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        RowLayout {
                            spacing: ThemeState.sc(6)
                            Text {
                                text: "智能剪贴板"
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(14)
                                font.weight: Font.Bold
                                color: ThemeState.m3onSurface
                            }
                            Rectangle {
                                height: ThemeState.sc(18)
                                implicitWidth: Math.max(ThemeState.sc(20), cCntTxt.implicitWidth + ThemeState.sc(10))
                                radius: height / 2
                                color: clipRoot.filteredList.length > 0 ? ThemeState.m3primary : ThemeState.wellInCardBg

                                Text {
                                    id: cCntTxt
                                    anchors.centerIn: parent
                                    text: String(clipRoot.filteredList.length)
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(10)
                                    font.weight: Font.Bold
                                    color: clipRoot.filteredList.length > 0 ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                                }
                            }
                        }

                        Text {
                            text: "Tab 切分类 · ↑/↓ Enter 写回 · 收藏项免清空"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(10)
                            color: ThemeState.m3onSurfaceVariant
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Item {
                        visible: clipRoot.unpinnedCount > 0
                        height: ThemeState.sc(34)
                        implicitWidth: clearTxt.implicitWidth + ThemeState.sc(20)

                        Rectangle {
                            anchors.fill: parent
                            radius: ThemeState.sc(12)
                            color: ThemeState.m3secondaryContainer
                        }

                        Text {
                            id: clearTxt
                            anchors.centerIn: parent
                            text: "清空未收藏"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(11)
                            font.weight: Font.DemiBold
                            color: ThemeState.m3onSecondaryContainer
                        }

                        Md3StateLayer {
                            radius: ThemeState.sc(12)
                            stateColor: ThemeState.m3onSecondaryContainer
                            onClicked: SystemServices.clearClipboardHistory(false)
                        }
                    }
                }
            }

            // 2. Search Input Pill
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: ThemeState.sc(36)
                radius: ThemeState.sc(18)
                color: ThemeState.tileBg

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: ThemeState.sc(12)
                    anchors.rightMargin: ThemeState.sc(10)
                    spacing: ThemeState.sc(8)

                    Md3Icon {
                        name: "search"
                        size: ThemeState.sc(17)
                        color: searchInput.activeFocus ? ThemeState.m3primary : ThemeState.m3onSurfaceVariant
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            visible: searchInput.text === ""
                            anchors.verticalCenter: parent.verticalCenter
                            text: "搜索文本、链接域名、代码或色值..."
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(11.5)
                            color: ThemeState.m3onSurfaceVariant
                        }

                        TextInput {
                            id: searchInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(12)
                            color: ThemeState.m3onSurface
                            selectionColor: ThemeState.m3primaryContainer
                            selectedTextColor: ThemeState.m3onPrimaryContainer
                            clip: true
                            onTextChanged: {
                                clipRoot.searchQuery = text;
                                clipRoot.selectedIndex = 0;
                            }

                            Keys.onPressed: event => {
                                const list = clipRoot.filteredList || [];
                                const n = list.length;
                                if (event.key === Qt.Key_Escape) {
                                    if (searchInput.text !== "") {
                                        searchInput.text = "";
                                    } else {
                                        ThemeState.closePopups();
                                    }
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Tab) {
                                    clipRoot.stepCategory(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Backtab) {
                                    clipRoot.stepCategory(-1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Down && n > 0) {
                                    clipRoot.selectedIndex = (clipRoot.selectedIndex + 1) % n;
                                    clipRoot.ensureIndexVisible(clipRoot.selectedIndex);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Up && n > 0) {
                                    clipRoot.selectedIndex = (clipRoot.selectedIndex - 1 + n) % n;
                                    clipRoot.ensureIndexVisible(clipRoot.selectedIndex);
                                    event.accepted = true;
                                } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && n > 0) {
                                    const idx = Math.max(0, Math.min(n - 1, clipRoot.selectedIndex));
                                    SystemServices.activateClipboardItem(list[idx]);
                                    ThemeState.closePopups();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Delete && searchInput.text === "" && n > 0) {
                                    const idx = Math.max(0, Math.min(n - 1, clipRoot.selectedIndex));
                                    if (list[idx] && list[idx].id)
                                        SystemServices.removeClipboardItem(list[idx].id);
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    Item {
                        visible: searchInput.text !== ""
                        width: ThemeState.sc(22)
                        height: ThemeState.sc(22)

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: ThemeState.wellInCardBg
                        }
                        Md3Icon {
                            anchors.centerIn: parent
                            name: "close"
                            size: ThemeState.sc(13)
                            color: ThemeState.m3onSurfaceVariant
                        }
                        Md3StateLayer {
                            radius: width / 2
                            stateColor: ThemeState.m3onSurface
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // 3. Category Filter Pills
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: ThemeState.sc(32)
                contentWidth: catRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: catRow
                    height: parent.height
                    spacing: ThemeState.sc(5)

                    Repeater {
                        model: clipRoot.categoryDefs
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool selected: clipRoot.activeCategory === modelData.key
                            readonly property int catCount: {
                                SystemServices.clipboardHistory;
                                return clipRoot.countForCategory(modelData.key);
                            }

                            height: ThemeState.sc(30)
                            width: catInner.implicitWidth + ThemeState.sc(18)
                            radius: height / 2
                            color: selected ? ThemeState.m3primary : ThemeState.tileBg

                            Behavior on color { ColorAnimation { duration: 140 } }

                            Row {
                                id: catInner
                                anchors.centerIn: parent
                                spacing: ThemeState.sc(4)

                                Md3Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: modelData.icon
                                    size: ThemeState.sc(14)
                                    fill: selected ? 1.0 : 0.0
                                    color: selected ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label + (catCount > 0 && modelData.key !== "all" ? (" " + catCount) : "")
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11)
                                    font.weight: selected ? Font.Bold : Font.Medium
                                    color: selected ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                }
                            }

                            Md3StateLayer {
                                radius: height / 2
                                stateColor: selected ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                onClicked: {
                                    clipRoot.activeCategory = modelData.key;
                                    clipRoot.selectedIndex = 0;
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // 4. Filtered Clipboard List
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Rectangle {
                    visible: clipRoot.filteredList.length === 0
                    anchors.fill: parent
                    radius: ThemeState.sc(18)
                    color: ThemeState.tileBg

                    ColumnLayout {
                        anchors.centerIn: parent
                        spacing: ThemeState.sc(6)

                        Rectangle {
                            Layout.alignment: Qt.AlignHCenter
                            width: ThemeState.sc(42)
                            height: ThemeState.sc(42)
                            radius: ThemeState.sc(14)
                            color: ThemeState.m3secondaryContainer

                            Md3Icon {
                                anchors.centerIn: parent
                                name: clipRoot.activeCategory === "pinned" ? "keep" : "inventory_2"
                                size: ThemeState.sc(22)
                                color: ThemeState.m3onSecondaryContainer
                            }
                        }
                        Text {
                            Layout.alignment: Qt.AlignHCenter
                            horizontalAlignment: Text.AlignHCenter
                            text: clipRoot.searchQuery.trim() !== ""
                                ? "没有匹配「" + clipRoot.searchQuery.trim() + "」的记录"
                                : (clipRoot.activeCategory === "pinned"
                                    ? "暂无收藏记录\n点击条目右侧图钉可永久保留常用内容"
                                    : "该分类下暂无剪贴板记录")
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(11.5)
                            lineHeight: 1.35
                            color: ThemeState.m3onSurfaceVariant
                        }
                    }
                }

                ListView {
                    id: clipList
                    visible: clipRoot.filteredList.length > 0
                    anchors.fill: parent
                    clip: true
                    spacing: ThemeState.sc(4)
                    cacheBuffer: 200
                    boundsBehavior: Flickable.StopAtBounds
                    model: clipRoot.filteredList
                    delegate: Rectangle {
                        id: card
                        required property var modelData
                        required property int index

                        readonly property bool isFirst: index === 0
                        readonly property bool isLast: index === clipList.count - 1
                        readonly property real outerR: ThemeState.sc(18)
                        readonly property real jointR: ThemeState.sc(8)

                        readonly property string cat: clipRoot.itemCategory(modelData)
                        readonly property bool isImage: cat === "image"
                        readonly property bool isLink: cat === "link"
                        readonly property bool isColor: cat === "color"
                        readonly property bool isCode: cat === "code"
                        readonly property bool isPinned: !!(modelData && modelData.pinned)
                        readonly property string itemId: (modelData && modelData.id) ? String(modelData.id) : ""
                        readonly property string itemText: (typeof modelData === "string")
                            ? modelData
                            : ((modelData && modelData.text) ? String(modelData.text) : "")
                        readonly property bool keyboardSel: clipRoot.selectedIndex === index

                        width: clipList.width
                        height: {
                            if (isImage)
                                return ThemeState.sc(156);
                            if (isColor)
                                return ThemeState.sc(56);
                            if (isCode)
                                return Math.max(ThemeState.sc(60), codeTxt.implicitHeight + ThemeState.sc(34));
                            if (isLink)
                                return Math.max(ThemeState.sc(58), linkTxt.implicitHeight + ThemeState.sc(36));
                            return Math.max(ThemeState.sc(48), plainTxt.implicitHeight + ThemeState.sc(24));
                        }
                        topLeftRadius: isFirst ? outerR : jointR
                        topRightRadius: isFirst ? outerR : jointR
                        bottomLeftRadius: isLast ? outerR : jointR
                        bottomRightRadius: isLast ? outerR : jointR
                        color: keyboardSel ? ThemeState.m3secondaryContainer : ThemeState.tileBg

                        Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                        HoverHandler {
                            id: cardHover
                            onHoveredChanged: if (hovered) clipRoot.selectedIndex = card.index
                        }

                        // Left active selection bar
                        Rectangle {
                            visible: card.keyboardSel
                            width: ThemeState.sc(3.5)
                            height: Math.min(ThemeState.sc(24), parent.height - ThemeState.sc(16))
                            radius: width / 2
                            anchors.left: parent.left
                            anchors.leftMargin: ThemeState.sc(5)
                            anchors.verticalCenter: parent.verticalCenter
                            color: ThemeState.m3primary
                        }

                        // A. Color Swatch Layout
                        RowLayout {
                            visible: card.isColor
                            anchors.left: parent.left
                            anchors.right: actionsRow.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: ThemeState.sc(12)
                            anchors.rightMargin: ThemeState.sc(8)
                            spacing: ThemeState.sc(10)

                            Rectangle {
                                width: ThemeState.sc(34)
                                height: ThemeState.sc(34)
                                radius: ThemeState.sc(10)
                                color: (card.isColor && card.modelData.colorHex) ? card.modelData.colorHex : ThemeState.m3primary
                                border.width: 1.5
                                border.color: ThemeState.m3outlineVariant
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Text {
                                    text: card.itemText.trim()
                                    font.family: "JetBrainsMonoNL NFM, monospace"
                                    font.pixelSize: ThemeState.sf(13)
                                    font.weight: Font.Bold
                                    color: card.keyboardSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: "颜色色值 · 点击复制"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(10)
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }
                        }

                        // B. Link Layout
                        RowLayout {
                            visible: card.isLink
                            anchors.left: parent.left
                            anchors.right: actionsRow.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: ThemeState.sc(12)
                            anchors.rightMargin: ThemeState.sc(8)
                            spacing: ThemeState.sc(10)

                            Rectangle {
                                width: ThemeState.sc(34)
                                height: ThemeState.sc(34)
                                radius: ThemeState.sc(10)
                                color: ThemeState.m3tertiaryContainer

                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "language"
                                    size: ThemeState.sc(18)
                                    color: ThemeState.m3onTertiaryContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2

                                Row {
                                    spacing: ThemeState.sc(6)
                                    Rectangle {
                                        height: ThemeState.sc(16)
                                        width: domTxt.implicitWidth + ThemeState.sc(10)
                                        radius: height / 2
                                        color: ThemeState.m3primaryContainer
                                        Text {
                                            id: domTxt
                                            anchors.centerIn: parent
                                            text: (card.modelData && card.modelData.domain) ? String(card.modelData.domain) : "链接"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(9.5)
                                            font.weight: Font.Bold
                                            color: ThemeState.m3onPrimaryContainer
                                        }
                                    }
                                }

                                Text {
                                    id: linkTxt
                                    Layout.fillWidth: true
                                    text: card.itemText.trim()
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: Font.Medium
                                    color: card.keyboardSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                    maximumLineCount: 2
                                    elide: Text.ElideMiddle
                                    wrapMode: Text.WrapAnywhere
                                }
                            }
                        }

                        // C. Code / Command Layout
                        Column {
                            visible: card.isCode
                            anchors.left: parent.left
                            anchors.right: actionsRow.left
                            anchors.top: parent.top
                            anchors.leftMargin: ThemeState.sc(12)
                            anchors.rightMargin: ThemeState.sc(8)
                            anchors.topMargin: ThemeState.sc(8)
                            spacing: ThemeState.sc(4)

                            Rectangle {
                                height: ThemeState.sc(16)
                                width: codeTag.implicitWidth + ThemeState.sc(10)
                                radius: height / 2
                                color: ThemeState.m3tertiaryContainer
                                Text {
                                    id: codeTag
                                    anchors.centerIn: parent
                                    text: "代码 / 命令"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(9.5)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onTertiaryContainer
                                }
                            }

                            Text {
                                id: codeTxt
                                width: parent.width
                                text: card.itemText.replace(/\r\n/g, "\n").trim()
                                font.family: "JetBrainsMonoNL NFM, monospace"
                                font.pixelSize: ThemeState.sf(11)
                                color: card.keyboardSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                wrapMode: Text.WrapAnywhere
                            }
                        }

                        // D. Plain Text Layout
                        Text {
                            id: plainTxt
                            visible: !card.isImage && !card.isLink && !card.isColor && !card.isCode
                            anchors.left: parent.left
                            anchors.right: actionsRow.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: ThemeState.sc(14)
                            anchors.rightMargin: ThemeState.sc(8)
                            text: card.itemText.replace(/\s+/g, " ").trim()
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(12)
                            font.weight: card.keyboardSel ? Font.Medium : Font.Normal
                            color: card.keyboardSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            wrapMode: Text.Wrap
                        }

                        // E. Image Layout
                        ColumnLayout {
                            visible: card.isImage
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(8)
                            spacing: ThemeState.sc(6)

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                topLeftRadius: card.isFirst ? ThemeState.sc(10) : ThemeState.sc(4)
                                topRightRadius: card.isFirst ? ThemeState.sc(10) : ThemeState.sc(4)
                                bottomLeftRadius: ThemeState.sc(8)
                                bottomRightRadius: ThemeState.sc(8)
                                color: ThemeState.wellInCardBg
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    anchors.margins: ThemeState.sc(4)
                                    source: (card.isImage && card.modelData.path) ? ("file://" + card.modelData.path) : ""
                                    fillMode: Image.PreserveAspectFit
                                    asynchronous: true
                                    cache: false
                                    mipmap: false
                                    smooth: true
                                    sourceSize: Qt.size(480, 260)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: ThemeState.sc(4)
                                Layout.rightMargin: ThemeState.sc(76)
                                spacing: ThemeState.sc(6)

                                Md3Icon {
                                    name: "image"
                                    size: ThemeState.sc(15)
                                    fill: 1.0
                                    color: ThemeState.m3primary
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: {
                                        if (!card.isImage)
                                            return "";
                                        const dims = (card.modelData.w && card.modelData.h)
                                            ? (card.modelData.w + "×" + card.modelData.h)
                                            : "图像";
                                        const kb = card.modelData.sizeKb ? (" · " + card.modelData.sizeKb + " KB") : "";
                                        const lbl = card.modelData.label ? (card.modelData.label + " · ") : "图片 · ";
                                        return lbl + dims + kb;
                                    }
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11)
                                    font.weight: Font.Medium
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }
                        }

                        // Card Click -> Copy & Close
                        Md3StateLayer {
                            topLeftRadius: card.topLeftRadius
                            topRightRadius: card.topRightRadius
                            bottomLeftRadius: card.bottomLeftRadius
                            bottomRightRadius: card.bottomRightRadius
                            stateColor: card.keyboardSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                            onClicked: {
                                SystemServices.activateClipboardItem(card.modelData);
                                ThemeState.closePopups();
                            }
                        }

                        // Right Action Buttons (Open Link + Pin/Favorite + Delete)
                        Row {
                            id: actionsRow
                            z: 2
                            spacing: ThemeState.sc(4)
                            anchors.right: parent.right
                            anchors.rightMargin: ThemeState.sc(8)
                            anchors.bottom: card.isImage ? parent.bottom : undefined
                            anchors.bottomMargin: card.isImage ? ThemeState.sc(6) : 0
                            anchors.verticalCenter: card.isImage ? undefined : parent.verticalCenter

                            // Open URL in browser button (for Link items)
                            Item {
                                visible: card.isLink && !!(card.modelData && card.modelData.url)
                                width: ThemeState.sc(26)
                                height: ThemeState.sc(26)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: ThemeState.sc(8)
                                    color: ThemeState.m3primaryContainer
                                }
                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "open_in_new"
                                    size: ThemeState.sc(14)
                                    color: ThemeState.m3onPrimaryContainer
                                }
                                Md3StateLayer {
                                    radius: ThemeState.sc(8)
                                    stateColor: ThemeState.m3onPrimaryContainer
                                    onClicked: {
                                        SystemServices.openClipboardUrl(card.modelData.url);
                                        ThemeState.closePopups();
                                    }
                                }
                            }

                            // Pin / Favorite button
                            Item {
                                visible: card.itemId !== "" && (card.isPinned || cardHover.hovered || card.keyboardSel)
                                width: ThemeState.sc(26)
                                height: ThemeState.sc(26)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: ThemeState.sc(8)
                                    color: card.isPinned
                                        ? ThemeState.m3primary
                                        : (card.keyboardSel ? Qt.alpha(ThemeState.m3onSecondaryContainer, 0.12) : ThemeState.wellInCardBg)
                                }
                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "keep"
                                    size: ThemeState.sc(14)
                                    fill: card.isPinned ? 1.0 : 0.0
                                    color: card.isPinned ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                                }
                                Md3StateLayer {
                                    radius: ThemeState.sc(8)
                                    stateColor: card.isPinned ? ThemeState.m3onPrimary : ThemeState.m3primary
                                    onClicked: SystemServices.togglePinClipboardItem(card.itemId)
                                }
                            }

                            // Delete button
                            Item {
                                visible: card.itemId !== "" && (cardHover.hovered || card.keyboardSel)
                                width: ThemeState.sc(26)
                                height: ThemeState.sc(26)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: ThemeState.sc(8)
                                    color: card.keyboardSel ? Qt.alpha(ThemeState.m3onSecondaryContainer, 0.12) : ThemeState.wellInCardBg
                                }
                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: ThemeState.sc(14)
                                    color: ThemeState.m3onSurfaceVariant
                                }
                                Md3StateLayer {
                                    radius: ThemeState.sc(8)
                                    stateColor: ThemeState.m3error
                                    onClicked: SystemServices.removeClipboardItem(card.itemId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
