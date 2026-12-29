import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

Item {
    id: stRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    property string editingScreen: screenName
    readonly property string resolvedEditingScreen: {
        if (editingScreen === "__all__")
            return "__all__";
        if (editingScreen !== "" && ThemeState.screenNames.indexOf(editingScreen) >= 0)
            return editingScreen;
        return screenName;
    }
    readonly property string editingEdge: resolvedEditingScreen === "__all__"
        ? ThemeState.edgeFor(screenName)
        : ThemeState.edgeFor(resolvedEditingScreen)
    readonly property real editingOffset: resolvedEditingScreen === "__all__"
        ? ThemeState.offsetFor(screenName)
        : ThemeState.offsetFor(resolvedEditingScreen)

    onIsOpenChanged: {
        if (isOpen)
            editingScreen = screenName;
    }

    readonly property bool horizontalBar: ThemeState.edgeFor(stRoot.screenName) === "top" || ThemeState.edgeFor(stRoot.screenName) === "bottom"
    readonly property real basePopupW: ThemeState.sc(404)
    readonly property real maxPopupW: Math.max(260, (stRoot.screen ? stRoot.screen.width : 1280) - ThemeState.sc(84))
    readonly property real preferredWidth: Math.min(maxPopupW, basePopupW)
    readonly property real preferredHeight: Math.min(
        (stRoot.screen ? stRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 96 : 48),
        Math.max(ThemeState.sc(200), contentCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(32)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    Flickable {
        anchors.fill: parent
        anchors.margins: ThemeState.sc(14)
        contentWidth: width
        contentHeight: contentCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: ThemeState.sc(10)

                    // Header Card
                    Rectangle {
                        Layout.fillWidth: true
                        height: ThemeState.sc(56)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: ThemeState.sc(10)
                            anchors.rightMargin: ThemeState.sc(10)
                            spacing: ThemeState.sc(10)

                            Rectangle {
                                width: ThemeState.sc(36)
                                height: ThemeState.sc(36)
                                radius: ThemeState.sc(10)
                                color: ThemeState.m3primaryContainer

                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "settings"
                                    size: ThemeState.sc(19)
                                    fill: 1.0
                                    color: ThemeState.m3onPrimaryContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: -ThemeState.sc(1)

                                Text {
                                    text: "托盘设置"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(15)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSurface
                                }
                                Text {
                                    text: "外观 · 停靠位置 · 隐藏策略"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(10.5)
                                    font.weight: Font.Medium
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }

                            ActionIconBtn {
                                iconName: "close"
                                size: ThemeState.sc(36)
                                cornerR: ThemeState.sc(10)
                                bgTone: ThemeState.wellInCardBg
                                fgTone: ThemeState.m3onSurface
                                onClicked: ThemeState.closePopups()
                            }
                        }
                    }

                    // Card 1: 外观与配色
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: themeCardCol.implicitHeight + ThemeState.sc(20)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        ColumnLayout {
                            id: themeCardCol
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(10)
                            spacing: ThemeState.sc(8)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(6)
                                Md3Icon { name: "palette"; size: ThemeState.sc(17); fill: 1.0; color: ThemeState.m3primary }
                                Text {
                                    Layout.fillWidth: true
                                    text: "Material You 外观与配色"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(12)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3onSurface
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(8)

                                Md3SegPill {
                                    Layout.fillWidth: true
                                    leftLabel: "浅色"
                                    rightLabel: "深色"
                                    isRight: !ThemeState.isLight
                                    onPicked: right => ThemeState.setSetting("mode", right ? "dark" : "light")
                                }

                                Item {
                                    Layout.fillWidth: true
                                    height: ThemeState.sc(32)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: ThemeState.m3tertiaryContainer
                                    }

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: ThemeState.sc(5)
                                        Md3Icon { name: "widgets"; size: ThemeState.sc(15); fill: 1.0; color: ThemeState.m3onTertiaryContainer }
                                        Text {
                                            text: "小组件商店"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: Font.Bold
                                            color: ThemeState.m3onTertiaryContainer
                                        }
                                    }

                                    Md3StateLayer {
                                        radius: height / 2
                                        stateColor: ThemeState.m3onTertiaryContainer
                                        onClicked: ThemeState.openPopupPreservingAnchor("widgetstore", stRoot.screenName)
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(8)

                                RowLayout {
                                    spacing: ThemeState.sc(5)
                                    Md3Icon { name: "rounded_corner"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                    Text {
                                        text: "托盘造型"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurface
                                    }
                                }

                                Md3SegPill {
                                    Layout.fillWidth: true
                                    leftLabel: "胶囊悬浮"
                                    rightLabel: "反向圆角"
                                    isRight: ThemeState.barShape === "inverted"
                                    onPicked: right => ThemeState.setSetting("barShape", right ? "inverted" : "capsule")
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(8)

                                RowLayout {
                                    spacing: ThemeState.sc(5)
                                    Md3Icon { name: "water_drop"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                    Text {
                                        text: "流体手感"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurface
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    height: ThemeState.sc(30)
                                    radius: ThemeState.sc(15)
                                    color: ThemeState.wellInCardBg

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: ThemeState.sc(2)
                                        spacing: ThemeState.sc(2)

                                        Repeater {
                                            model: [
                                                { key: "smooth", label: "舒缓Q弹" },
                                                { key: "honey",  label: "慢流凝脂" },
                                                { key: "bouncy", label: "灵动果冻" }
                                            ]
                                            delegate: Item {
                                                required property var modelData
                                                readonly property bool selected: ThemeState.morphFeel === modelData.key
                                                Layout.fillWidth: true
                                                Layout.fillHeight: true

                                                Rectangle {
                                                    anchors.fill: parent
                                                    radius: height / 2
                                                    color: selected ? ThemeState.m3secondaryContainer : "transparent"
                                                    Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: modelData.label
                                                    font.family: ThemeState.uiFont
                                                    font.pixelSize: ThemeState.sf(10.5)
                                                    font.weight: selected ? Font.DemiBold : Font.Medium
                                                    color: selected ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurfaceVariant
                                                }

                                                Md3StateLayer {
                                                    radius: height / 2
                                                    stateColor: selected ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                                    onClicked: ThemeState.setSetting("morphFeel", modelData.key)
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(7)

                                Repeater {
                                    model: ThemeState.presetSeeds
                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool selected: ThemeState.seedHex.toUpperCase() === modelData.hex.toUpperCase()
                                        width: ThemeState.sc(24)
                                        height: ThemeState.sc(24)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: width / 2
                                            color: modelData.hex
                                            border.width: selected ? 2.5 : 0
                                            border.color: ThemeState.m3onSurface

                                            Md3Icon {
                                                visible: selected
                                                anchors.centerIn: parent
                                                name: "check"
                                                size: ThemeState.sc(13)
                                                weight: 700
                                                color: "#FFFFFF"
                                            }
                                        }

                                        Md3StateLayer {
                                            radius: width / 2
                                            stateColor: "#FFFFFF"
                                            onClicked: ThemeState.setSetting("seedHex", modelData.hex)
                                        }
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Item {
                                    height: ThemeState.sc(28)
                                    implicitWidth: extRow.implicitWidth + ThemeState.sc(14)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: ThemeState.m3secondaryContainer
                                    }

                                    RowLayout {
                                        id: extRow
                                        anchors.centerIn: parent
                                        spacing: ThemeState.sc(4)
                                        Md3Icon { name: "colorize"; size: ThemeState.sc(14); color: ThemeState.m3onSecondaryContainer }
                                        Text {
                                            text: "壁纸取色"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: Font.Medium
                                            color: ThemeState.m3onSecondaryContainer
                                        }
                                    }

                                    Md3StateLayer {
                                        radius: height / 2
                                        stateColor: ThemeState.m3onSecondaryContainer
                                        onClicked: ThemeState.extractSeedFromWallpaper()
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(8)

                                RowLayout {
                                    spacing: ThemeState.sc(5)
                                    Md3Icon { name: "wallpaper"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                    Text {
                                        text: "桌面壁纸"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurface
                                    }
                                }

                                Md3SegPill {
                                    Layout.fillWidth: true
                                    leftLabel: "原壁纸"
                                    rightLabel: "MD3壁纸"
                                    isRight: ThemeState.wallpaperMode === "md3"
                                    onPicked: right => ThemeState.setSetting("wallpaperMode", right ? "md3" : "kde")
                                }
                            }
                        }
                    }

                    // Card 2: 停靠位置与多屏
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: posCardCol.implicitHeight + ThemeState.sc(20)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        ColumnLayout {
                            id: posCardCol
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(10)
                            spacing: ThemeState.sc(8)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(6)
                                Md3Icon { name: "dock_to_right"; size: ThemeState.sc(17); fill: 1.0; color: ThemeState.m3primary }
                                Text {
                                    Layout.fillWidth: true
                                    text: "停靠位置与多屏"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(12)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3onSurface
                                }

                                Rectangle {
                                    visible: ThemeState.screenNames.length > 1 || ThemeState.savedProfileCount > 1
                                    radius: height / 2
                                    implicitHeight: ThemeState.sc(20)
                                    implicitWidth: memLabel.implicitWidth + ThemeState.sc(12)
                                    color: ThemeState.m3secondaryContainer

                                    Text {
                                        id: memLabel
                                        anchors.centerIn: parent
                                        text: "独立记忆 · " + Math.max(1, ThemeState.savedProfileCount) + " 套组合"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(10)
                                        font.weight: Font.DemiBold
                                        color: ThemeState.m3onSecondaryContainer
                                    }
                                }
                            }

                            RowLayout {
                                visible: ThemeState.screenNames.length > 1
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(6)

                                Md3Icon {
                                    name: "desktop_windows"
                                    size: ThemeState.sc(14)
                                    color: ThemeState.m3primary
                                }
                                Text {
                                    text: ThemeState.topologySummary
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11)
                                    font.weight: Font.Medium
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }

                            Flow {
                                visible: ThemeState.screenNames.length > 1
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(5)

                                Repeater {
                                    model: ThemeState.screenNames
                                    delegate: Item {
                                        id: scrChip
                                        required property string modelData
                                        readonly property bool selected: stRoot.resolvedEditingScreen === modelData
                                        readonly property string curEdge: ThemeState.edgeFor(modelData)
                                        implicitHeight: ThemeState.sc(26)
                                        implicitWidth: scrChipTxt.implicitWidth + ThemeState.sc(16)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: height / 2
                                            color: scrChip.selected ? ThemeState.m3primaryContainer : ThemeState.wellInCardBg
                                        }

                                        Text {
                                            id: scrChipTxt
                                            anchors.centerIn: parent
                                            text: scrChip.modelData
                                                + (scrChip.modelData === ThemeState.effectivePrimary ? " 主" : "")
                                                + " · " + ThemeState.edgeShortLabel(scrChip.curEdge)
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: scrChip.selected ? Font.DemiBold : Font.Medium
                                            color: scrChip.selected ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                        }

                                        Md3StateLayer {
                                            radius: height / 2
                                            stateColor: scrChip.selected ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                                            onClicked: stRoot.editingScreen = scrChip.modelData
                                        }
                                    }
                                }

                                Item {
                                    id: allScrChip
                                    readonly property bool selected: stRoot.resolvedEditingScreen === "__all__"
                                    implicitHeight: ThemeState.sc(26)
                                    implicitWidth: allScrTxt.implicitWidth + ThemeState.sc(16)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: allScrChip.selected ? ThemeState.m3primaryContainer : ThemeState.wellInCardBg
                                    }

                                    Text {
                                        id: allScrTxt
                                        anchors.centerIn: parent
                                        text: "全部同步"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: allScrChip.selected ? Font.DemiBold : Font.Medium
                                        color: allScrChip.selected ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                    }

                                    Md3StateLayer {
                                        radius: height / 2
                                        stateColor: allScrChip.selected ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                                        onClicked: stRoot.editingScreen = "__all__"
                                    }
                                }
                            }

                            Rectangle {
                                id: edgeSegTrack
                                Layout.fillWidth: true
                                Layout.preferredHeight: ThemeState.sc(32)
                                radius: ThemeState.sc(10)
                                color: ThemeState.wellInCardBg

                                readonly property var edges: [
                                    { key: "left", label: "左" },
                                    { key: "right", label: "右" },
                                    { key: "top", label: "顶" },
                                    { key: "bottom", label: "底" }
                                ]
                                readonly property int edgeIdx: Math.max(0, ["left", "right", "top", "bottom"].indexOf(stRoot.editingEdge))

                                Md3LiquidSegIndicator {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    count: 4
                                    activeIndex: edgeSegTrack.edgeIdx
                                    pillRadius: ThemeState.sc(7)
                                    pillColor: ThemeState.m3primary
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    spacing: 2

                                    Repeater {
                                        model: edgeSegTrack.edges
                                        delegate: Item {
                                            required property var modelData
                                            readonly property bool active: stRoot.editingEdge === modelData.key
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true

                                            Text {
                                                anchors.centerIn: parent
                                                text: modelData.label
                                                font.family: ThemeState.uiFont
                                                font.pixelSize: ThemeState.sf(11)
                                                font.weight: Font.DemiBold
                                                color: active ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                            }

                                            Md3StateLayer {
                                                radius: ThemeState.sc(7)
                                                stateColor: active ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                                                onClicked: {
                                                    if (stRoot.resolvedEditingScreen === "__all__")
                                                        ThemeState.setAllScreensEdge(modelData.key);
                                                    else
                                                        ThemeState.setScreenEdge(stRoot.resolvedEditingScreen, modelData.key);
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(6)

                                Md3Icon { name: "open_with"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                Text {
                                    text: "沿边位置"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11)
                                    font.weight: Font.Medium
                                    color: ThemeState.m3onSurface
                                }

                                Rectangle {
                                    radius: height / 2
                                    implicitHeight: ThemeState.sc(20)
                                    implicitWidth: offBadgeTxt.implicitWidth + ThemeState.sc(10)
                                    color: ThemeState.wellInCardBg
                                    Text {
                                        id: offBadgeTxt
                                        anchors.centerIn: parent
                                        text: Math.abs(stRoot.editingOffset - 0.5) < 0.01
                                            ? "居中 · 50%"
                                            : Math.round(stRoot.editingOffset * 100) + "%"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(10)
                                        font.weight: Font.DemiBold
                                        color: ThemeState.m3primary
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Item {
                                    id: resetOffsetBtn
                                    readonly property bool centered: Math.abs(stRoot.editingOffset - 0.5) < 0.01
                                    height: ThemeState.sc(24)
                                    implicitWidth: rstRow.implicitWidth + ThemeState.sc(12)
                                    opacity: centered ? 0.55 : 1.0

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: height / 2
                                        color: resetOffsetBtn.centered ? ThemeState.wellInCardBg : ThemeState.m3secondaryContainer
                                    }

                                    RowLayout {
                                        id: rstRow
                                        anchors.centerIn: parent
                                        spacing: ThemeState.sc(3)
                                        Md3Icon {
                                            name: "center_focus_strong"
                                            size: ThemeState.sc(13)
                                            color: resetOffsetBtn.centered ? ThemeState.m3onSurfaceVariant : ThemeState.m3onSecondaryContainer
                                        }
                                        Text {
                                            text: "复位居中"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(10.5)
                                            font.weight: Font.Medium
                                            color: resetOffsetBtn.centered ? ThemeState.m3onSurfaceVariant : ThemeState.m3onSecondaryContainer
                                        }
                                    }

                                    Md3StateLayer {
                                        radius: height / 2
                                        stateColor: resetOffsetBtn.centered ? ThemeState.m3onSurface : ThemeState.m3onSecondaryContainer
                                        onClicked: {
                                            if (stRoot.resolvedEditingScreen === "__all__")
                                                ThemeState.setAllScreensOffset(0.5);
                                            else
                                                ThemeState.resetScreenOffset(stRoot.resolvedEditingScreen);
                                        }
                                    }
                                }
                            }

                            Md3Slider {
                                Layout.fillWidth: true
                                icon: "drag_handle"
                                label: "沿边偏移"
                                value: stRoot.editingOffset
                                throttleMs: 30
                                topRadius: ThemeState.sc(12)
                                bottomRadius: ThemeState.sc(12)
                                onMoved: v => {
                                    const snapped = Math.abs(v - 0.5) < 0.025 ? 0.5 : v;
                                    if (stRoot.resolvedEditingScreen === "__all__")
                                        ThemeState.setAllScreensOffset(snapped);
                                    else
                                        ThemeState.setScreenOffset(stRoot.resolvedEditingScreen, snapped);
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: "也可直接按住托盘外围弧形把手拖动调节，双击把手快速回中"
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(10.5)
                                color: ThemeState.m3onSurfaceVariant
                                wrapMode: Text.Wrap
                            }
                        }
                    }

                    // Card 3: 隐藏策略与缩放
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: behavCardCol.implicitHeight + ThemeState.sc(20)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        ColumnLayout {
                            id: behavCardCol
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(10)
                            spacing: ThemeState.sc(8)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(6)
                                Md3Icon { name: "tune"; size: ThemeState.sc(17); fill: 1.0; color: ThemeState.m3primary }
                                Text {
                                    Layout.fillWidth: true
                                    text: "隐藏策略与缩放"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(12)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3onSurface
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(4)

                                Repeater {
                                    model: [
                                        { key: "always", label: "常驻" },
                                        { key: "auto", label: "自动隐藏" },
                                        { key: "dodge-active", label: "避活动" },
                                        { key: "dodge-maximized", label: "避最大" },
                                        { key: "dodge-windows", label: "全避让" }
                                    ]
                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool active: ThemeState.barHideMode === modelData.key
                                        Layout.fillWidth: true
                                        height: ThemeState.sc(28)

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: ThemeState.sc(8)
                                            color: active ? ThemeState.m3secondaryContainer : ThemeState.wellInCardBg
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(10)
                                            font.weight: active ? Font.DemiBold : Font.Medium
                                            color: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        }

                                        Md3StateLayer {
                                            radius: ThemeState.sc(8)
                                            stateColor: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                            onClicked: ThemeState.setSetting("barHideMode", modelData.key)
                                        }
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(5)
                                visible: ThemeState.barHideMode !== "always"

                                RowLayout {
                                    spacing: ThemeState.sc(4)
                                    Md3Icon { name: "timer"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                    Text {
                                        text: "显示延迟"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurface
                                    }
                                    Text {
                                        text: ThemeState.barShowDelay <= 0 ? "即时" : (ThemeState.barShowDelay + "ms")
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.DemiBold
                                        color: ThemeState.m3primary
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Item {
                                    Layout.preferredWidth: ThemeState.sc(26); Layout.preferredHeight: ThemeState.sc(26)
                                    Rectangle { anchors.fill: parent; radius: ThemeState.sc(8); color: ThemeState.wellInCardBg }
                                    Md3Icon { anchors.centerIn: parent; name: "remove"; size: ThemeState.sc(14); color: ThemeState.m3onSurface }
                                    Md3StateLayer {
                                        radius: ThemeState.sc(8); stateColor: ThemeState.m3onSurface
                                        onClicked: ThemeState.setSetting("barShowDelay", Math.max(0, ThemeState.barShowDelay - 50))
                                    }
                                }

                                Repeater {
                                    model: [
                                        { ms: 0, label: "即时" },
                                        { ms: 150, label: "0.15s" },
                                        { ms: 300, label: "0.3s" }
                                    ]
                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool active: ThemeState.barShowDelay === modelData.ms
                                        Layout.preferredWidth: ThemeState.sc(42); Layout.preferredHeight: ThemeState.sc(26)
                                        Rectangle {
                                            anchors.fill: parent; radius: ThemeState.sc(8)
                                            color: active ? ThemeState.m3secondaryContainer : ThemeState.wellInCardBg
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.family: ThemeState.uiFont; font.pixelSize: ThemeState.sf(10)
                                            font.weight: active ? Font.DemiBold : Font.Medium
                                            color: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        }
                                        Md3StateLayer {
                                            radius: ThemeState.sc(8)
                                            stateColor: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                            onClicked: ThemeState.setSetting("barShowDelay", modelData.ms)
                                        }
                                    }
                                }

                                Item {
                                    Layout.preferredWidth: ThemeState.sc(26); Layout.preferredHeight: ThemeState.sc(26)
                                    Rectangle { anchors.fill: parent; radius: ThemeState.sc(8); color: ThemeState.wellInCardBg }
                                    Md3Icon { anchors.centerIn: parent; name: "add"; size: ThemeState.sc(14); color: ThemeState.m3onSurface }
                                    Md3StateLayer {
                                        radius: ThemeState.sc(8); stateColor: ThemeState.m3onSurface
                                        onClicked: ThemeState.setSetting("barShowDelay", Math.min(2000, ThemeState.barShowDelay + 50))
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(5)
                                visible: ThemeState.barHideMode !== "always"

                                RowLayout {
                                    spacing: ThemeState.sc(4)
                                    Md3Icon { name: "schedule"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                    Text {
                                        text: "隐藏延迟"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurface
                                    }
                                    Text {
                                        text: ThemeState.barHideDelay <= 0 ? "即时" : (ThemeState.barHideDelay + "ms")
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.DemiBold
                                        color: ThemeState.m3primary
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Item {
                                    Layout.preferredWidth: ThemeState.sc(26); Layout.preferredHeight: ThemeState.sc(26)
                                    Rectangle { anchors.fill: parent; radius: ThemeState.sc(8); color: ThemeState.wellInCardBg }
                                    Md3Icon { anchors.centerIn: parent; name: "remove"; size: ThemeState.sc(14); color: ThemeState.m3onSurface }
                                    Md3StateLayer {
                                        radius: ThemeState.sc(8); stateColor: ThemeState.m3onSurface
                                        onClicked: ThemeState.setSetting("barHideDelay", Math.max(0, ThemeState.barHideDelay - 100))
                                    }
                                }

                                Repeater {
                                    model: [
                                        { ms: 200, label: "0.2s" },
                                        { ms: 500, label: "0.5s" },
                                        { ms: 1000, label: "1.0s" }
                                    ]
                                    delegate: Item {
                                        required property var modelData
                                        readonly property bool active: Math.abs(ThemeState.barHideDelay - modelData.ms) <= 20
                                        Layout.preferredWidth: ThemeState.sc(42); Layout.preferredHeight: ThemeState.sc(26)
                                        Rectangle {
                                            anchors.fill: parent; radius: ThemeState.sc(8)
                                            color: active ? ThemeState.m3secondaryContainer : ThemeState.wellInCardBg
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.family: ThemeState.uiFont; font.pixelSize: ThemeState.sf(10)
                                            font.weight: active ? Font.DemiBold : Font.Medium
                                            color: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        }
                                        Md3StateLayer {
                                            radius: ThemeState.sc(8)
                                            stateColor: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                            onClicked: ThemeState.setSetting("barHideDelay", modelData.ms)
                                        }
                                    }
                                }

                                Item {
                                    Layout.preferredWidth: ThemeState.sc(26); Layout.preferredHeight: ThemeState.sc(26)
                                    Rectangle { anchors.fill: parent; radius: ThemeState.sc(8); color: ThemeState.wellInCardBg }
                                    Md3Icon { anchors.centerIn: parent; name: "add"; size: ThemeState.sc(14); color: ThemeState.m3onSurface }
                                    Md3StateLayer {
                                        radius: ThemeState.sc(8); stateColor: ThemeState.m3onSurface
                                        onClicked: ThemeState.setSetting("barHideDelay", Math.min(3000, ThemeState.barHideDelay + 100))
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(8)

                                Md3Icon { name: "block"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                Text {
                                    Layout.fillWidth: true
                                    text: "全屏时隐藏托盘"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: Font.Medium
                                    color: ThemeState.m3onSurface
                                }

                                Md3Switch {
                                    checked: ThemeState.barFullscreenInhibit
                                    onToggled: nextVal => ThemeState.setSetting("barFullscreenInhibit", nextVal)
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: ThemeState.sc(5)

                                RowLayout {
                                    spacing: ThemeState.sc(4)
                                    Md3Icon { name: "zoom_in"; size: ThemeState.sc(15); color: ThemeState.m3primary }
                                    Text {
                                        text: "托盘缩放"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurface
                                    }
                                    Text {
                                        text: Math.round(ThemeState.uiScale * 100) + "%"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.DemiBold
                                        color: ThemeState.m3primary
                                    }
                                }

                                Item { Layout.fillWidth: true }

                                Item {
                                    width: ThemeState.sc(28); height: ThemeState.sc(26)
                                    Rectangle { anchors.fill: parent; radius: ThemeState.sc(8); color: ThemeState.wellInCardBg }
                                    Md3Icon { anchors.centerIn: parent; name: "remove"; size: ThemeState.sc(14); color: ThemeState.m3onSurface }
                                    Md3StateLayer { radius: ThemeState.sc(8); stateColor: ThemeState.m3onSurface; onClicked: ThemeState.setUiScale(ThemeState.uiScale - 0.05) }
                                }

                                Repeater {
                                    model: [0.85, 1.0, 1.15]
                                    delegate: Item {
                                        required property real modelData
                                        readonly property bool active: Math.abs(ThemeState.uiScale - modelData) < 0.02
                                        width: ThemeState.sc(42); height: ThemeState.sc(26)
                                        Rectangle {
                                            anchors.fill: parent; radius: ThemeState.sc(8)
                                            color: active ? ThemeState.m3secondaryContainer : ThemeState.wellInCardBg
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            text: Math.round(modelData * 100) + "%"
                                            font.family: ThemeState.uiFont; font.pixelSize: ThemeState.sf(10)
                                            font.weight: active ? Font.DemiBold : Font.Medium
                                            color: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        }
                                        Md3StateLayer { radius: ThemeState.sc(8); stateColor: active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface; onClicked: ThemeState.setUiScale(modelData) }
                                    }
                                }

                                Item {
                                    width: ThemeState.sc(28); height: ThemeState.sc(26)
                                    Rectangle { anchors.fill: parent; radius: ThemeState.sc(8); color: ThemeState.wellInCardBg }
                                    Md3Icon { anchors.centerIn: parent; name: "add"; size: ThemeState.sc(14); color: ThemeState.m3onSurface }
                                    Md3StateLayer { radius: ThemeState.sc(8); stateColor: ThemeState.m3onSurface; onClicked: ThemeState.setUiScale(ThemeState.uiScale + 0.05) }
                                }
                            }
                        }
                    }
                }
            }

        component ActionIconBtn: Item {
            id: aBtn
            property string iconName: ""
            property int size: 36
            property real cornerR: size / 2
            property color bgTone: ThemeState.wellInCardBg
            property color fgTone: ThemeState.m3onSurface
            signal clicked()

            width: size
            height: size

            Rectangle {
                anchors.fill: parent
                radius: aBtn.cornerR
                color: aBtn.bgTone
            }

            Md3Icon {
                anchors.centerIn: parent
                name: aBtn.iconName
                size: Math.round(aBtn.size * 0.50)
                color: aBtn.fgTone
            }

            Md3StateLayer {
                radius: aBtn.cornerR
                stateColor: aBtn.fgTone
                onClicked: aBtn.clicked()
            }
        }
    }
