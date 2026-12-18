import QtQuick

// In-popover context menu with one level of cascading submenus.
// Fill the host popover with it and call popup(x, y, items).
//
// item: { id, label, icon, iconSource, badge, destructive, disabled, divider,
//         header, keepOpen, children: [item…] }
Item {
    id: pm

    property bool captureBackdrop: true
    property bool takeFocusOnPopup: true
    property var _hostSurface: null

    property var items: []
    property var subItems: []
    property int subParentIndex: -1
    property int mainFocusIndex: -1
    property int subFocusIndex: -1
    property bool subFocused: false
    property real fallbackWidth: 0
    property real fallbackHeight: 0
    readonly property real boundW: pm.width > 0 ? pm.width : (pm.fallbackWidth > 0 ? pm.fallbackWidth : 1280)
    readonly property real boundH: pm.height > 0 ? pm.height : (pm.fallbackHeight > 0 ? pm.fallbackHeight : 800)
    property real anchorX: 0
    property real anchorY: 0
    property real anchorAlignX: 0
    property real anchorAlignY: 0
    property real subRowY: 0
    readonly property real menuX: Math.max(8, Math.min(boundW - mainPanel.width - 8, anchorX + anchorAlignX * mainPanel.width))
    readonly property real menuY: Math.max(8, Math.min(boundH - mainPanel.height - 8, anchorY + anchorAlignY * mainPanel.height))
    readonly property real subX: (boundW - (menuX + mainPanel.width)) >= menuW - 4
        ? (menuX + mainPanel.width - 4)
        : Math.max(8, menuX - menuW + 4)
    readonly property real subY: Math.max(8, Math.min(boundH - subPanel.height - 8, subRowY - 6))
    readonly property bool shown: items.length > 0
    readonly property bool hoveredAny: mainHover.hovered || subHover.hovered
    readonly property int menuW: 236
    readonly property rect visualBounds: {
        if (!shown)
            return Qt.rect(0, 0, 0, 0);
        let x0 = menuX;
        let y0 = menuY;
        let x1 = menuX + mainPanel.width;
        let y1 = menuY + mainPanel.height;
        if (subItems.length > 0) {
            x0 = Math.min(x0, subX);
            y0 = Math.min(y0, subY);
            x1 = Math.max(x1, subX + subPanel.width);
            y1 = Math.max(y1, subY + subPanel.height);
        }
        return Qt.rect(
            Math.max(0, Math.floor(x0)),
            Math.max(0, Math.floor(y0)),
            Math.max(0, Math.ceil(x1 - x0)),
            Math.max(0, Math.ceil(y1 - y0))
        );
    }
    signal triggered(var item)
    signal closed()

    anchors.fill: parent
    visible: shown
    focus: shown && takeFocusOnPopup
    z: 80

    onShownChanged: {
        if (pm._hostSurface && pm.captureBackdrop) {
            if (shown)
                pm._hostSurface.activePopMenu = pm;
            else if (pm._hostSurface.activePopMenu === pm)
                pm._hostSurface.activePopMenu = null;
        }
        if (shown && takeFocusOnPopup)
            Qt.callLater(() => pm.forceActiveFocus());
    }

    Component.onDestruction: {
        if (pm._hostSurface && pm._hostSurface.activePopMenu === pm)
            pm._hostSurface.activePopMenu = null;
    }

    // Lift the menu onto the host FocusScope (or scene root) so it can extend
    // past the host popover without stealing focus outside DockOverlay's surface.
    function ensureRoot() {
        let r = pm.parent;
        let top = r;
        while (r) {
            if (r.isPopMenuRoot === true) {
                top = r;
                break;
            }
            top = r;
            r = r.parent;
        }
        if (top && top !== pm.parent)
            pm.parent = top;
        if (top && top.isPopMenuRoot === true)
            pm._hostSurface = top;
    }

    // Open at (x, y) in `source` coordinates.
    function popupAt(source, x, y, list) {
        ensureRoot();
        const p = source ? source.mapToItem(pm, x, y) : Qt.point(x, y);
        popup(p.x, p.y, list);
    }

    function popup(x, y, list) {
        popupAligned(x, y, 0, 0, list);
    }

    function popupAligned(x, y, alignX, alignY, list) {
        subItems = [];
        subParentIndex = -1;
        mainFocusIndex = -1;
        subFocusIndex = -1;
        subFocused = false;
        anchorX = x;
        anchorY = y;
        anchorAlignX = alignX;
        anchorAlignY = alignY;
        items = list || [];
        if (takeFocusOnPopup)
            Qt.callLater(() => pm.forceActiveFocus());
    }

    function updateItems(list) {
        items = list || [];
    }

    function close() {
        const wasShown = items.length > 0;
        if (pm._hostSurface && pm.activeFocus)
            pm._hostSurface.forceActiveFocus();
        items = [];
        subItems = [];
        subParentIndex = -1;
        mainFocusIndex = -1;
        subFocusIndex = -1;
        subFocused = false;
        if (wasShown)
            pm.closed();
    }

    function moveMainFocus(step) {
        mainFocusIndex = nextSelectable(items, mainFocusIndex, step);
        mainPanel.ensureVisible(mainFocusIndex);
    }

    function clearMainFocus() {
        mainFocusIndex = -1;
    }

    function triggerFocusedMain() {
        const it = (mainFocusIndex >= 0 && mainFocusIndex < items.length) ? items[mainFocusIndex] : null;
        if (!it || it.divider || it.header || it.disabled)
            return;
        if (it.keepOpen !== true)
            close();
        triggered(it);
    }

    function nextSelectable(list, from, step) {
        const len = list ? list.length : 0;
        if (len === 0)
            return -1;
        let idx = from;
        for (let t = 0; t < len; t++) {
            idx = idx < 0 ? (step > 0 ? 0 : len - 1) : (idx + step + len) % len;
            const it = list[idx];
            if (it && !it.divider && !it.header && !it.disabled)
                return idx;
        }
        return -1;
    }

    function openSub(index, rowItem) {
        const it = items[index];
        if (!it || !it.children || it.children.length === 0) {
            subCloser.restart();
            return;
        }
        subCloser.stop();
        if (subParentIndex === index)
            return;
        subParentIndex = index;
        subFocusIndex = -1;
        subItems = it.children;
        const p = rowItem ? rowItem.mapToItem(pm, 0, 0) : Qt.point(mainPanel.x, mainPanel.y + 8);
        subRowY = p.y;
    }

    Keys.onPressed: event => {
        if (!pm.shown)
            return;
        const k = event.key;
        if (k === Qt.Key_Escape) {
            if (pm.subItems.length > 0) {
                pm.subItems = [];
                pm.subParentIndex = -1;
                pm.subFocusIndex = -1;
                pm.subFocused = false;
            } else {
                pm.close();
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Down || k === Qt.Key_Up) {
            const step = k === Qt.Key_Down ? 1 : -1;
            if (pm.subFocused && pm.subItems.length > 0) {
                pm.subFocusIndex = pm.nextSelectable(pm.subItems, pm.subFocusIndex, step);
                subPanel.ensureVisible(pm.subFocusIndex);
            } else {
                pm.subItems = [];
                pm.subParentIndex = -1;
                pm.subFocusIndex = -1;
                pm.mainFocusIndex = pm.nextSelectable(pm.items, pm.mainFocusIndex, step);
                mainPanel.ensureVisible(pm.mainFocusIndex);
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Right) {
            if (!pm.subFocused && pm.mainFocusIndex >= 0) {
                const it = pm.items[pm.mainFocusIndex];
                if (it && it.children && it.children.length > 0) {
                    pm.openSub(pm.mainFocusIndex, mainPanel.rowItemAt(pm.mainFocusIndex));
                    pm.subFocused = true;
                    pm.subFocusIndex = pm.nextSelectable(pm.subItems, -1, 1);
                    subPanel.ensureVisible(pm.subFocusIndex);
                }
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Left) {
            if (pm.subFocused || pm.subItems.length > 0) {
                pm.subItems = [];
                pm.subParentIndex = -1;
                pm.subFocusIndex = -1;
                pm.subFocused = false;
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            const list = pm.subFocused ? pm.subItems : pm.items;
            const idx = pm.subFocused ? pm.subFocusIndex : pm.mainFocusIndex;
            const it = (idx >= 0 && idx < list.length) ? list[idx] : null;
            if (!it || it.divider || it.header || it.disabled) {
                event.accepted = true;
                return;
            }
            if (!pm.subFocused && it.children && it.children.length > 0) {
                pm.openSub(idx, mainPanel.rowItemAt(idx));
                pm.subFocused = true;
                pm.subFocusIndex = pm.nextSelectable(pm.subItems, -1, 1);
                subPanel.ensureVisible(pm.subFocusIndex);
            } else {
                if (it.keepOpen !== true)
                    pm.close();
                pm.triggered(it);
            }
            event.accepted = true;
        }
    }

    Timer {
        id: subCloser
        interval: 260
        onTriggered: {
            if (!subHover.hovered) {
                pm.subItems = [];
                pm.subParentIndex = -1;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: pm.captureBackdrop
        visible: pm.captureBackdrop
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => {
            pm.close();
            mouse.accepted = true;
        }
        onWheel: wheel => wheel.accepted = true
    }

    MenuPanel {
        id: mainPanel
        maxHeight: Math.max(120, pm.boundH - 16)
        x: pm.menuX
        y: pm.menuY
        model: pm.items
        activeIndex: pm.subFocused ? -1 : pm.mainFocusIndex
        subActiveIndex: pm.subParentIndex
        onRowHovered: (index, row) => {
            pm.mainFocusIndex = index;
            pm.subFocused = false;
            pm.openSub(index, row);
        }
        onRowTriggered: (index, row) => {
            const it = pm.items[index];
            if (it && it.children && it.children.length > 0) {
                pm.openSub(index, row);
                return;
            }
            if (!it || it.keepOpen !== true)
                pm.close();
            pm.triggered(it);
        }

        HoverHandler {
            id: mainHover
        }
    }

    MenuPanel {
        id: subPanel
        maxHeight: Math.max(120, pm.boundH - 16)
        visible: pm.subItems.length > 0
        x: pm.subX
        y: pm.subY
        model: pm.subItems
        activeIndex: pm.subFocused ? pm.subFocusIndex : -1
        subActiveIndex: -1
        onRowHovered: (index, row) => {
            subCloser.stop();
            pm.subFocusIndex = index;
            pm.subFocused = true;
        }
        onRowTriggered: (index, row) => {
            const it = pm.subItems[index];
            if (!it || it.keepOpen !== true)
                pm.close();
            pm.triggered(it);
        }

        HoverHandler {
            id: subHover
            onHoveredChanged: {
                if (hovered)
                    subCloser.stop();
            }
        }
    }

    component MenuPanel: Rectangle {
        id: panel
        property var model: []
        property int activeIndex: -1
        property int subActiveIndex: -1
        signal rowHovered(int index, Item row)
        signal rowTriggered(int index, Item row)
        property real maxHeight: 400

        function rowItemAt(idx) {
            return (idx >= 0 && idx < rowRep.count) ? rowRep.itemAt(idx) : null;
        }

        function ensureVisible(idx) {
            const it = rowItemAt(idx);
            if (!it)
                return;
            if (it.y < flick.contentY)
                flick.contentY = it.y;
            else if (it.y + it.height > flick.contentY + flick.height)
                flick.contentY = Math.max(0, it.y + it.height - flick.height);
        }

        width: 236
        height: Math.min(maxHeight, col.implicitHeight + 12)
        radius: 16
        color: Qt.rgba(Theme.popoverTop.r, Theme.popoverTop.g, Theme.popoverTop.b, 0.985)
        border.width: 1
        border.color: Theme.popoverBorder
        opacity: model.length > 0 ? 1 : 0
        scale: model.length > 0 ? 1 : 0.96
        transformOrigin: Item.TopLeft
        Behavior on opacity { NumberAnimation { duration: 110 } }
        Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }

        MouseArea {
            z: -2
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: mouse => mouse.accepted = true
        }

        Rectangle {
            z: -1
            anchors.fill: parent
            anchors.topMargin: 3
            anchors.leftMargin: -1
            anchors.rightMargin: -1
            anchors.bottomMargin: -5
            radius: parent.radius + 2
            color: Qt.rgba(0, 0, 0, Theme.glassLight ? 0.10 : 0.35)
        }

        Flickable {
            id: flick
            x: 6
            y: 6
            width: parent.width - 12
            height: parent.height - 12
            contentHeight: col.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height

            SmoothWheel { flick: flick }

            Column {
                id: col
                width: flick.width

                Repeater {
                    id: rowRep
                    model: panel.model
                    Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool divider: !!modelData.divider
                        readonly property bool header: !!modelData.header
                        readonly property bool hasChildren: !!(modelData.children && modelData.children.length > 0)
                        readonly property bool disabled: !!modelData.disabled
                        readonly property bool hasBadge: !divider && !header && !!(modelData.badge && String(modelData.badge) !== "")
                        readonly property bool hot: rowHover.hovered && !divider && !header && !disabled
                        readonly property bool lit: hot || panel.activeIndex === index || panel.subActiveIndex === index

                        width: col.width
                        height: divider ? 9 : (header ? 24 : 32)

                        Rectangle {
                            visible: row.divider
                            anchors.verticalCenter: parent.verticalCenter
                            x: 8
                            width: parent.width - 16
                            height: 1
                            color: Theme.hairline
                        }

                        Rectangle {
                            visible: !row.divider && !row.header
                            anchors.fill: parent
                            radius: 8
                            color: row.modelData.destructive ? Theme.dangerTint : Theme.cardHover
                            opacity: row.lit ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 90 } }
                        }

                        Image {
                            id: rowImg
                            visible: !row.divider && !row.header && !!row.modelData.iconSource
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            width: 16
                            height: 16
                            sourceSize: Qt.size(32, 32)
                            source: row.modelData.iconSource || ""
                            smooth: true
                            mipmap: true
                            asynchronous: false
                        }
                        Glyph {
                            visible: !row.divider && !row.header && !row.modelData.iconSource && !!row.modelData.icon
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            name: row.modelData.icon || ""
                            size: 15
                            color: row.modelData.destructive ? Theme.danger : (row.lit ? Theme.accent : Theme.textMuted)
                        }

                        Text {
                            visible: !row.divider
                            x: row.header ? 10 : 34
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - x - (row.hasChildren ? 26 : (badgePill.visible ? badgePill.width + 14 : 10))
                            elide: Text.ElideRight
                            text: row.modelData.label || ""
                            color: row.header ? Theme.textMuted
                                : (row.disabled ? Theme.textMuted : (row.modelData.destructive ? Theme.danger : Theme.text))
                            opacity: row.disabled ? 0.6 : 1
                            font.family: Theme.uiFont
                            font.pixelSize: row.header ? 11 : 13
                            font.weight: row.header ? Font.DemiBold : Font.Normal
                            font.hintingPreference: Font.PreferNoHinting
                            renderType: Text.QtRendering
                        }

                        Rectangle {
                            id: badgePill
                            visible: row.hasBadge && !row.hasChildren
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            height: 18
                            width: badgeTxt.implicitWidth + 10
                            radius: 5
                            color: row.modelData.destructive ? Theme.dangerTint : Theme.pillBg
                            border.width: 1
                            border.color: row.modelData.destructive ? Theme.dangerBorder : Theme.pillBorder
                            Text {
                                id: badgeTxt
                                anchors.centerIn: parent
                                text: row.modelData.badge || ""
                                color: row.modelData.destructive ? Theme.danger : Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 10
                                font.weight: Font.Medium
                                font.hintingPreference: Font.PreferNoHinting
                                renderType: Text.QtRendering
                            }
                        }

                        Glyph {
                            visible: row.hasChildren
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            name: "chevronRight"
                            size: 13
                            color: Theme.textMuted
                        }

                        HoverHandler {
                            id: rowHover
                            enabled: !row.divider && !row.header
                            cursorShape: row.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
                            onHoveredChanged: {
                                if (hovered)
                                    panel.rowHovered(row.index, row);
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !row.divider && !row.header && !row.disabled
                            acceptedButtons: Qt.LeftButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: panel.rowTriggered(row.index, row)
                        }
                    }
                }
            }
        }
    }
}
