import QtQuick
import QtQuick.Layouts
import Quickshell
import "../tray/theme"
import "../tray/components"
import "../dock" as DockMod
import "../shared"

// Material 3 Expressive Widget Store Popup
// Supports live visual previews of all 19 desktop widgets across 6 categories,
// one-click add/remove to desktop canvas, edit-mode toggle, and Dock inline widgets management.
Item {
    id: storeRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    property string activeTab: "desktop"      // "desktop" | "dock"
    property string activeCategory: "all"
    property string selectedScreen: ""
    readonly property string targetScreen: {
        const names = ThemeState.screenNames || [];
        if (selectedScreen !== "" && names.indexOf(selectedScreen) >= 0)
            return selectedScreen;
        if (screenName !== "" && names.indexOf(screenName) >= 0)
            return screenName;
        return ThemeState.effectivePrimary || screenName || "";
    }

    readonly property bool horizontalBar: ThemeState.edgeFor(storeRoot.screenName) === "top" || ThemeState.edgeFor(storeRoot.screenName) === "bottom"
    readonly property real preferredWidth: Math.min(
        Math.max(540, (storeRoot.screen ? storeRoot.screen.width : 1280) - ThemeState.sc(100)),
        ThemeState.sc(740)
    )
    readonly property real preferredHeight: Math.min(
        Math.max(460, (storeRoot.screen ? storeRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 110 : 64)),
        ThemeState.sc(660)
    )
    readonly property int preferredCornerRadius: ThemeState.sc(32)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    property bool _monitorRetained: false
    onIsOpenChanged: {
        if (isOpen) {
            if (selectedScreen === "" || (ThemeState.screenNames || []).indexOf(selectedScreen) < 0)
                selectedScreen = screenName || ThemeState.effectivePrimary || "";
        }
        if (isOpen && !_monitorRetained) {
            _monitorRetained = true;
            SystemMonitorService.retain();
        } else if (!isOpen && _monitorRetained) {
            _monitorRetained = false;
            SystemMonitorService.release();
        }
    }
    Component.onDestruction: {
        if (_monitorRetained) {
            _monitorRetained = false;
            SystemMonitorService.release();
        }
    }

    readonly property var filteredCatalog: {
        const list = DesktopWidgetManager.catalog || [];
        if (activeCategory === "all")
            return list;
        return list.filter(it => it.category === activeCategory);
    }

    onActiveCategoryChanged: {
        if (catalogGrid)
            catalogGrid.positionViewAtBeginning();
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: ThemeState.sc(14)
        spacing: ThemeState.sc(10)

        // 1. Expressive Header Card
        Rectangle {
            Layout.fillWidth: true
            height: ThemeState.sc(62)
            radius: ThemeState.sc(22)
            color: ThemeState.tileBg

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: ThemeState.sc(12)
                anchors.rightMargin: ThemeState.sc(12)
                spacing: ThemeState.sc(10)

                Item {
                    width: ThemeState.sc(40)
                    height: ThemeState.sc(40)

                    M3ExpressiveShape {
                        anchors.fill: parent
                        shapeKind: "scallop8"
                        lobeDepth: 0.085
                        fillColor: ThemeState.m3primaryContainer
                    }

                    Md3Icon {
                        anchors.centerIn: parent
                        name: "widgets"
                        size: ThemeState.sc(20)
                        fill: 1.0
                        color: ThemeState.m3onPrimaryContainer
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: -ThemeState.sc(1)

                    Text {
                        text: "桌面小组件商店"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(16)
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    Text {
                        text: "目标桌面：" + (storeRoot.targetScreen || "主屏") + " · 位于窗口底层壁纸上"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(10.5)
                        font.weight: Font.Medium
                        color: ThemeState.m3onSurfaceVariant
                    }
                }

                // Show Desktop button (immediately reveal desktop widgets underneath windows)
                Rectangle {
                    height: ThemeState.sc(34)
                    implicitWidth: showDeskRow.implicitWidth + ThemeState.sc(20)
                    radius: height / 2
                    color: ThemeState.m3tertiaryContainer

                    RowLayout {
                        id: showDeskRow
                        anchors.centerIn: parent
                        spacing: ThemeState.sc(5)
                        Md3Icon {
                            name: "desktop_windows"
                            size: ThemeState.sc(15)
                            color: ThemeState.m3onTertiaryContainer
                        }
                        Text {
                            text: "看桌面"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(11)
                            font.weight: Font.Bold
                            color: ThemeState.m3onTertiaryContainer
                        }
                    }

                    Md3StateLayer {
                        radius: height / 2
                        stateColor: ThemeState.m3onTertiaryContainer
                        onClicked: {
                            ThemeState.closePopups();
                            Quickshell.execDetached(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.showDesktop", "true"]);
                        }
                    }
                }

                // Toggle Desktop Edit Layout mode
                Rectangle {
                    height: ThemeState.sc(34)
                    implicitWidth: editBtnRow.implicitWidth + ThemeState.sc(22)
                    radius: height / 2
                    color: DesktopWidgetManager.editMode ? ThemeState.m3primary : ThemeState.m3secondaryContainer

                    RowLayout {
                        id: editBtnRow
                        anchors.centerIn: parent
                        spacing: ThemeState.sc(5)
                        Md3Icon {
                            name: "open_with"
                            size: ThemeState.sc(15)
                            color: DesktopWidgetManager.editMode ? ThemeState.m3onPrimary : ThemeState.m3onSecondaryContainer
                        }
                        Text {
                            text: DesktopWidgetManager.editMode ? "退出编辑" : "拖动布局"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(11)
                            font.weight: Font.Bold
                            color: DesktopWidgetManager.editMode ? ThemeState.m3onPrimary : ThemeState.m3onSecondaryContainer
                        }
                    }

                    Md3StateLayer {
                        radius: height / 2
                        stateColor: DesktopWidgetManager.editMode ? ThemeState.m3onPrimary : ThemeState.m3onSecondaryContainer
                        onClicked: {
                            DesktopWidgetManager.editMode = !DesktopWidgetManager.editMode;
                            if (DesktopWidgetManager.editMode) {
                                ThemeState.closePopups();
                                Quickshell.execDetached(["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.showDesktop", "true"]);
                            }
                        }
                    }
                }

                // Reset default desktop layout
                Rectangle {
                    height: ThemeState.sc(34)
                    implicitWidth: ThemeState.sc(34)
                    radius: height / 2
                    color: ThemeState.wellInCardBg

                    Md3Icon {
                        anchors.centerIn: parent
                        name: "restart_alt"
                        size: ThemeState.sc(18)
                        color: ThemeState.m3onSurface
                    }

                    Md3StateLayer {
                        radius: height / 2
                        stateColor: ThemeState.m3onSurface
                        onClicked: {
                            DesktopWidgetManager.resetDefaultLayout(storeRoot.targetScreen);
                            DockMod.Config.toast("已重置 " + storeRoot.targetScreen + " 的默认小组件布局");
                        }
                    }
                }

                // Close button
                Rectangle {
                    height: ThemeState.sc(34)
                    implicitWidth: ThemeState.sc(34)
                    radius: height / 2
                    color: ThemeState.wellInCardBg

                    Md3Icon {
                        anchors.centerIn: parent
                        name: "close"
                        size: ThemeState.sc(18)
                        color: ThemeState.m3onSurface
                    }

                    Md3StateLayer {
                        radius: height / 2
                        stateColor: ThemeState.m3onSurface
                        onClicked: ThemeState.closePopups()
                    }
                }
            }
        }

        // 1b. Multi-monitor Target Screen & Global Scale Bar
        Rectangle {
            visible: storeRoot.activeTab === "desktop"
            Layout.fillWidth: true
            height: ThemeState.sc(40)
            radius: ThemeState.sc(20)
            color: ThemeState.tileBg

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: ThemeState.sc(12)
                anchors.rightMargin: ThemeState.sc(10)
                spacing: ThemeState.sc(8)

                Row {
                    visible: (ThemeState.screenNames || []).length > 1
                    spacing: ThemeState.sc(6)

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: ThemeState.sc(4)
                        Md3Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "monitor"
                            size: ThemeState.sc(15)
                            fill: 1.0
                            color: ThemeState.m3primary
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "屏幕"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(11)
                            font.weight: Font.Bold
                            color: ThemeState.m3onSurface
                        }
                    }

                    Repeater {
                        model: ThemeState.screenNames || []
                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool sel: storeRoot.targetScreen === modelData
                            readonly property int screenCount: {
                                DesktopWidgetManager.instances;
                                return DesktopWidgetManager.instancesForScreen(modelData).length;
                            }
                            height: ThemeState.sc(28)
                            width: scrChipTxt.implicitWidth + ThemeState.sc(18)
                            radius: height / 2
                            color: sel ? ThemeState.m3primary : ThemeState.wellInCardBg

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Text {
                                id: scrChipTxt
                                anchors.centerIn: parent
                                text: ThemeState.displayLabelFor(modelData) + (screenCount > 0 ? (" · " + screenCount) : "")
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(11)
                                font.weight: sel ? Font.Bold : Font.Medium
                                color: sel ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                            }

                            Md3StateLayer {
                                radius: height / 2
                                stateColor: sel ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                onClicked: storeRoot.selectedScreen = modelData
                            }
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // One-click Tactile Bento showcase board layout button when browsing Bento tab
                Rectangle {
                    visible: storeRoot.activeCategory === "bento"
                    height: ThemeState.sc(28)
                    implicitWidth: bentoBoardRow.implicitWidth + ThemeState.sc(16)
                    radius: height / 2
                    color: ThemeState.isLight ? "#111315" : "#F4F5F7"

                    Row {
                        id: bentoBoardRow
                        anchors.centerIn: parent
                        spacing: ThemeState.sc(4)

                        Md3Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "dashboard_customize"
                            size: ThemeState.sc(13)
                            color: ThemeState.isLight ? "#FFFFFF" : "#111315"
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "一键铺设 Bento 看板"
                            font.family: ThemeState.uiFont
                            font.pixelSize: ThemeState.sf(10.5)
                            font.weight: Font.Bold
                            color: ThemeState.isLight ? "#FFFFFF" : "#111315"
                        }
                    }

                    Md3StateLayer {
                        radius: height / 2
                        stateColor: ThemeState.isLight ? "#FFFFFF" : "#111315"
                        onClicked: {
                            DesktopWidgetManager.applyBentoShowcaseLayout(storeRoot.targetScreen);
                            DockMod.Config.toast("已在 " + (storeRoot.targetScreen || "桌面") + " 铺设 9 张微拟物 Bento 看板");
                        }
                    }
                }

                // Global desktop widget size preset selector
                Row {
                    spacing: ThemeState.sc(5)

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "全局尺寸"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurfaceVariant
                    }

                    Repeater {
                        model: [
                            { label: "标准", val: 1.0 },
                            { label: "大",   val: 1.2 },
                            { label: "超大", val: 1.45 }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool sel: Math.abs(DesktopWidgetManager.globalScale - modelData.val) < 0.06
                            height: ThemeState.sc(26)
                            width: scChipTxt.implicitWidth + ThemeState.sc(16)
                            radius: height / 2
                            color: sel ? ThemeState.m3secondaryContainer : ThemeState.wellInCardBg

                            Text {
                                id: scChipTxt
                                anchors.centerIn: parent
                                text: modelData.label
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(10.5)
                                font.weight: sel ? Font.Bold : Font.Medium
                                color: sel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                            }

                            Md3StateLayer {
                                radius: height / 2
                                stateColor: sel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                onClicked: DesktopWidgetManager.setGlobalScale(modelData.val)
                            }
                        }
                    }
                }
            }
        }

        // 2. Top-level Scope Switcher (Desktop Widgets vs Dock Inline Widgets) + Category Pills
        RowLayout {
            Layout.fillWidth: true
            spacing: ThemeState.sc(8)

            Md3SegPill {
                Layout.preferredWidth: ThemeState.sc(210)
                leftLabel: "桌面小组件 (" + DesktopWidgetManager.catalog.length + ")"
                rightLabel: "程序坞 (" + DockMod.Widgets.orderedAvailable.length + ")"
                isRight: storeRoot.activeTab === "dock"
                onPicked: right => storeRoot.activeTab = right ? "dock" : "desktop"
            }

            // Category chips (only for desktop tab)
            Flickable {
                visible: storeRoot.activeTab === "desktop"
                Layout.fillWidth: true
                height: ThemeState.sc(34)
                contentWidth: catRow.implicitWidth
                contentHeight: height
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: catRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: ThemeState.sc(6)

                    Repeater {
                        model: DesktopWidgetManager.categories
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool selected: storeRoot.activeCategory === modelData.key
                            height: ThemeState.sc(32)
                            width: chipRow.implicitWidth + ThemeState.sc(20)
                            radius: height / 2
                            color: selected ? ThemeState.m3primary : ThemeState.tileBg

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Row {
                                id: chipRow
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
                                    text: modelData.label
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11)
                                    font.weight: selected ? Font.Bold : Font.Medium
                                    color: selected ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                }
                            }

                            Md3StateLayer {
                                radius: height / 2
                                stateColor: selected ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                onClicked: storeRoot.activeCategory = modelData.key
                            }
                        }
                    }
                }
            }

            Item {
                visible: storeRoot.activeTab === "dock"
                Layout.fillWidth: true
            }
        }

        // 3a. Desktop Widgets Virtualized Catalog Grid (only visible viewport cards stay instantiated)
        GridView {
            id: catalogGrid
            visible: storeRoot.activeTab === "desktop"
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 0

            readonly property real colGap: ThemeState.sc(10)
            readonly property real rowGap: ThemeState.sc(10)
            readonly property int cols: Math.max(2, Math.floor((width + colGap) / ThemeState.sc(285)))
            readonly property real cardWidth: Math.max(120, Math.floor((width - colGap * (cols - 1)) / cols))
            readonly property real cardHeight: ThemeState.sc(244)

            cellWidth: Math.max(120, Math.floor(width / cols))
            cellHeight: cardHeight + rowGap
            model: storeRoot.activeTab === "desktop" ? storeRoot.filteredCatalog : []

            footer: Item {
                width: catalogGrid.width
                height: ThemeState.sc(4)
            }

            delegate: Item {
                id: cardCell
                required property var modelData
                required property int index

                readonly property int colIdx: index % catalogGrid.cols
                width: catalogGrid.cellWidth
                height: catalogGrid.cellHeight

                Rectangle {
                    id: storeCard
                    readonly property var modelData: cardCell.modelData
                    readonly property int placedCount: {
                        DesktopWidgetManager.instances;
                        return DesktopWidgetManager.countOfOnScreen(modelData.id, storeRoot.targetScreen);
                    }
                    readonly property real rawW: DesktopWidgetManager.pixelWidth(modelData.cols)
                    readonly property real rawH: DesktopWidgetManager.pixelHeight(modelData.rows)
                    readonly property real previewBoxW: width - ThemeState.sc(24)
                    readonly property real previewBoxH: ThemeState.sc(146)
                    readonly property real previewScale: Math.min(
                        (previewBoxW - ThemeState.sc(16)) / Math.max(1, rawW),
                        (previewBoxH - ThemeState.sc(16)) / Math.max(1, rawH),
                        0.78
                    )

                    x: cardCell.colIdx * (catalogGrid.cardWidth + catalogGrid.colGap - catalogGrid.cellWidth)
                    y: 0
                    width: catalogGrid.cardWidth
                    height: catalogGrid.cardHeight
                    radius: ThemeState.sc(24)
                    color: ThemeState.tileBg

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: ThemeState.sc(12)
                        spacing: ThemeState.sc(8)

                        // Live scaled widget preview stage
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: storeCard.previewBoxH
                            radius: ThemeState.sc(18)
                            color: ThemeState.m3surfaceContainer
                            clip: true

                            Item {
                                anchors.centerIn: parent
                                width: storeCard.rawW * storeCard.previewScale
                                height: storeCard.rawH * storeCard.previewScale

                                Loader {
                                    id: previewLoader
                                    width: storeCard.rawW
                                    height: storeCard.rawH
                                    transformOrigin: Item.TopLeft
                                    scale: storeCard.previewScale
                                    active: storeRoot.activeTab === "desktop"
                                    asynchronous: true
                                    function _syncSource() {
                                        if (!active || !storeCard.modelData)
                                            return;
                                        setSource(DesktopWidgetManager.sourceFor(storeCard.modelData.id), {
                                            widgetCols: storeCard.modelData.cols,
                                            widgetRows: storeCard.modelData.rows,
                                            previewMode: true
                                        });
                                    }
                                    Component.onCompleted: _syncSource()
                                    onActiveChanged: _syncSource()
                                    Connections {
                                        target: storeCard
                                        function onModelDataChanged() { previewLoader._syncSource(); }
                                    }
                                }
                            }

                            // Style badge top-left for Tactile Bento widgets
                            Rectangle {
                                visible: storeCard.modelData.category === "bento"
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.margins: ThemeState.sc(8)
                                width: bentoTagTxt.implicitWidth + ThemeState.sc(12)
                                height: ThemeState.sc(20)
                                radius: height / 2
                                color: ThemeState.isLight ? "#111315" : "#F4F5F7"

                                Text {
                                    id: bentoTagTxt
                                    anchors.centerIn: parent
                                    text: "Bento"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(9.5)
                                    font.weight: Font.Bold
                                    color: ThemeState.isLight ? "#FFFFFF" : "#111315"
                                }
                            }

                            // Grid size badge top-right
                            Rectangle {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: ThemeState.sc(8)
                                width: szTxt.implicitWidth + ThemeState.sc(12)
                                height: ThemeState.sc(20)
                                radius: height / 2
                                color: ThemeState.m3secondaryContainer

                                Text {
                                    id: szTxt
                                    anchors.centerIn: parent
                                    text: storeCard.modelData.cols + "×" + storeCard.modelData.rows
                                    font.family: ThemeState.uiFont
                                    font.features: ({ "tnum": 1 })
                                    font.pixelSize: ThemeState.sf(10)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSecondaryContainer
                                }
                            }
                        }

                        // Meta + Action button row
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: ThemeState.sc(8)

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: storeCard.modelData.title
                                    elide: Text.ElideRight
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(13.5)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSurface
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: storeCard.modelData.desc
                                    elide: Text.ElideRight
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(10.5)
                                    font.weight: Font.Medium
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }

                            // Remove one button when placedCount > 0
                            Rectangle {
                                visible: storeCard.placedCount > 0
                                width: ThemeState.sc(32)
                                height: ThemeState.sc(32)
                                radius: height / 2
                                color: ThemeState.m3errorContainer

                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "remove"
                                    size: ThemeState.sc(16)
                                    weight: 700
                                    color: ThemeState.m3onErrorContainer
                                }

                                Md3StateLayer {
                                    radius: height / 2
                                    stateColor: ThemeState.m3onErrorContainer
                                    onClicked: DesktopWidgetManager.removeLatestOnScreen(storeCard.modelData.id, storeRoot.targetScreen)
                                }
                            }

                            // Add to desktop pill button
                            Rectangle {
                                height: ThemeState.sc(32)
                                implicitWidth: addRow.implicitWidth + ThemeState.sc(20)
                                radius: height / 2
                                color: storeCard.placedCount > 0 ? ThemeState.m3primaryContainer : ThemeState.m3primary

                                Row {
                                    id: addRow
                                    anchors.centerIn: parent
                                    spacing: ThemeState.sc(4)

                                    Md3Icon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: "add"
                                        size: ThemeState.sc(15)
                                        weight: 700
                                        color: storeCard.placedCount > 0 ? ThemeState.m3onPrimaryContainer : ThemeState.m3onPrimary
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: storeCard.placedCount > 0 ? ("已放 " + storeCard.placedCount) : "添加"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11.5)
                                        font.weight: Font.Bold
                                        color: storeCard.placedCount > 0 ? ThemeState.m3onPrimaryContainer : ThemeState.m3onPrimary
                                    }
                                }

                                Md3StateLayer {
                                    radius: height / 2
                                    stateColor: storeCard.placedCount > 0 ? ThemeState.m3onPrimaryContainer : ThemeState.m3onPrimary
                                    onClicked: {
                                        DesktopWidgetManager.addWidget(storeCard.modelData.id, storeRoot.targetScreen);
                                        DockMod.Config.toast("已添加「" + storeCard.modelData.title + "」到 " + (storeRoot.targetScreen || "桌面"));
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // 3b. Dock Inline Widgets Management View
        Flickable {
            visible: storeRoot.activeTab === "dock"
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: dockWidgetCol.implicitHeight + ThemeState.sc(8)
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: dockWidgetCol
                width: parent.width
                spacing: ThemeState.sc(8)

                Repeater {
                    model: DockMod.Widgets.orderedAvailable

                    delegate: Rectangle {
                        id: dockCard
                        required property var modelData
                        readonly property bool isOn: {
                            DockMod.Config.widgets;
                            return DockMod.Config.widgetOn(modelData.id);
                        }
                        readonly property int curSpan: {
                            DockMod.Config.widgetSpans;
                            return DockMod.Config.widgetSpanFor(modelData.id, Number(modelData.defaultSpan) || 2);
                        }

                        Layout.fillWidth: true
                        height: ThemeState.sc(68)
                        radius: ThemeState.sc(20)
                        color: ThemeState.tileBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: ThemeState.sc(14)
                            anchors.rightMargin: ThemeState.sc(14)
                            spacing: ThemeState.sc(12)

                            Rectangle {
                                width: ThemeState.sc(40)
                                height: ThemeState.sc(40)
                                radius: ThemeState.sc(14)
                                color: dockCard.isOn ? ThemeState.m3primaryContainer : ThemeState.m3surfaceContainer

                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: {
                                        if (dockCard.modelData.id === "Clock") return "schedule";
                                        if (dockCard.modelData.id === "Weather") return "partly_cloudy_day";
                                        if (dockCard.modelData.id === "Calendar") return "calendar_month";
                                        if (dockCard.modelData.id === "Media") return "music_note";
                                        if (dockCard.modelData.id === "Battery") return "battery_full";
                                        if (dockCard.modelData.id === "SystemMonitor") return "memory";
                                        if (dockCard.modelData.id === "QuickToggles") return "tune";
                                        if (dockCard.modelData.id === "Water") return "water_drop";
                                        if (dockCard.modelData.id === "Focus") return "timer";
                                        if (dockCard.modelData.id === "Stocks") return "trending_up";
                                        if (dockCard.modelData.id === "Notes") return "edit_note";
                                        if (dockCard.modelData.id === "Translate") return "translate";
                                        return "widgets";
                                    }
                                    size: ThemeState.sc(20)
                                    fill: dockCard.isOn ? 1.0 : 0.0
                                    color: dockCard.isOn ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: dockCard.modelData.title
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(13.5)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSurface
                                }
                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: dockCard.modelData.desc || ""
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(10.5)
                                    font.weight: Font.Medium
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }

                            // Span size chips when enabled
                            Row {
                                visible: dockCard.isOn
                                spacing: ThemeState.sc(4)

                                Repeater {
                                    model: [1, 2, 3]
                                    delegate: Rectangle {
                                        required property int modelData
                                        readonly property bool sel: dockCard.curSpan === modelData
                                        width: ThemeState.sc(34)
                                        height: ThemeState.sc(26)
                                        radius: height / 2
                                        color: sel ? ThemeState.m3primary : ThemeState.wellInCardBg

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData + "×1"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(10)
                                            font.weight: Font.Bold
                                            color: sel ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                                        }

                                        Md3StateLayer {
                                            radius: height / 2
                                            stateColor: sel ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                            onClicked: DockMod.Config.setWidgetSpan(dockCard.modelData.id, modelData)
                                        }
                                    }
                                }
                            }

                            Md3Switch {
                                checked: dockCard.isOn
                                onToggled: DockMod.Config.setWidget(dockCard.modelData.id, !dockCard.isOn)
                            }
                        }
                    }
                }
            }
        }
    }
}
