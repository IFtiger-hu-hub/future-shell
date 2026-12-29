import QtQuick
import QtQuick.Effects
import "../tray/theme"
import "../tray/components"
import "../dock" as DockMod

// Individual draggable Material 3 Expressive Desktop Widget container.
Item {
    id: card

    required property var instanceData
    required property string screenName
    required property real canvasWidth
    required property real canvasHeight

    signal dragStarted()
    signal dragFinished()

    readonly property string instanceId: instanceData ? String(instanceData.instanceId || "") : ""
    readonly property string widgetId: instanceData ? String(instanceData.widgetId || "") : ""
    readonly property int cols: instanceData ? (Number(instanceData.cols) || 2) : 2
    readonly property int rows: instanceData ? (Number(instanceData.rows) || 2) : 2

    property bool dragging: false
    property bool resizing: false
    property real dragX: 48
    property real dragY: 48
    property real liveScale: DesktopWidgetManager.instanceScale(instanceData)

    readonly property real baseW: DesktopWidgetManager.pixelWidth(cols)
    readonly property real baseH: DesktopWidgetManager.pixelHeight(rows)
    readonly property real effectiveScale: DesktopWidgetManager.effectiveScaleFor(
        instanceData,
        canvasWidth,
        canvasHeight,
        resizing ? liveScale : -1
    )
    readonly property int childRadius: (widgetLoader.item && ("cardRadius" in widgetLoader.item)) ? Number(widgetLoader.item.cardRadius) : 28

    // Viewport-clamped & scale-adapted rest position: guarantees the card NEVER overflows off-screen
    readonly property var clampedRestPos: {
        DesktopWidgetManager.globalScale;
        ThemeState.uiScale;
        ThemeState.barHideMode;
        ThemeState.barEdge;
        ThemeState.screenEdges;
        ThemeState.displayProfiles;
        DockMod.Config.hideMode;
        DockMod.Config.screenHideModes;
        DockMod.Config.position;
        DockMod.Config.screenPositions;
        DockMod.Config.iconSize;
        DockMod.Config.screenIconSizes;
        return DesktopWidgetManager.resolvePosition(instanceData, canvasWidth, canvasHeight, width, height);
    }

    Component.onDestruction: {
        if (dragging || resizing)
            dragFinished();
    }

    onInstanceDataChanged: {
        if (!resizing && instanceData)
            liveScale = DesktopWidgetManager.instanceScale(instanceData);
        if (!dragging && !resizing && instanceData) {
            dragX = clampedRestPos.x;
            dragY = clampedRestPos.y;
        }
    }

    x: (dragging || resizing) ? dragX : clampedRestPos.x
    y: (dragging || resizing) ? dragY : clampedRestPos.y
    width: Math.round(baseW * effectiveScale)
    height: Math.round(baseH * effectiveScale)
    z: (dragging || resizing) ? 100 : (cardHover.hovered ? 10 : 1)

    scale: dragging ? 1.03 : 1.0
    Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    HoverHandler { id: cardHover }

    // Subtle elevation shadow so light tonal widgets stand out cleanly against light wallpapers
    RectangularShadow {
        anchors.fill: parent
        radius: Math.round(card.childRadius * card.effectiveScale)
        blur: (card.dragging || card.resizing) ? 32 : 20
        spread: -4
        offset: Qt.vector2d(0, (card.dragging || card.resizing) ? 10 : 5)
        color: ThemeState.shadowColor
        z: 0
    }

    // Widget body loader (vector-scaled cleanly from baseW x baseH)
    Loader {
        id: widgetLoader
        x: 0
        y: 0
        width: card.baseW
        height: card.baseH
        transformOrigin: Item.TopLeft
        scale: card.effectiveScale
        z: 1
        source: card.widgetId !== "" ? DesktopWidgetManager.sourceFor(card.widgetId) : ""
        onLoaded: {
            if (item) {
                if ("widgetCols" in item) item.widgetCols = Qt.binding(() => card.cols);
                if ("widgetRows" in item) item.widgetRows = Qt.binding(() => card.rows);
                if ("previewMode" in item) item.previewMode = false;
            }
        }
        onStatusChanged: {
            if (status === Loader.Error)
                console.warn("future-shell: desktop widget failed:", card.widgetId, source);
        }
    }

    // Subtle edit-mode dashed outline
    Rectangle {
        visible: DesktopWidgetManager.editMode || card.dragging || card.resizing
        anchors.fill: parent
        anchors.margins: -4
        radius: Math.round((card.childRadius + 2) * card.effectiveScale)
        color: "transparent"
        border.width: 2
        border.color: ThemeState.m3primary
        opacity: (card.dragging || card.resizing) ? 0.95 : 0.68
        z: 15
    }

    // Live scale indicator badge while resizing
    Rectangle {
        visible: card.resizing
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 8
        width: scaleBadgeTxt.implicitWidth + 16
        height: 24
        radius: 12
        color: ThemeState.m3primary
        z: 25

        Text {
            id: scaleBadgeTxt
            anchors.centerIn: parent
            text: Math.round(card.effectiveScale * 100) + "%"
            font.family: ThemeState.uiFont
            font.features: ({ "tnum": 1 })
            font.pixelSize: 11
            font.weight: Font.Bold
            color: ThemeState.m3onPrimary
        }
    }

    // Bottom-right drag-to-resize handle (double-click resets to 1.0x)
    Rectangle {
        visible: cardHover.hovered || DesktopWidgetManager.editMode || card.resizing
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: -6
        anchors.bottomMargin: -6
        width: 26
        height: 26
        radius: 13
        color: card.resizing ? ThemeState.m3primary : ThemeState.m3tertiaryContainer
        z: 22

        Md3Icon {
            anchors.centerIn: parent
            name: "open_in_full"
            size: 14
            rotation: 90
            color: card.resizing ? ThemeState.m3onPrimary : ThemeState.m3onTertiaryContainer
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.SizeFDiagCursor
            property real startMx: 0
            property real startMy: 0
            property real origScale: 1.0
            property real origX: 0
            property real origY: 0

            onDoubleClicked: {
                if (card.resizing) {
                    card.resizing = false;
                    card.dragFinished();
                }
                card.liveScale = 1.0;
                DesktopWidgetManager.setInstanceScale(card.instanceId, 1.0);
            }
            onPressed: mouse => {
                const pt = mapToItem(card.parent, mouse.x, mouse.y);
                startMx = pt.x;
                startMy = pt.y;
                origX = card.x;
                origY = card.y;
                card.dragX = origX;
                card.dragY = origY;
                origScale = DesktopWidgetManager.instanceScale(card.instanceData);
                card.liveScale = origScale;
                card.resizing = true;
                card.dragStarted();
            }
            onPositionChanged: mouse => {
                if (!card.resizing)
                    return;
                const pt = mapToItem(card.parent, mouse.x, mouse.y);
                const dx = pt.x - startMx;
                const dy = pt.y - startMy;
                const denom = Math.max(80, Math.hypot(card.baseW, card.baseH) * DesktopWidgetManager.globalScale);
                const proj = (dx * card.baseW + dy * card.baseH) / Math.max(1, Math.hypot(card.baseW, card.baseH));
                const maxLocal = DesktopWidgetManager.maxEffectiveScaleFor(card.cols, card.rows, card.canvasWidth, card.canvasHeight, card.screenName)
                    / Math.max(0.5, DesktopWidgetManager.globalScale);
                const next = Math.max(0.75, Math.min(2.20, maxLocal, origScale + proj / denom));
                card.liveScale = next;
                // Auto-shift card left/up if growing near the right/bottom screen edge so it never overflows
                const eff = DesktopWidgetManager.effectiveScaleFor(card.instanceData, card.canvasWidth, card.canvasHeight, next);
                const newW = Math.round(card.baseW * eff);
                const newH = Math.round(card.baseH * eff);
                const b = DesktopWidgetManager.safeBoundsFor(card.screenName, card.canvasWidth, card.canvasHeight, newW, newH);
                card.dragX = Math.max(b.minX, Math.min(b.maxX, origX));
                card.dragY = Math.max(b.minY, Math.min(b.maxY, origY));
            }
            onReleased: {
                if (!card.resizing)
                    return;
                const targetScale = card.liveScale;
                const tx = card.dragX;
                const ty = card.dragY;
                card.resizing = false;
                card.dragFinished();
                DesktopWidgetManager.setInstanceScale(card.instanceId, targetScale, tx, ty);
            }
            onCanceled: {
                if (!card.resizing)
                    return;
                card.resizing = false;
                card.liveScale = DesktopWidgetManager.instanceScale(card.instanceData);
                card.dragFinished();
            }
        }
    }

    // Drag overlay when in editMode (above widgetLoader z:1 and edit border z:15, below hover pills z:20)
    MouseArea {
        id: editDragArea
        anchors.fill: parent
        z: 18
        enabled: DesktopWidgetManager.editMode
        cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        property real startMx: 0
        property real startMy: 0
        property real origX: 0
        property real origY: 0

        onPressed: mouse => {
            if (mouse.button === Qt.RightButton) {
                card.openContextMenu(mouse.x, mouse.y);
                return;
            }
            const pt = mapToItem(card.parent, mouse.x, mouse.y);
            startMx = pt.x;
            startMy = pt.y;
            origX = card.x;
            origY = card.y;
            card.dragX = origX;
            card.dragY = origY;
            card.dragging = true;
            card.dragStarted();
        }
        onPositionChanged: mouse => {
            if (!card.dragging)
                return;
            const pt = mapToItem(card.parent, mouse.x, mouse.y);
            const b = DesktopWidgetManager.safeBoundsFor(card.screenName, card.canvasWidth, card.canvasHeight, card.width, card.height);
            card.dragX = Math.max(b.minX, Math.min(b.maxX, origX + (pt.x - startMx)));
            card.dragY = Math.max(b.minY, Math.min(b.maxY, origY + (pt.y - startMy)));
        }
        onReleased: {
            if (!card.dragging)
                return;
            const tx = card.dragX;
            const ty = card.dragY;
            card.dragging = false;
            card.dragFinished();
            DesktopWidgetManager.moveInstance(card.instanceId, tx, ty);
        }
        onCanceled: {
            if (!card.dragging)
                return;
            card.dragging = false;
            card.dragFinished();
        }
    }

    // Hover action pill (top-right): drag handle + edit/store + remove
    Row {
        visible: cardHover.hovered || DesktopWidgetManager.editMode || card.dragging
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: -8
        anchors.rightMargin: -6
        spacing: 4
        z: 20

        // Quick drag pill (allows dragging even without entering global edit mode)
        Rectangle {
            width: 24
            height: 24
            radius: 12
            color: ThemeState.m3secondaryContainer

            Md3Icon {
                anchors.centerIn: parent
                name: "drag_indicator"
                size: 14
                color: ThemeState.m3onSecondaryContainer
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: card.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                property real startMx: 0
                property real startMy: 0
                property real origX: 0
                property real origY: 0

                onPressed: mouse => {
                    const pt = mapToItem(card.parent, mouse.x, mouse.y);
                    startMx = pt.x;
                    startMy = pt.y;
                    origX = card.x;
                    origY = card.y;
                    card.dragX = origX;
                    card.dragY = origY;
                    card.dragging = true;
                    card.dragStarted();
                }
                onPositionChanged: mouse => {
                    if (!card.dragging)
                        return;
                    const pt = mapToItem(card.parent, mouse.x, mouse.y);
                    const b = DesktopWidgetManager.safeBoundsFor(card.screenName, card.canvasWidth, card.canvasHeight, card.width, card.height);
                    card.dragX = Math.max(b.minX, Math.min(b.maxX, origX + (pt.x - startMx)));
                    card.dragY = Math.max(b.minY, Math.min(b.maxY, origY + (pt.y - startMy)));
                }
                onReleased: {
                    if (!card.dragging)
                        return;
                    const tx = card.dragX;
                    const ty = card.dragY;
                    card.dragging = false;
                    card.dragFinished();
                    DesktopWidgetManager.moveInstance(card.instanceId, tx, ty);
                }
                onCanceled: {
                    if (!card.dragging)
                        return;
                    card.dragging = false;
                    card.dragFinished();
                }
            }
        }

        // Open Widget Store pill
        Rectangle {
            width: 24
            height: 24
            radius: 12
            color: ThemeState.m3primaryContainer

            Md3Icon {
                anchors.centerIn: parent
                name: "widgets"
                size: 13
                fill: 1.0
                color: ThemeState.m3onPrimaryContainer
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: ThemeState.openBarPopup("widgetstore", card.screenName)
            }
        }

        // Remove widget pill
        Rectangle {
            width: 24
            height: 24
            radius: 12
            color: ThemeState.m3errorContainer

            Md3Icon {
                anchors.centerIn: parent
                name: "close"
                size: 14
                weight: 600
                color: ThemeState.m3onErrorContainer
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: DesktopWidgetManager.removeInstance(card.instanceId)
            }
        }
    }

    function openContextMenu(lx, ly) {
        const pt = mapToItem(null, lx, ly);
        ThemeState.openTrayActionMenu("桌面小组件", [
            { id: "open-widgetstore", label: "打开小组件商店...", icon: "widgets" },
            { id: "toggle-widget-edit", label: DesktopWidgetManager.editMode ? "退出布局编辑" : "编辑桌面布局", icon: "open_with", checked: DesktopWidgetManager.editMode }
        ], pt.x, pt.y, card.screenName, null);
    }
}
