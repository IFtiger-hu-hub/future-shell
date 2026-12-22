import QtQuick

// Flat-surface Dock context menu card hosted inside CellSplitPopup (menuHost).
// Menu background, border, liquid bridge, and elevation shadow are rendered
// seamlessly by the parent LiquidGooeySurface; this item provides rows & keys.
Item {
    id: card

    property var items: []
    property var renderItems: []
    property bool open: false
    property bool alive: false
    property real maxHeight: 520
    property int mainFocusIndex: -1
    property int subParentIndex: -1
    property bool subMenuShown: false
    property bool subFocused: false

    signal triggered(var item)
    signal requestClose()
    signal openSubRequested(int index, var subItems, real rowYInCard)
    signal closeSubRequested()
    signal subMoveRequested(int step)
    signal subTriggerRequested()
    signal subBackRequested()

    width: 236
    height: Math.max(44, Math.min(maxHeight, col.implicitHeight + 12))
    visible: alive && renderItems.length > 0
    focus: open

    onItemsChanged: {
        if (items && items.length > 0)
            renderItems = items;
    }

    onOpenChanged: {
        if (open) {
            if (items && items.length > 0)
                renderItems = items;
            mainFocusIndex = -1;
            subParentIndex = -1;
            subFocused = false;
            Qt.callLater(() => card.forceActiveFocus());
        } else {
            mainFocusIndex = -1;
            subParentIndex = -1;
            subFocused = false;
        }
    }

    onAliveChanged: {
        if (!alive) {
            renderItems = [];
            mainFocusIndex = -1;
            subParentIndex = -1;
            subFocused = false;
        }
    }

    Component.onCompleted: {
        if (items && items.length > 0)
            renderItems = items;
        if (open)
            Qt.callLater(() => card.forceActiveFocus());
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

    function triggerSubFor(idx, row) {
        const list = card.renderItems;
        if (idx < 0 || idx >= list.length)
            return;
        const it = list[idx];
        if (!it || !it.children || it.children.length === 0) {
            card.closeSubRequested();
            return;
        }
        card.subParentIndex = idx;
        const p = row ? row.mapToItem(card, 0, 0) : Qt.point(0, 8);
        card.openSubRequested(idx, it.children, p.y);
    }

    Keys.onPressed: event => {
        if (!card.open)
            return;
        const k = event.key;
        if (k === Qt.Key_Escape) {
            if (card.subMenuShown) {
                card.subFocused = false;
                card.subParentIndex = -1;
                card.subBackRequested();
            } else {
                card.requestClose();
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Down || k === Qt.Key_Up) {
            const step = k === Qt.Key_Down ? 1 : -1;
            if (card.subFocused && card.subMenuShown) {
                card.subMoveRequested(step);
            } else {
                card.subParentIndex = -1;
                card.closeSubRequested();
                card.mainFocusIndex = card.nextSelectable(card.renderItems, card.mainFocusIndex, step);
                card.ensureVisible(card.mainFocusIndex);
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Right) {
            if (!card.subFocused && card.mainFocusIndex >= 0) {
                const it = card.renderItems[card.mainFocusIndex];
                if (it && it.children && it.children.length > 0) {
                    card.triggerSubFor(card.mainFocusIndex, card.rowItemAt(card.mainFocusIndex));
                    card.subFocused = true;
                    card.subMoveRequested(1);
                }
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Left) {
            if (card.subFocused || card.subMenuShown) {
                card.subFocused = false;
                card.subParentIndex = -1;
                card.subBackRequested();
            }
            event.accepted = true;
            return;
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (card.subFocused && card.subMenuShown) {
                card.subTriggerRequested();
                event.accepted = true;
                return;
            }
            const idx = card.mainFocusIndex;
            const it = (idx >= 0 && idx < card.renderItems.length) ? card.renderItems[idx] : null;
            if (!it || it.divider || it.header || it.disabled) {
                event.accepted = true;
                return;
            }
            if (it.children && it.children.length > 0) {
                card.triggerSubFor(idx, card.rowItemAt(idx));
                card.subFocused = true;
                card.subMoveRequested(1);
            } else {
                card.triggered(it);
                if (it.keepOpen !== true)
                    card.requestClose();
            }
            event.accepted = true;
        }
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => mouse.accepted = true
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
                model: card.renderItems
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
                    readonly property bool lit: hot
                        || (!card.subFocused && card.mainFocusIndex === index)
                        || card.subParentIndex === index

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
                        mipmap: false
                        asynchronous: true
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
                        enabled: card.open && !row.divider && !row.header
                        cursorShape: row.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onHoveredChanged: {
                            if (hovered) {
                                card.mainFocusIndex = row.index;
                                card.subFocused = false;
                                card.triggerSubFor(row.index, row);
                            }
                        }
                    }
                    TapHandler {
                        enabled: card.open && !row.divider && !row.header && !row.disabled
                        onTapped: {
                            const it = row.modelData;
                            if (it && it.children && it.children.length > 0) {
                                card.triggerSubFor(row.index, row);
                                return;
                            }
                            card.triggered(it);
                            if (!it || it.keepOpen !== true)
                                card.requestClose();
                        }
                    }
                }
            }
        }
    }
}
