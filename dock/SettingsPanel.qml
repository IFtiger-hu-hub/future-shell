import Quickshell
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects

// Dock preferences: a two-pane window with a navigation sidebar and
// visual pickers for everything that has a shape (theme, edge, silhouette).
Item {
    id: panel

    property var dockView: null
    property bool opened: false

    readonly property int hostH: dockView && dockView.screen ? dockView.screen.height : 800
    readonly property int hostW: dockView && dockView.screen ? dockView.screen.width : 1280
    readonly property int sidebarW: 212

    readonly property var pages: [
        { key: "appearance", label: "外观", icon: "palette", subtitle: "主题材质、配色模式与程序坞造型" },
        { key: "layout", label: "位置与尺寸", icon: "layout", subtitle: "停靠边缘、图标尺寸与屏幕边距" },
        { key: "motion", label: "动效", icon: "sparkles", subtitle: "悬停放大、弹窗过渡与启动反馈" },
        { key: "windows", label: "窗口与任务", icon: "windows", subtitle: "多窗口预览、鼠标操作与任务过滤" },
        { key: "visibility", label: "显示与隐藏", icon: "eye", subtitle: "显示屏幕、自动隐藏与智能避让" },
        { key: "content", label: "程序坞内容", icon: "apps", subtitle: "内置项目、快捷文件夹与小组件" },
        { key: "about", label: "备份与关于", icon: "info", subtitle: "配置备份、全局快捷键与恢复默认" }
    ]

    readonly property int pageIndex: {
        for (let i = 0; i < pages.length; i++) {
            if (pages[i].key === Config.settingsPage)
                return i;
        }
        return 0;
    }
    readonly property var page: pages[pageIndex]

    readonly property string hostScreen: dockView ? dockView.screenName : ""
    property string editingScreen: hostScreen !== "" ? hostScreen : (Screens.effectivePrimary || (Screens.screenNames.length > 0 ? Screens.screenNames[0] : ""))
    onHostScreenChanged: {
        if (hostScreen !== "")
            editingScreen = hostScreen;
    }
    readonly property string activeScreen: {
        const names = Screens.screenNames || [];
        if (editingScreen !== "" && names.indexOf(editingScreen) >= 0)
            return editingScreen;
        if (hostScreen !== "" && names.indexOf(hostScreen) >= 0)
            return hostScreen;
        return Screens.effectivePrimary || (names.length > 0 ? names[0] : "");
    }

    function edgeName(pos) {
        return ({ "top": "顶部", "left": "左侧", "right": "右侧" }[pos] || "底部");
    }

    readonly property string edgeLabel: edgeName(dockView ? dockView.edge : Config.position)
    readonly property string themeLabel: ({
        "glass": "玻璃",
        "graphite": "石墨",
        "frost": "霜白",
        "ink": "墨色",
        "accent": "点缀",
        "md3": "MD3 质感",
        "white": "纯白",
        "black": "纯黑"
    }[Config.theme] || "玻璃")
    readonly property string shapeLabel: ({
        "capsule": "胶囊",
        "rounded": "圆角",
        "inverted": "反向圆角",
        "square": "贴边直角"
    }[Config.shape] || "胶囊")

    readonly property string configDir: {
        const url = Qt.resolvedUrl(".").toString();
        let p = decodeURIComponent(url.replace(/^file:\/\//, ""));
        if (p.length > 1 && p.endsWith("/"))
            p = p.slice(0, -1);
        return p;
    }

    visible: opened
    width: Math.min(hostW - 24, 780)
    height: Math.max(420, Math.min(hostH - 120, 580))

    function go(key) {
        Config.settingsPage = key;
    }

    function copyText(text) {
        try {
            Quickshell.clipboardText = text;
        } catch (e) {
            Quickshell.execDetached(["wl-copy", text]);
        }
        Config.toast("已复制到剪贴板");
    }

    // Mini plate colors per theme, mirroring Theme.qml without switching it.
    function swatch(t) {
        const light = Theme.isLight;
        const a = Theme.accent;
        switch (t) {
        case "white":
            return ["#ffffff", "#ffffff", Qt.rgba(0, 0, 0, 0.16)];
        case "black":
            return ["#000000", "#000000", Qt.rgba(1, 1, 1, 0.22)];
        case "graphite":
            return light ? [Qt.rgba(0.88, 0.89, 0.92, 0.92), Qt.rgba(0.74, 0.75, 0.78, 0.9), Qt.rgba(1, 1, 1, 0.8)]
                         : [Qt.rgba(0.40, 0.41, 0.44, 0.92), Qt.rgba(0.14, 0.14, 0.16, 0.92), Qt.rgba(1, 1, 1, 0.2)];
        case "frost":
            return [Qt.rgba(1, 1, 1, 0.92), Qt.rgba(0.84, 0.89, 0.96, 0.88), Qt.rgba(1, 1, 1, 0.95)];
        case "ink":
            return [Qt.rgba(0.12, 0.12, 0.14, 0.96), Qt.rgba(0.02, 0.02, 0.03, 0.96), Qt.rgba(1, 1, 1, 0.16)];
        case "accent":
            return light ? [Qt.rgba(a.r, a.g, a.b, 0.55), Qt.rgba(0.55 + a.r * 0.45, 0.55 + a.g * 0.45, 0.55 + a.b * 0.45, 0.75), Qt.rgba(1, 1, 1, 0.6)]
                         : [Qt.rgba(a.r, a.g, a.b, 0.7), Qt.rgba(a.r * 0.3, a.g * 0.3, a.b * 0.3, 0.9), Qt.rgba(1, 1, 1, 0.24)];
        case "md3":
            return Theme.md3Light
                ? [Qt.rgba(0.94, 0.96, 0.99, 0.88), Qt.rgba(0.88, 0.92, 0.98, 0.84), Qt.rgba(1, 1, 1, 0.9)]
                : [Qt.rgba(0.14, 0.15, 0.19, 0.88), Qt.rgba(0.09, 0.10, 0.13, 0.9), Qt.rgba(0.7, 0.78, 1.0, 0.24)];
        default:
            return light ? [Qt.rgba(1, 1, 1, 0.8), Qt.rgba(0.93, 0.93, 0.95, 0.66), Qt.rgba(1, 1, 1, 0.9)]
                         : [Qt.rgba(0.30, 0.30, 0.33, 0.82), Qt.rgba(0.08, 0.08, 0.10, 0.82), Qt.rgba(1, 1, 1, 0.22)];
        }
    }

    // Bottom-docked silhouette with concave flares (matches Glass.qml).
    function invertedPath(w, h, f, r) {
        const W = w + f * 2;
        return "M " + (f + r) + " 0 L " + (W - f - r) + " 0"
            + " A " + r + " " + r + " 0 0 1 " + (W - f) + " " + r
            + " L " + (W - f) + " " + (h - f)
            + " A " + f + " " + f + " 0 0 0 " + W + " " + h
            + " L 0 " + h
            + " A " + f + " " + f + " 0 0 0 " + f + " " + (h - f)
            + " L " + f + " " + r
            + " A " + r + " " + r + " 0 0 1 " + (f + r) + " 0 Z";
    }

    MouseArea {
        anchors.fill: parent
        enabled: panel.opened
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => mouse.accepted = true
    }

    PopoverPlate {
        id: card
        anchors.fill: parent
        radius: 24

        // ───────────── Sidebar ─────────────
        Rectangle {
            id: sidebar
            x: card.hostedByCellSplit ? 12 : 1
            y: card.hostedByCellSplit ? 12 : 1
            width: card.hostedByCellSplit ? (panel.sidebarW - 16) : panel.sidebarW
            height: card.hostedByCellSplit ? (parent.height - 24) : (parent.height - 2)
            radius: card.hostedByCellSplit ? 18 : 0
            topLeftRadius: card.hostedByCellSplit ? 18 : 23
            bottomLeftRadius: card.hostedByCellSplit ? 18 : 23
            color: card.hostedByCellSplit
                ? Theme.cardBg
                : (Theme.glassLight ? Qt.rgba(0, 0, 0, 0.035) : Qt.rgba(1, 1, 1, 0.03))
            border.width: card.hostedByCellSplit ? 1 : 0
            border.color: Theme.cardBorder

            Rectangle {
                visible: !card.hostedByCellSplit
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Theme.hairline
            }

            Row {
                id: brand
                x: card.hostedByCellSplit ? 14 : 18
                y: card.hostedByCellSplit ? 16 : 20
                spacing: 11

                DockMark {
                    size: 34
                    anchors.verticalCenter: parent.verticalCenter
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Label {
                        text: "Future Dock"
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: "程序坞偏好设置"
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }
                }
            }

            Item {
                id: nav
                x: 10
                y: 78
                width: parent.width - 20
                height: navCol.implicitHeight
                readonly property int itemH: 38
                readonly property int gap: 2

                Rectangle {
                    id: navHighlight
                    width: parent.width
                    height: nav.itemH
                    radius: 10
                    y: panel.pageIndex * (nav.itemH + nav.gap)
                    color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.13 : 0.2)
                    border.width: 1
                    border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.22 : 0.3)
                    Behavior on y { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    Rectangle {
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 16
                        radius: 1.5
                        color: Theme.accent
                    }
                }

                Column {
                    id: navCol
                    width: parent.width
                    spacing: nav.gap

                    Repeater {
                        model: panel.pages
                        Item {
                            id: navItem
                            required property var modelData
                            required property int index
                            readonly property bool current: panel.pageIndex === index
                            width: navCol.width
                            height: nav.itemH

                            Rectangle {
                                anchors.fill: parent
                                radius: 10
                                color: Theme.cardHover
                                opacity: navHover.hovered && !navItem.current ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 120 } }
                            }

                            Glyph {
                                x: 14
                                anchors.verticalCenter: parent.verticalCenter
                                name: navItem.modelData.icon
                                size: 17
                                color: navItem.current ? Theme.accent : Theme.textMuted
                            }
                            Label {
                                x: 42
                                anchors.verticalCenter: parent.verticalCenter
                                text: navItem.modelData.label
                                font.pixelSize: 13
                                font.weight: navItem.current ? Font.DemiBold : Font.Normal
                                color: navItem.current ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.8)
                            }

                            HoverHandler {
                                id: navHover
                                cursorShape: Qt.PointingHandCursor
                            }
                            TapHandler { onTapped: panel.go(navItem.modelData.key) }
                        }
                    }
                }
            }

            // Current state summary.
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 12
                height: 56
                radius: 12
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    Row {
                        spacing: 6
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7
                            height: 7
                            radius: 3.5
                            color: "#34c759"
                        }
                        Label {
                            text: "运行中 · " + Screens.screenNames.length + " 块屏幕"
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }
                    Label {
                        width: parent.width
                        elide: Text.ElideRight
                        text: panel.edgeLabel + " · " + panel.themeLabel + " · " + (panel.dockView ? panel.dockView.iconSize : Config.iconSize) + " px"
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }
                }
            }
        }

        // ───────────── Content ─────────────
        Item {
            id: content
            x: panel.sidebarW + 1
            y: 1
            width: parent.width - panel.sidebarW - 2
            height: parent.height - 2

            Item {
                id: header
                width: parent.width
                height: 68

                Column {
                    x: 24
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Label {
                        text: panel.page.label
                        font.pixelSize: 19
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: panel.page.subtitle
                        color: Theme.textMuted
                        font.pixelSize: 12
                    }
                }

                IconButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "close"
                    iconSize: 14
                    onClicked: {
                        if (panel.dockView)
                            panel.dockView.dismissPopups();
                    }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    x: 24
                    width: parent.width - 48
                    height: 1
                    color: Theme.hairline
                }
            }

            Item {
                id: stage
                anchors.top: header.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                clip: true

                Loader {
                    id: pageLoader
                    active: panel.opened
                    width: parent.width
                    height: parent.height
                    sourceComponent: {
                        switch (panel.page.key) {
                        case "layout": return layoutPage;
                        case "motion": return motionPage;
                        case "windows": return windowsPage;
                        case "visibility": return visibilityPage;
                        case "content": return contentPage;
                        case "about": return aboutPage;
                        default: return appearancePage;
                        }
                    }
                    opacity: 1
                    onLoaded: pageIn.restart()

                    ParallelAnimation {
                        id: pageIn
                        NumberAnimation { target: pageLoader; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
                        NumberAnimation { target: pageLoader; property: "y"; from: 10; to: 0; duration: 260; easing.type: Easing.OutCubic }
                    }
                }

                // Floating toast for import/export and other feedback.
                Rectangle {
                    id: toast
                    readonly property bool want: Config.ioStatus !== ""
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: want ? parent.height - height - 16 : parent.height + 8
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
                            name: "check"
                            size: 14
                            weight: 2.2
                            color: Theme.accent
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, stage.width - 90)
                            elide: Text.ElideMiddle
                            text: Config.ioStatus
                            color: Theme.glassLight ? "white" : "#14161b"
                            font.pixelSize: 12
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }

    // ═══════════════════════ Pages ═══════════════════════

    Component {
        id: appearancePage
        Page {
            Section {
                title: "主题"
                description: "程序坞与弹窗共用的材质，纯白与纯黑为纯色无模糊"
                CardGrid {
                    columns: 4
                    Repeater {
                        model: [
                            { key: "glass", label: "玻璃" },
                            { key: "graphite", label: "石墨" },
                            { key: "frost", label: "霜白" },
                            { key: "ink", label: "墨色" },
                            { key: "accent", label: "点缀" },
                            { key: "md3", label: "MD3 质感" },
                            { key: "white", label: "纯白" },
                            { key: "black", label: "纯黑" }
                        ]
                        PickCard {
                            id: themeCard
                            required property var modelData
                            width: parent ? parent.cellW : 0
                            label: modelData.label
                            selected: Config.theme === modelData.key
                            onClicked: Config.set("theme", modelData.key)
                            readonly property var sw: panel.swatch(modelData.key)

                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Qt.lighter(Theme.accent, 1.35) }
                                    GradientStop { position: 1.0; color: Qt.darker(Theme.accent, 1.5) }
                                }
                            }
                            Rectangle {
                                x: 10
                                y: 9
                                width: parent.width * 0.42
                                height: 5
                                radius: 2.5
                                color: Qt.rgba(1, 1, 1, 0.45)
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                width: parent.width - 18
                                height: 20
                                radius: 10
                                border.width: 1
                                border.color: themeCard.sw[2]
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: themeCard.sw[0] }
                                    GradientStop { position: 1.0; color: themeCard.sw[1] }
                                }
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Repeater {
                                        model: ["#ff6b6b", "#feca57", "#48dbfb", "#1dd1a1"]
                                        Rectangle {
                                            required property var modelData
                                            width: 9
                                            height: 9
                                            radius: 2.5
                                            color: modelData
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                SliderRow {
                    title: "毛玻璃透明度"
                    subtitle: Theme.solidTheme ? "纯白 / 纯黑主题固定为纯色表面" : "调节程序坞与弹窗的背景不透明度"
                    valueText: Theme.solidTheme ? "100%" : (Math.round(Config.glassOpacity * 100) + "%")
                    enabled: !Theme.solidTheme
                    from: 0.55
                    to: 1.0
                    step: 0.05
                    decimals: 2
                    value: Config.glassOpacity
                    onMoved: next => Config.set("glassOpacity", next)
                }
            }

            Section {
                title: "配色"
                description: "霜白、墨色、纯白、纯黑使用固定明暗，其余主题跟随此处配色"
                CardGrid {
                    columns: 3
                    Repeater {
                        model: [
                            { key: "auto", label: "跟随系统", icon: "contrast" },
                            { key: "light", label: "浅色", icon: "sun" },
                            { key: "dark", label: "深色", icon: "moon" }
                        ]
                        PickCard {
                            id: modeCard
                            required property var modelData
                            width: parent ? parent.cellW : 0
                            label: modelData.label
                            icon: modelData.icon
                            selected: Config.appearance === modelData.key
                            onClicked: Config.set("appearance", modelData.key)

                            Row {
                                anchors.fill: parent
                                Rectangle {
                                    width: modeCard.modelData.key === "auto" ? parent.width / 2 : (modeCard.modelData.key === "light" ? parent.width : 0)
                                    height: parent.height
                                    color: "#eef0f4"
                                }
                                Rectangle {
                                    width: modeCard.modelData.key === "auto" ? parent.width / 2 : (modeCard.modelData.key === "dark" ? parent.width : 0)
                                    height: parent.height
                                    color: "#22252c"
                                }
                            }
                            Repeater {
                                model: 2
                                Rectangle {
                                    required property int index
                                    readonly property bool darkSide: modeCard.modelData.key === "dark" || (modeCard.modelData.key === "auto" && index === 1)
                                    x: modeCard.modelData.key === "auto" ? (index === 0 ? 12 : parent.width / 2 + 8) : 14 + index * (parent.width / 2 - 10)
                                    y: 14
                                    width: modeCard.modelData.key === "auto" ? parent.width / 2 - 20 : parent.width / 2 - 24
                                    height: parent.height - 28
                                    radius: 6
                                    color: darkSide ? "#33373f" : "white"
                                    border.width: 1
                                    border.color: darkSide ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                                    Column {
                                        x: 7
                                        y: 8
                                        spacing: 4
                                        Repeater {
                                            model: [0.7, 0.45, 0.55]
                                            Rectangle {
                                                required property var modelData
                                                width: (parent.parent.width - 14) * Number(modelData)
                                                height: 4
                                                radius: 2
                                                color: parent.parent.darkSide ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(0, 0, 0, 0.16)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Section {
                title: "造型"
                description: "贴边造型会让程序坞紧贴屏幕边缘"
                CardGrid {
                    columns: 4
                    Repeater {
                        model: [
                            { key: "capsule", label: "胶囊" },
                            { key: "rounded", label: "圆角" },
                            { key: "inverted", label: "反向圆角" },
                            { key: "square", label: "贴边直角" }
                        ]
                        PickCard {
                            id: shapeCard
                            required property var modelData
                            width: parent ? parent.cellW : 0
                            label: modelData.label
                            selected: Config.shape === modelData.key
                            onClicked: Config.set("shape", modelData.key)
                            readonly property color fillCol: selected
                                ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.6)
                                : (Theme.glassLight ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.24))
                            readonly property real barW: width * 0.62

                            Rectangle {
                                visible: shapeCard.modelData.key !== "inverted"
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: (shapeCard.modelData.key === "square") ? 0 : 9
                                width: shapeCard.barW
                                height: 18
                                color: shapeCard.fillCol
                                topLeftRadius: shapeCard.modelData.key === "capsule" ? 9 : 5
                                topRightRadius: shapeCard.modelData.key === "capsule" ? 9 : 5
                                bottomLeftRadius: shapeCard.modelData.key === "capsule" ? 9 : (shapeCard.modelData.key === "rounded" ? 5 : 0)
                                bottomRightRadius: shapeCard.modelData.key === "capsule" ? 9 : (shapeCard.modelData.key === "rounded" ? 5 : 0)
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }

                            ShapeOutline {
                                visible: shapeCard.modelData.key === "inverted"
                                x: (parent.width - shapeCard.barW) / 2 - 6
                                y: parent.height - 18
                                width: shapeCard.barW + 12
                                height: 18
                                fillColor: shapeCard.fillCol
                                path: panel.invertedPath(shapeCard.barW, 18, 6, 5)
                            }
                        }
                    }
                }
                SliderRow {
                    title: "圆角半径"
                    subtitle: Config.shape === "capsule" ? "胶囊造型始终为全圆角" : "每种造型单独记忆 · 当前「" + panel.shapeLabel + "」"
                    valueText: Config.shape === "capsule" ? "全圆" : (Config.cornerRadius + " px")
                    enabled: Config.shape !== "capsule"
                    from: 0
                    to: 36
                    step: 1
                    value: Config.cornerRadius
                    onMoved: next => Config.set("cornerRadius", next)
                }
            }

            Section {
                title: "运行指示"
                description: "图标下方标记已打开窗口的应用"
                CardGrid {
                    columns: 3
                    Repeater {
                        model: [
                            { key: "dot", label: "圆点" },
                            { key: "pill", label: "药丸" },
                            { key: "line", label: "短线" }
                        ]
                        PickCard {
                            id: indCard
                            required property var modelData
                            width: parent ? parent.cellW : 0
                            previewH: 58
                            label: modelData.label
                            selected: Config.indicatorStyle === modelData.key
                            onClicked: Config.set("indicatorStyle", modelData.key)

                            Row {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -4
                                spacing: 10
                                Repeater {
                                    model: [true, false]
                                    Item {
                                        required property var modelData
                                        width: 24
                                        height: 34
                                        Rectangle {
                                            width: 24
                                            height: 24
                                            radius: 7
                                            gradient: Gradient {
                                                GradientStop { position: 0; color: modelData ? Qt.lighter(Theme.accent, 1.3) : "#8fd3fe" }
                                                GradientStop { position: 1; color: modelData ? Theme.accent : "#4aa3df" }
                                            }
                                        }
                                        Rectangle {
                                            readonly property bool act: modelData
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            anchors.bottom: parent.bottom
                                            width: indCard.modelData.key === "line" ? (act ? 13 : 8) : (indCard.modelData.key === "pill" ? (act ? 12 : 8) : 4)
                                            height: indCard.modelData.key === "line" ? 2.5 : 4
                                            radius: height / 2
                                            color: indCard.modelData.key === "line" && act ? Theme.accent : (act ? Theme.dotActive : Theme.dot)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                ToggleRow {
                    title: "显示运行指示"
                    checked: Config.runningIndicator
                    onToggled: on => Config.set("runningIndicator", on)
                }
            }
        }
    }

    Component {
        id: layoutPage
        Page {
            Section {
                title: "当前显示环境"
                RowBase {
                    icon: "monitor"
                    title: Screens.topologySummary
                    subtitle: {
                        Config.displayProfiles;
                        const cnt = Config.savedProfileCount();
                        return (cnt > 0 ? ("已记忆 " + cnt + " 套显示组合 · ") : "")
                            + "更换外接屏或调整上下 / 左右排列时自动切换并保存对应位置与尺寸";
                    }
                }
            }

            Section {
                id: posSection
                readonly property bool multiScreen: Screens.screenNames.length > 1
                readonly property string currentPos: {
                    Config.position;
                    Config.screenPositions;
                    Config.displayProfiles;
                    Screens.topologyKey;
                    Screens.outputUuids;
                    return Config.positionFor(panel.activeScreen);
                }
                title: "停靠位置"
                description: multiScreen
                    ? ("每块屏幕可独立设置停靠边缘 · 正在编辑「" + Screens.displayLabelFor(panel.activeScreen) + "」")
                    : "程序坞所在的屏幕边缘，弹窗会自动朝内展开"
                actionText: multiScreen ? "应用到全部" : ""
                actionIcon: multiScreen ? "monitor" : ""
                onAction: {
                    Config.setAllScreensPosition(posSection.currentPos);
                    Config.toast("已将全部屏幕设为「" + panel.edgeName(posSection.currentPos) + "」");
                }

                Item {
                    visible: posSection.multiScreen
                    width: parent.width
                    height: visible ? scrFlow.implicitHeight + 24 : 0

                    Flow {
                        id: scrFlow
                        x: 14
                        y: 12
                        width: parent.width - 28
                        spacing: 8
                        Repeater {
                            model: Screens.screenNames
                            Chip {
                                required property string modelData
                                readonly property string scrPos: {
                                    Config.position;
                                    Config.screenPositions;
                                    Config.displayProfiles;
                                    Screens.topologyKey;
                                    Screens.outputUuids;
                                    return Config.positionFor(modelData);
                                }
                                text: Screens.displayLabelFor(modelData) + (modelData === Screens.effectivePrimary ? " (主屏)" : "") + " · " + panel.edgeName(scrPos)
                                icon: "monitor"
                                selected: panel.activeScreen === modelData
                                onClicked: panel.editingScreen = modelData
                            }
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        x: 14
                        width: parent.width - 28
                        height: 1
                        color: Theme.hairline
                    }
                }

                CardGrid {
                    columns: 4
                    Repeater {
                        model: [
                            { key: "bottom", label: "底部" },
                            { key: "left", label: "左侧" },
                            { key: "right", label: "右侧" },
                            { key: "top", label: "顶部" }
                        ]
                        PickCard {
                            id: posCard
                            required property var modelData
                            width: parent ? parent.cellW : 0
                            label: modelData.label
                            selected: posSection.currentPos === modelData.key

                            onClicked: {
                                if (panel.activeScreen !== "")
                                    Config.setScreenPosition(panel.activeScreen, modelData.key);
                                else
                                    Config.set("position", modelData.key);
                            }

                            Rectangle {
                                id: monitor
                                anchors.centerIn: parent
                                width: parent.width - 30
                                height: parent.height - 22
                                radius: 6
                                color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.04) : Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1.5
                                border.color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.18) : Qt.rgba(1, 1, 1, 0.22)

                                Rectangle {
                                    readonly property bool vert: posCard.modelData.key === "left" || posCard.modelData.key === "right"
                                    width: vert ? 6 : parent.width * 0.5
                                    height: vert ? parent.height * 0.56 : 6
                                    radius: 3
                                    color: posCard.selected ? Theme.accent : (Theme.glassLight ? Qt.rgba(0, 0, 0, 0.3) : Qt.rgba(1, 1, 1, 0.36))
                                    x: posCard.modelData.key === "left" ? 4 : (posCard.modelData.key === "right" ? parent.width - width - 4 : (parent.width - width) / 2)
                                    y: posCard.modelData.key === "top" ? 4 : (posCard.modelData.key === "bottom" ? parent.height - height - 4 : (parent.height - height) / 2)
                                    Behavior on color { ColorAnimation { duration: 140 } }
                                }
                            }
                        }
                    }
                }
            }

            Section {
                id: sizeSection
                readonly property bool multiScreen: Screens.screenNames.length > 1
                readonly property int currentIconSize: {
                    Config.iconSize;
                    Config.screenIconSizes;
                    Config.displayProfiles;
                    Screens.topologyKey;
                    Screens.outputUuids;
                    return Config.iconSizeFor(panel.activeScreen);
                }
                title: "尺寸"
                description: multiScreen
                    ? ("每块屏幕可独立设置图标大小 · 正在编辑「" + Screens.displayLabelFor(panel.activeScreen) + "」")
                    : "调整程序坞图标尺寸、间距与边缘距离"
                actionText: multiScreen ? "应用到全部" : ""
                actionIcon: multiScreen ? "monitor" : ""
                onAction: {
                    Config.setAllScreensIconSize(sizeSection.currentIconSize);
                    Config.toast("已将全部屏幕图标设为 " + sizeSection.currentIconSize + " px");
                }

                Item {
                    visible: sizeSection.multiScreen
                    width: parent.width
                    height: visible ? sizeScrFlow.implicitHeight + 24 : 0

                    Flow {
                        id: sizeScrFlow
                        x: 14
                        y: 12
                        width: parent.width - 28
                        spacing: 8
                        Repeater {
                            model: Screens.screenNames
                            Chip {
                                required property string modelData
                                readonly property int scrSz: {
                                    Config.iconSize;
                                    Config.screenIconSizes;
                                    Config.displayProfiles;
                                    Screens.topologyKey;
                                    Screens.outputUuids;
                                    return Config.iconSizeFor(modelData);
                                }
                                text: Screens.displayLabelFor(modelData) + (modelData === Screens.effectivePrimary ? " (主屏)" : "") + " · " + scrSz + "px"
                                icon: "monitor"
                                selected: panel.activeScreen === modelData
                                onClicked: panel.editingScreen = modelData
                            }
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        x: 14
                        width: parent.width - 28
                        height: 1
                        color: Theme.hairline
                    }
                }

                SliderRow {
                    title: "图标大小"
                    subtitle: "未放大时的图标边长"
                    valueText: sizeSection.currentIconSize + " px"
                    from: 40
                    to: 72
                    step: 2
                    value: sizeSection.currentIconSize
                    onMoved: next => {
                        if (panel.activeScreen !== "")
                            Config.setScreenIconSize(panel.activeScreen, next);
                        else
                            Config.set("iconSize", next);
                    }
                }
                SliderRow {
                    title: "图标间距"
                    subtitle: "程序坞图标之间的留白间隔"
                    valueText: Config.iconSpacing + " px"
                    from: 4
                    to: 18
                    step: 1
                    value: Config.iconSpacing
                    onMoved: next => Config.set("iconSpacing", next)
                }
                SliderRow {
                    readonly property bool flushLocked: {
                        Config.hideMode;
                        Config.screenHideModes;
                        Config.displayProfiles;
                        Screens.topologyKey;
                        Screens.outputUuids;
                        return Config.shape === "inverted" || Config.shape === "square" || Config.hideModeFor(panel.activeScreen) === "auto";
                    }
                    title: "距离屏幕边缘"
                    subtitle: flushLocked ? "贴边造型或自动隐藏时固定贴边" : "程序坞与屏幕边缘的间隙"
                    valueText: flushLocked ? "贴边" : (Config.bottomMargin + " px")
                    enabled: !flushLocked
                    from: 0
                    to: 28
                    step: 1
                    value: Config.bottomMargin
                    onMoved: next => Config.set("bottomMargin", next)
                }
                ToggleRow {
                    title: "图标过多时自动缩小"
                    subtitle: "程序坞接近屏幕宽度时自动等比缩放图标，避免滚动裁切"
                    checked: Config.overflowAutoShrink
                    onToggled: on => Config.set("overflowAutoShrink", on)
                }
            }
        }
    }

    Component {
        id: motionPage
        Page {
            Section {
                title: "悬停放大"
                ToggleRow {
                    title: "悬停时放大图标"
                    subtitle: "鼠标经过时图标以波浪方式放大"
                    checked: Config.hoverMagnify
                    onToggled: on => Config.set("hoverMagnify", on)
                }
                ChoiceRow {
                    title: "放大曲线"
                    stacked: true
                    enabled: Config.hoverMagnify
                    keys: ["sine", "smooth", "spring"]
                    labels: ["正弦波 · macOS", "柔和跟随", "弹性波浪"]
                    currentValue: Config.magnifyStyle
                    onPicked: next => Config.set("magnifyStyle", next)
                }
                SliderRow {
                    title: "放大倍率"
                    valueText: Config.hoverScale.toFixed(2) + "×"
                    enabled: Config.hoverMagnify
                    from: 1.15
                    to: 2
                    step: 0.01
                    decimals: 2
                    value: Config.hoverScale
                    onMoved: next => Config.set("hoverScale", next)
                }
                SliderRow {
                    title: "影响范围"
                    subtitle: "同时被带动放大的相邻图标数量"
                    valueText: Config.waveSpread.toFixed(1)
                    enabled: Config.hoverMagnify
                    from: 1.5
                    to: 5
                    step: 0.1
                    decimals: 1
                    value: Config.waveSpread
                    onMoved: next => Config.set("waveSpread", next)
                }
            }

            Section {
                title: "弹窗与启动"
                ChoiceRow {
                    title: "流体过渡手感"
                    subtitle: "连桥宽度随源图标自适应，全程保持一体液态弯月面连接"
                    stacked: true
                    keys: ["smooth", "honey", "bouncy"]
                    labels: ["舒缓Q弹", "慢流凝脂", "灵动果冻"]
                    currentValue: Config.morphFeel
                    onPicked: next => Config.set("morphFeel", next)
                }
                ToggleRow {
                    title: "启动时弹跳"
                    subtitle: "应用启动期间图标持续跳动，窗口出现后停止"
                    checked: Config.bounceOnLaunch
                    onToggled: on => Config.set("bounceOnLaunch", on)
                }
            }
        }
    }

    Component {
        id: windowsPage
        Page {
            Section {
                title: "多窗口应用"
                ChoiceRow {
                    title: "点击图标时"
                    subtitle: "应用有多个窗口时的行为"
                    keys: ["preview", "overview"]
                    labels: ["窗口预览", "系统概览"]
                    segWidth: 196
                    currentValue: Config.multiWindow
                    onPicked: next => Config.set("multiWindow", next)
                }
                SliderRow {
                    title: "预览缩略图大小"
                    valueText: Config.previewSize + "%"
                    enabled: Config.multiWindow === "preview"
                    from: 80
                    to: 140
                    step: 5
                    value: Config.previewSize
                    onMoved: next => Config.set("previewSize", next)
                }
                ToggleRow {
                    title: "悬停时预览窗口"
                    subtitle: "无需点击，停留片刻即弹出窗口缩略图"
                    checked: Config.hoverPreview
                    onToggled: on => Config.set("hoverPreview", on)
                }
                ToggleRow {
                    title: "悬停时自动打开文件夹"
                    subtitle: "鼠标停留在快捷文件夹或应用分组图标上时自动展开面板"
                    checked: Config.hoverFolder
                    onToggled: on => Config.set("hoverFolder", on)
                }
                SliderRow {
                    title: "悬停弹出延迟"
                    valueText: Config.hoverPreviewDelay + " ms"
                    enabled: Config.hoverPreview || Config.hoverFolder
                    from: 120
                    to: 1200
                    step: 20
                    value: Config.hoverPreviewDelay
                    onMoved: next => Config.set("hoverPreviewDelay", next)
                }
            }

            Section {
                title: "鼠标操作"
                ToggleRow {
                    title: "滚轮切换与折叠窗口"
                    subtitle: "单窗口图标上滚折叠、下滚恢复；多窗口图标滚轮轮换窗口，预览卡片支持滚轮折叠/恢复"
                    checked: Config.wheelSwitch
                    onToggled: on => Config.set("wheelSwitch", on)
                }
                ChoiceRow {
                    title: "中键点击"
                    stacked: true
                    keys: ["new", "close", "none"]
                    labels: ["打开新窗口", "关闭应用", "无操作"]
                    currentValue: Config.middleClick
                    onPicked: next => Config.set("middleClick", next)
                }
                ChoiceRow {
                    title: "点击已激活窗口"
                    subtitle: "单窗口应用处于前台时再次左键点击图标"
                    stacked: true
                    keys: ["minimize", "none"]
                    labels: ["最小化", "保持显示"]
                    currentValue: Config.activeClick
                    onPicked: next => Config.set("activeClick", next)
                }
            }

            Section {
                title: "正在运行区"
                ToggleRow {
                    title: "启用正在运行区"
                    subtitle: "在程序坞中单独展示正在运行的应用图标"
                    checked: Config.showRunning
                    onToggled: on => Config.set("showRunning", on)
                }
                ChoiceRow {
                    title: "运行区收录范围"
                    subtitle: "主栏已固定应用原地管理，分组内与未固定运行应用自动浮出到运行区"
                    stacked: true
                    enabled: Config.showRunning
                    keys: ["unpinned-and-grouped", "all", "unpinned"]
                    labels: ["未固定与分组内", "全部运行应用", "仅未固定应用"]
                    currentValue: Config.runningMode
                    onPicked: next => Config.set("runningMode", next)
                }
                ToggleRow {
                    title: "独立胶囊底托"
                    subtitle: "为正在运行区加上圆角背景框，与固定区视觉区分"
                    enabled: Config.showRunning
                    checked: Config.runningZonePill
                    onToggled: on => Config.set("runningZonePill", on)
                }
            }

            Section {
                title: "任务过滤"
                ToggleRow {
                    title: "仅显示当前屏幕的窗口"
                    subtitle: "多屏时每个程序坞只统计本屏窗口"
                    checked: Config.filterByScreen
                    onToggled: on => Config.set("filterByScreen", on)
                }
                ToggleRow {
                    title: "仅显示当前虚拟桌面的窗口"
                    checked: Config.filterByDesktop
                    onToggled: on => Config.set("filterByDesktop", on)
                }
                ToggleRow {
                    title: "仅显示当前 KDE 活动的窗口"
                    subtitle: "按 Plasma Activities 隔离不同工作空间的应用"
                    checked: Config.filterByActivity
                    onToggled: on => Config.set("filterByActivity", on)
                }
            }
        }
    }

    Component {
        id: visibilityPage
        Page {
            Section {
                id: screenShowSection
                readonly property string currentMode: {
                    Config.screenMode;
                    Config.displayProfiles;
                    Screens.topologyKey;
                    Screens.outputUuids;
                    return Config.screenModeForCurrent();
                }
                title: "显示屏幕"
                description: "按「" + Screens.topologySummary + "」独立记忆显示范围"
                ChoiceRow {
                    title: "在哪些屏幕显示程序坞"
                    stacked: true
                    keys: ["all", "primary", "specific"]
                    labels: ["所有屏幕", "仅主屏幕", "指定屏幕"]
                    currentValue: screenShowSection.currentMode
                    onPicked: next => Config.setScreenMode(next)
                }
                Item {
                    visible: screenShowSection.currentMode === "specific"
                    width: parent.width
                    height: visible ? screenFlow.implicitHeight + 28 : 0

                    Rectangle {
                        y: 0
                        x: 16
                        width: parent.width - 32
                        height: 1
                        color: Theme.hairline
                    }
                    Flow {
                        id: screenFlow
                        x: 16
                        y: 14
                        width: parent.width - 32
                        spacing: 8
                        Repeater {
                            model: Screens.screenNames
                            Chip {
                                required property string modelData
                                text: Screens.displayLabelFor(modelData) + (modelData === Screens.effectivePrimary ? " · 主屏" : "")
                                icon: selected ? "check" : "monitor"
                                selected: {
                                    Config.enabledScreens;
                                    Config.targetScreen;
                                    Config.displayProfiles;
                                    Screens.topologyKey;
                                    Screens.outputUuids;
                                    return Config.isScreenEnabled(modelData);
                                }
                                onClicked: Config.toggleEnabledScreen(modelData)
                            }
                        }
                    }
                }
            }

            Section {
                id: hideSection
                readonly property bool multiScreen: Screens.screenNames.length > 1
                readonly property string currentHideMode: {
                    Config.hideMode;
                    Config.screenHideModes;
                    Config.displayProfiles;
                    Screens.topologyKey;
                    Screens.outputUuids;
                    return Config.hideModeFor(panel.activeScreen);
                }
                title: "隐藏策略"
                description: multiScreen
                    ? ("每块屏幕可独立设置隐藏模式 · 正在编辑「" + Screens.displayLabelFor(panel.activeScreen) + "」")
                    : ""
                actionText: multiScreen ? "应用到全部" : ""
                actionIcon: multiScreen ? "monitor" : ""
                onAction: {
                    Config.setAllScreensHideMode(hideSection.currentHideMode);
                    Config.toast("已将隐藏策略同步到全部屏幕");
                }

                Item {
                    visible: hideSection.multiScreen
                    width: parent.width
                    height: visible ? hideScrFlow.implicitHeight + 24 : 0

                    Flow {
                        id: hideScrFlow
                        x: 14
                        y: 12
                        width: parent.width - 28
                        spacing: 8
                        Repeater {
                            model: Screens.screenNames
                            Chip {
                                required property string modelData
                                text: Screens.displayLabelFor(modelData) + (modelData === Screens.effectivePrimary ? " (主屏)" : "")
                                icon: "monitor"
                                selected: panel.activeScreen === modelData
                                onClicked: panel.editingScreen = modelData
                            }
                        }
                    }

                    Rectangle {
                        anchors.bottom: parent.bottom
                        x: 14
                        width: parent.width - 28
                        height: 1
                        color: Theme.hairline
                    }
                }

                Repeater {
                    model: [
                        { key: "always", title: "始终显示", desc: "程序坞常驻屏幕边缘" },
                        { key: "auto", title: "自动隐藏", desc: "鼠标移到屏幕边缘时滑出" },
                        { key: "dodge-active", title: "避让活动窗口", desc: "当前窗口与程序坞重叠时隐藏" },
                        { key: "dodge-maximized", title: "避让最大化窗口", desc: "有窗口最大化或全屏时隐藏" },
                        { key: "dodge-windows", title: "避让所有窗口", desc: "任意窗口与程序坞重叠时隐藏" }
                    ]
                    RadioRow {
                        required property var modelData
                        title: modelData.title
                        subtitle: modelData.desc
                        checked: hideSection.currentHideMode === modelData.key
                        onClicked: {
                            if (panel.activeScreen !== "")
                                Config.setScreenHideMode(panel.activeScreen, modelData.key);
                            else
                                Config.set("hideMode", modelData.key);
                        }
                    }
                }
            }

            Section {
                title: "时机与细节"
                ToggleRow {
                    title: "全屏时防误触"
                    subtitle: "全屏应用运行时不响应屏幕边缘"
                    checked: Config.fullscreenInhibit
                    onToggled: on => Config.set("fullscreenInhibit", on)
                }
                SliderRow {
                    title: "进入热区后显示"
                    valueText: (Config.showDelay / 1000).toFixed(1) + " 秒"
                    enabled: hideSection.currentHideMode === "auto"
                    from: 0
                    to: 1200
                    step: 100
                    value: Config.showDelay
                    onMoved: next => Config.set("showDelay", next)
                }
                SliderRow {
                    title: "离开热区后隐藏"
                    valueText: (Config.hideDelay / 1000).toFixed(1) + " 秒"
                    enabled: hideSection.currentHideMode === "auto"
                    from: 0
                    to: 2000
                    step: 100
                    value: Config.hideDelay
                    onMoved: next => Config.set("hideDelay", next)
                }
                ToggleRow {
                    title: "为窗口让出空间"
                    subtitle: hideSection.currentHideMode === "always" ? "最大化窗口不会覆盖程序坞" : "仅在「始终显示」时可用"
                    enabled: hideSection.currentHideMode === "always"
                    checked: Config.reserveSpace
                    onToggled: on => Config.set("reserveSpace", on)
                }
            }
        }
    }

    Component {
        id: contentPage
        Page {
            Section {
                title: "内置项目"
                ToggleRow {
                    title: "应用启动器"
                    subtitle: "程序坞起始位置的应用面板入口"
                    icon: "apps"
                    checked: Config.showLauncher
                    onToggled: on => Config.set("showLauncher", on)
                }
                ToggleRow {
                    title: "废纸篓"
                    subtitle: "可将文件拖到废纸篓图标上删除"
                    icon: "trash"
                    checked: Config.showTrash
                    onToggled: on => Config.set("showTrash", on)
                }
                ToggleRow {
                    title: "锁定程序坞布局"
                    subtitle: "防止误触拖拽移动、重排、固定或分组"
                    icon: "sliders"
                    checked: Config.lockLayout
                    onToggled: on => Config.set("lockLayout", on)
                }
            }

            Section {
                id: folderSection
                title: "快捷文件夹"
                description: "也可以直接把文件夹拖到程序坞空白处"
                actionText: "添加文件夹"
                actionIcon: "plus"
                onAction: Config.pickFolder()

                readonly property var presets: [
                    { label: "主目录", path: Quickshell.env("HOME") },
                    { label: "下载", path: Quickshell.env("HOME") + "/Downloads" },
                    { label: "桌面", path: Quickshell.env("HOME") + "/Desktop" },
                    { label: "文档", path: Quickshell.env("HOME") + "/Documents" },
                    { label: "图片", path: Quickshell.env("HOME") + "/Pictures" },
                    { label: "音乐", path: Quickshell.env("HOME") + "/Music" },
                    { label: "视频", path: Quickshell.env("HOME") + "/Videos" }
                ]

                Item {
                    visible: (Config.folders || []).length === 0
                    width: parent.width
                    height: visible ? 64 : 0
                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Glyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            name: "folder"
                            size: 20
                            color: Theme.textMuted
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "还没有添加文件夹"
                            color: Theme.textMuted
                            font.pixelSize: 12
                        }
                    }
                }

                Repeater {
                    model: Config.folders || []
                    RowBase {
                        id: folderRow
                        required property string modelData
                        required property int index
                        title: {
                            const p = modelData;
                            if (p === Quickshell.env("HOME"))
                                return "主目录";
                            const s = p.lastIndexOf("/");
                            return s >= 0 ? p.slice(s + 1) : p;
                        }
                        subtitle: modelData.replace(Quickshell.env("HOME"), "~")
                        icon: "folder"

                        Row {
                            spacing: 2
                            IconButton {
                                icon: "chevronUp"
                                iconSize: 14
                                enabled: folderRow.index > 0
                                opacity: enabled ? 1 : 0.35
                                onClicked: {
                                    if (folderRow.index > 0)
                                        Config.moveFolder(folderRow.modelData, -1);
                                }
                            }
                            IconButton {
                                icon: "chevronDown"
                                iconSize: 14
                                enabled: folderRow.index < (Config.folders || []).length - 1
                                opacity: enabled ? 1 : 0.35
                                onClicked: {
                                    if (folderRow.index < (Config.folders || []).length - 1)
                                        Config.moveFolder(folderRow.modelData, 1);
                                }
                            }
                            IconButton {
                                icon: "external"
                                iconSize: 14
                                onClicked: Launch.openUrl(folderRow.modelData)
                            }
                            IconButton {
                                icon: "trash"
                                iconSize: 14
                                danger: true
                                onClicked: {
                                    Config.removeFolder(folderRow.modelData);
                                    Config.toast("已移除文件夹");
                                }
                            }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: presetFlow.implicitHeight + 30

                    Rectangle {
                        x: 16
                        width: parent.width - 32
                        height: 1
                        color: Theme.hairline
                    }
                    Label {
                        x: 16
                        y: 12
                        text: "常用位置"
                        color: Theme.textMuted
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                    Flow {
                        id: presetFlow
                        x: 84
                        y: 8
                        width: parent.width - 100
                        spacing: 6
                        Repeater {
                            model: folderSection.presets
                            Chip {
                                required property var modelData
                                compact: true
                                text: modelData.label
                                icon: selected ? "check" : "plus"
                                selected: {
                                    Config.folders;
                                    return Config.hasFolder(modelData.path);
                                }
                                onClicked: Config.toggleFolder(modelData.path)
                            }
                        }
                    }
                }
            }

            Section {
                title: "小组件"
                description: "默认采用 2×1 卡片规格（2 个图标 + 1 个间距宽度，垂直程序坞自动转置为 1×2），点击卡片展开流体详情面板"
                actionText: "重新扫描"
                actionIcon: "refresh"
                onAction: {
                    Widgets.rescan();
                    Config.toast("已重新扫描小组件");
                }

                Item {
                    visible: Widgets.orderedAvailable.length === 0
                    width: parent.width
                    height: visible ? 52 : 0
                    Label {
                        anchors.centerIn: parent
                        text: "widgets/ 目录中没有可用的小组件"
                        color: Theme.textMuted
                        font.pixelSize: 12
                    }
                }
                Repeater {
                    model: Widgets.orderedAvailable
                    RowBase {
                        id: widgetRow
                        required property var modelData
                        required property int index
                        readonly property bool isOn: {
                            Config.widgets;
                            return Config.widgetOn(modelData.id);
                        }
                        readonly property int curSpan: {
                            Config.widgetSpans;
                            return Config.widgetSpanFor(modelData.id, Number(modelData.span) || 2);
                        }
                        title: modelData.title
                        subtitle: modelData.desc || ("widgets/" + modelData.id + ".qml")
                        icon: modelData.id === "Clock"
                            ? "clock"
                            : (modelData.id === "Weather" ? "sun" : (modelData.id === "Calendar" ? "layout" : "box"))

                        Row {
                            spacing: 6

                            Row {
                                visible: widgetRow.isOn
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Repeater {
                                    model: [1, 2, 3]
                                    Chip {
                                        required property int modelData
                                        compact: true
                                        text: modelData + "×1"
                                        selected: widgetRow.curSpan === modelData
                                        onClicked: Config.setWidgetSpan(widgetRow.modelData.id, modelData)
                                    }
                                }
                            }

                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                IconButton {
                                    icon: "chevronUp"
                                    iconSize: 14
                                    enabled: widgetRow.index > 0
                                    opacity: enabled ? 1 : 0.35
                                    onClicked: {
                                        const allIds = Widgets.orderedAvailable.map(w => w.id);
                                        Config.moveWidget(widgetRow.modelData.id, -1, allIds);
                                    }
                                }
                                IconButton {
                                    icon: "chevronDown"
                                    iconSize: 14
                                    enabled: widgetRow.index < Widgets.orderedAvailable.length - 1
                                    opacity: enabled ? 1 : 0.35
                                    onClicked: {
                                        const allIds = Widgets.orderedAvailable.map(w => w.id);
                                        Config.moveWidget(widgetRow.modelData.id, 1, allIds);
                                    }
                                }
                            }

                            Item {
                                width: 40
                                height: 24
                                anchors.verticalCenter: parent.verticalCenter
                                Switch {
                                    anchors.centerIn: parent
                                    checked: widgetRow.isOn
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: Config.setWidget(widgetRow.modelData.id, !widgetRow.isOn)
                                }
                            }
                        }
                    }
                }
            }

            Section {
                title: "实验性功能"
                description: "仍在打磨中的功能，可能存在不完善之处"
                ToggleRow {
                    title: "拖拽合并为九宫格分组"
                    subtitle: "把一个固定图标拖到另一个图标上停留片刻，松手即合并"
                    icon: "apps"
                    checked: Config.experimentalGroups
                    onToggled: on => Config.set("experimentalGroups", on)
                }
                RowBase {
                    readonly property int groupCount: Object.keys(Config.appGroups || ({})).length
                    visible: groupCount > 0
                    title: "已有 " + groupCount + " 个分组"
                    subtitle: "关闭实验功能后分组仍会保留；可在分组上右键解散"
                    icon: "box"
                    PanelButton {
                        compact: true
                        variant: "danger"
                        text: "全部解散"
                        onClicked: {
                            const keys = Object.keys(Config.appGroups || ({}));
                            for (let i = 0; i < keys.length; i++)
                                Config.dissolveGroup("__grp__:" + keys[i]);
                            Config.toast("已解散全部分组");
                        }
                    }
                }
            }

            Section {
                visible: (Config.hiddenApps || []).length > 0
                title: "已隐藏的应用"
                description: "在应用启动器中隐藏的项目不会出现在全部或搜索列表中"
                actionText: "全部恢复"
                actionIcon: "refresh"
                onAction: {
                    Config.clearHiddenApps();
                    Config.toast("已在启动器恢复全部隐藏应用");
                }
                Repeater {
                    model: Config.hiddenApps || []
                    RowBase {
                        id: hiddenRow
                        required property string modelData
                        readonly property var entry: DesktopEntries.byId(modelData) || Favorites.lookup(modelData) || Tasks.resolveEntry(modelData)
                        title: entry && entry.name ? String(entry.name) : modelData
                        subtitle: modelData
                        icon: "apps"
                        PanelButton {
                            compact: true
                            variant: "ghost"
                            text: "恢复"
                            onClicked: {
                                Config.unhideApp(hiddenRow.modelData);
                                Config.toast("已在启动器恢复显示");
                            }
                        }
                    }
                }
            }

            Section {
                title: "固定的应用"
                RowBase {
                    title: Config.pinsCustom ? "已自定义排序" : "同步自 Kickoff 收藏"
                    subtitle: Config.pinsCustom
                        ? "拖拽、固定或移除后生成的独立列表，共 " + Config.listPins().filter(id => !Config.isSeparator(id)).length + " 个应用"
                        : "在开始菜单收藏的应用会自动出现在程序坞"
                    icon: "pin"
                    PanelButton {
                        visible: Config.pinsCustom
                        compact: true
                        icon: "refresh"
                        text: "恢复同步"
                        onClicked: {
                            Config.resetPins();
                            Config.toast("已恢复与 Kickoff 收藏同步");
                        }
                    }
                }
            }
        }
    }

    Component {
        id: aboutPage
        Page {
            Rectangle {
                width: parent.width
                height: 96
                radius: 16
                color: Theme.cardBg
                border.width: 1
                border.color: Theme.cardBorder
                clip: true

                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    opacity: Theme.glassLight ? 0.10 : 0.16
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.accent }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }

                DockMark {
                    x: 20
                    anchors.verticalCenter: parent.verticalCenter
                    size: 54
                }
                Column {
                    x: 90
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 110
                    spacing: 4
                    Label {
                        text: "Future Dock"
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                    }
                    Label {
                        text: "为 KDE Plasma Wayland 打造的 macOS 风格程序坞"
                        color: Theme.textMuted
                        font.pixelSize: 12
                    }
                    Label {
                        width: parent.width
                        elide: Text.ElideMiddle
                        text: Quickshell.statePath("config.json")
                        color: Theme.textMuted
                        font.pixelSize: 11
                        opacity: 0.8
                    }
                }
            }

            Section {
                title: "配置备份"
                RowBase {
                    title: "导出配置"
                    subtitle: "把所有设置、固定应用与文件夹保存为 JSON"
                    icon: "download"
                    PanelButton {
                        compact: true
                        text: "导出…"
                        onClicked: Config.exportConfig()
                    }
                }
                RowBase {
                    title: "导入配置"
                    subtitle: "从 JSON 文件恢复，立即生效"
                    icon: "upload"
                    PanelButton {
                        compact: true
                        text: "导入…"
                        onClicked: Config.importConfig()
                    }
                }
            }

            Section {
                title: "全局快捷键"
                description: "在「系统设置 → 键盘 → 快捷键」中添加命令，即可用键盘呼出程序坞功能"
                Repeater {
                    model: [
                        { title: "打开应用启动器", action: "launcher", icon: "apps" },
                        { title: "打开程序坞设置", action: "settings", icon: "sliders" },
                        { title: "临时显示程序坞", action: "reveal", icon: "eye" },
                        { title: "激活第 1 个固定应用（支持 slot 1~9）", action: "slot 1", icon: "rocket" }
                    ]
                    RowBase {
                        id: ipcRow
                        required property var modelData
                        readonly property string command: "qs -p " + panel.configDir + " ipc call dock " + modelData.action
                        title: modelData.title
                        subtitle: "… ipc call dock " + modelData.action
                        icon: modelData.icon
                        PanelButton {
                            compact: true
                            icon: "terminal"
                            text: "复制命令"
                            onClicked: panel.copyText(ipcRow.command)
                        }
                    }
                }
            }

            Section {
                title: "重置"
                RowBase {
                    id: resetRow
                    property bool armed: false
                    title: "恢复默认设置"
                    subtitle: armed ? "再次点击确认 · 固定的应用与文件夹也会被清空" : "所有外观与行为恢复为出厂值"
                    icon: "reset"
                    PanelButton {
                        compact: true
                        variant: resetRow.armed ? "dangerSolid" : "danger"
                        text: resetRow.armed ? "确认恢复" : "恢复默认"
                        onClicked: {
                            if (!resetRow.armed) {
                                resetRow.armed = true;
                                disarm.restart();
                                return;
                            }
                            resetRow.armed = false;
                            Config.reset();
                            Config.toast("已恢复默认设置");
                        }
                    }
                    Timer {
                        id: disarm
                        interval: 3500
                        onTriggered: resetRow.armed = false
                    }
                }
            }
        }
    }

    // ═══════════════════════ Building blocks ═══════════════════════

    component Label: Text {
        color: Theme.text
        font.family: Theme.uiFont
        font.pixelSize: 13
        font.hintingPreference: Font.PreferNoHinting
        renderType: Text.QtRendering
    }

    component Page: Flickable {
        id: pg
        default property alias body: pgCol.data
        contentWidth: width
        contentHeight: pgCol.implicitHeight + 44
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        interactive: contentHeight > height

        SmoothWheel { flick: pg }

        Column {
            id: pgCol
            x: 24
            y: 18
            width: pg.width - 48
            spacing: 22
        }

        Rectangle {
            visible: pg.contentHeight > pg.height + 2
            parent: pg
            x: pg.width - 7
            width: 3
            radius: 1.5
            y: 6 + (pg.height - 12 - height) * (pg.contentY / Math.max(1, pg.contentHeight - pg.height))
            height: Math.max(28, (pg.height - 12) * pg.height / Math.max(1, pg.contentHeight))
            color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(1, 1, 1, 0.24)
            opacity: pg.moving ? 0.9 : 0.35
            Behavior on opacity { NumberAnimation { duration: 200 } }
        }
    }

    component Section: Column {
        id: sec
        property string title: ""
        property string description: ""
        property string actionText: ""
        property string actionIcon: ""
        signal action
        default property alias rows: secRows.data

        width: parent ? parent.width : 0
        spacing: 9

        Item {
            width: parent.width
            height: secHead.implicitHeight
            visible: sec.title !== ""

            Column {
                id: secHead
                anchors.left: parent.left
                anchors.leftMargin: 4
                anchors.right: secAction.visible ? secAction.left : parent.right
                anchors.rightMargin: 8
                spacing: 2
                Text {
                    text: sec.title
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
                Text {
                    visible: sec.description !== ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: sec.description
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }

            PanelButton {
                id: secAction
                visible: sec.actionText !== ""
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                compact: true
                variant: "ghost"
                icon: sec.actionIcon
                text: sec.actionText
                onClicked: sec.action()
            }
        }

        Rectangle {
            width: parent.width
            height: secRows.implicitHeight
            radius: 14
            color: Theme.cardBg
            border.width: 1
            border.color: Theme.cardBorder

            Column {
                id: secRows
                width: parent.width
            }
        }
    }

    component RowBase: Item {
        id: rb
        property string title: ""
        property string subtitle: ""
        property string icon: ""
        property bool clickable: false
        signal rowClicked
        default property alias trailing: rbSlot.data
        readonly property bool lead: {
            if (!parent)
                return true;
            const kids = parent.children;
            for (let i = 0; i < kids.length; i++) {
                const k = kids[i];
                if (!k.visible || k.height <= 0)
                    continue;
                return k === rb;
            }
            return true;
        }

        width: parent ? parent.width : 0
        height: subtitle !== "" ? 60 : 48
        opacity: enabled ? 1 : 0.45
        Behavior on opacity { NumberAnimation { duration: 140 } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 10
            color: Theme.cardHover
            opacity: rb.clickable && rbHover.hovered ? 0.7 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        HoverHandler {
            id: rbHover
            enabled: rb.clickable && rb.enabled
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            enabled: rb.clickable && rb.enabled
            onTapped: rb.rowClicked()
        }

        Rectangle {
            visible: !rb.lead
            x: rb.icon !== "" ? 52 : 16
            width: parent.width - x - 16
            height: 1
            color: Theme.hairline
        }

        Rectangle {
            id: rbIcon
            visible: rb.icon !== ""
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 8
            color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.12 : 0.18)
            Glyph {
                anchors.centerIn: parent
                name: rb.icon
                size: 15
                color: Theme.accent
            }
        }

        Column {
            anchors.left: parent.left
            anchors.leftMargin: rb.icon !== "" ? 52 : 16
            anchors.right: rbSlot.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Text {
                width: parent.width
                elide: Text.ElideRight
                text: rb.title
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                visible: rb.subtitle !== ""
                width: parent.width
                elide: Text.ElideRight
                text: rb.subtitle
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Item {
            id: rbSlot
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: childrenRect.width
            height: Math.max(24, childrenRect.height)
        }
    }

    component ToggleRow: RowBase {
        id: tr
        property bool checked: false
        signal toggled(bool on)
        clickable: true
        onRowClicked: tr.toggled(!tr.checked)

        Switch {
            checked: tr.checked
        }
    }

    component SliderRow: RowBase {
        id: sr
        property real from: 0
        property real to: 1
        property real step: 1
        property int decimals: 0
        property real value: 0
        property string valueText: ""
        signal moved(real next)

        Row {
            spacing: 10
            Slider {
                anchors.verticalCenter: parent.verticalCenter
                from: sr.from
                to: sr.to
                step: sr.step
                decimals: sr.decimals
                value: sr.value
                enabled: sr.enabled
                onMoved: next => sr.moved(next)
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(52, srVal.implicitWidth + 14)
                height: 24
                radius: 7
                color: Theme.pillBg
                border.width: 1
                border.color: Theme.pillBorder
                Text {
                    id: srVal
                    anchors.centerIn: parent
                    text: sr.valueText
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    font.features: ({ "tnum": 1 })
                    font.hintingPreference: Font.PreferNoHinting
                    renderType: Text.QtRendering
                }
            }
        }
    }

    component ChoiceRow: Item {
        id: cr
        property string title: ""
        property string subtitle: ""
        property var keys: []
        property var labels: []
        property string currentValue: ""
        property bool stacked: false
        property int segWidth: 220
        signal picked(string next)
        readonly property bool lead: {
            if (!parent)
                return true;
            const kids = parent.children;
            for (let i = 0; i < kids.length; i++) {
                const k = kids[i];
                if (!k.visible || k.height <= 0)
                    continue;
                return k === cr;
            }
            return true;
        }

        width: parent ? parent.width : 0
        height: stacked ? (subtitle !== "" ? 104 : 82) : (subtitle !== "" ? 60 : 48)
        opacity: enabled ? 1 : 0.45
        Behavior on opacity { NumberAnimation { duration: 140 } }

        Rectangle {
            visible: !cr.lead
            x: 16
            width: parent.width - 32
            height: 1
            color: Theme.hairline
        }

        Column {
            x: 16
            y: cr.stacked ? 13 : (cr.height - height) / 2
            width: cr.stacked ? cr.width - 32 : cr.width - cr.segWidth - 46
            spacing: 3
            Text {
                text: cr.title
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                visible: cr.subtitle !== ""
                width: parent.width
                elide: Text.ElideRight
                text: cr.subtitle
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        Segmented {
            x: cr.stacked ? 16 : cr.width - width - 14
            y: cr.stacked ? cr.height - height - 13 : (cr.height - height) / 2
            width: cr.stacked ? cr.width - 32 : cr.segWidth
            keys: cr.keys
            labels: cr.labels
            currentValue: cr.currentValue
            enabled: cr.enabled
            onPicked: next => cr.picked(next)
        }
    }

    component RadioRow: Item {
        id: rr
        property string title: ""
        property string subtitle: ""
        property bool checked: false
        signal clicked
        readonly property bool lead: {
            if (!parent)
                return true;
            const kids = parent.children;
            for (let i = 0; i < kids.length; i++) {
                const k = kids[i];
                if (!k.visible || k.height <= 0)
                    continue;
                return k === rr;
            }
            return true;
        }

        width: parent ? parent.width : 0
        height: 56

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 10
            color: Theme.cardHover
            opacity: rrHover.hovered && !rr.checked ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 120 } }
        }
        Rectangle {
            visible: !rr.lead
            x: 48
            width: parent.width - 64
            height: 1
            color: Theme.hairline
        }

        Rectangle {
            x: 16
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            radius: 10
            color: rr.checked ? Theme.accent : "transparent"
            border.width: rr.checked ? 0 : 1.5
            border.color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(1, 1, 1, 0.3)
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                anchors.centerIn: parent
                width: rr.checked ? 8 : 0
                height: width
                radius: width / 2
                color: "white"
                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }
            }
        }

        Column {
            x: 48
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 64
            spacing: 3
            Text {
                text: rr.title
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: rr.checked ? Font.DemiBold : Font.Normal
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
            Text {
                text: rr.subtitle
                color: Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        HoverHandler {
            id: rrHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler { onTapped: rr.clicked() }
    }

    // Padded grid inside a section card. Children read `parent.cellW`.
    component CardGrid: Item {
        id: cg
        property int columns: 4
        default property alias cells: cgGrid.data
        width: parent ? parent.width : 0
        height: cgGrid.implicitHeight + 28

        Grid {
            id: cgGrid
            readonly property real cellW: (width - (cg.columns - 1) * spacing) / cg.columns
            x: 14
            y: 14
            width: cg.width - 28
            columns: cg.columns
            spacing: 10
        }
    }

    component PickCard: Item {
        id: pc
        property bool selected: false
        property string label: ""
        property string icon: ""
        property real previewH: 64
        default property alias preview: pcPreview.data
        signal clicked
        readonly property bool hot: pcHover.hovered

        height: previewH + 28

        Rectangle {
            id: pcFrame
            width: parent.width
            height: pc.previewH
            radius: 12
            color: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.03) : Qt.rgba(1, 1, 1, 0.03)
            border.width: pc.selected ? 2 : 1
            border.color: pc.selected ? Theme.accent : (pc.hot ? Theme.cardHoverBorder : Theme.cardBorder)
            scale: pcTap.pressed ? 0.97 : 1
            Behavior on border.color { ColorAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 100; easing.type: Easing.OutCubic } }

            Item {
                id: pcClip
                anchors.fill: parent
                anchors.margins: pc.selected ? 2 : 1
                layer.enabled: pc.visible && pc.width > 4 && pc.height > 4
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: pcMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }
                Item {
                    id: pcPreview
                    anchors.fill: parent
                }
            }
            Rectangle {
                id: pcMask
                anchors.fill: pcClip
                radius: pcFrame.radius - (pc.selected ? 2 : 1)
                visible: false
                layer.enabled: pcClip.layer.enabled
            }

            Rectangle {
                visible: pc.selected
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 6
                width: 18
                height: 18
                radius: 9
                color: Theme.accent
                border.width: 1.5
                border.color: "white"
                Glyph {
                    anchors.centerIn: parent
                    name: "check"
                    size: 11
                    weight: 2.4
                    color: "white"
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 3
            spacing: 5
            Glyph {
                visible: pc.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: pc.icon
                size: 13
                color: pc.selected ? Theme.accent : Theme.textMuted
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: pc.label
                color: pc.selected ? Theme.text : Theme.textMuted
                font.family: Theme.uiFont
                font.pixelSize: 12
                font.weight: pc.selected ? Font.DemiBold : Font.Normal
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        HoverHandler {
            id: pcHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler {
            id: pcTap
            onTapped: pc.clicked()
        }
    }

    component Chip: Rectangle {
        id: ch
        property string text: ""
        property string icon: ""
        property bool selected: false
        property bool compact: false
        signal clicked
        readonly property bool hot: chHover.hovered

        height: compact ? 26 : 30
        width: chRow.implicitWidth + (compact ? 16 : 22)
        radius: height / 2
        color: selected
            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.14 : 0.22)
            : (hot ? Theme.pillHover : Theme.pillBg)
        border.width: 1
        border.color: selected ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Theme.pillBorder
        Behavior on color { ColorAnimation { duration: 130 } }

        Row {
            id: chRow
            anchors.centerIn: parent
            spacing: 5
            Glyph {
                visible: ch.icon !== ""
                anchors.verticalCenter: parent.verticalCenter
                name: ch.icon
                size: ch.compact ? 12 : 13
                weight: 1.9
                color: ch.selected ? Theme.accent : Theme.textMuted
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: ch.text
                color: ch.selected ? Theme.text : Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.82)
                font.family: Theme.uiFont
                font.pixelSize: ch.compact ? 11.5 : 12
                font.weight: ch.selected ? Font.Medium : Font.Normal
                font.hintingPreference: Font.PreferNoHinting
                renderType: Text.QtRendering
            }
        }

        HoverHandler {
            id: chHover
            cursorShape: Qt.PointingHandCursor
        }
        TapHandler { onTapped: ch.clicked() }
    }

    component Segmented: Rectangle {
        id: seg
        property var keys: []
        property var labels: []
        property string currentValue: ""
        signal picked(string next)
        readonly property int count: Math.max(1, keys.length)
        readonly property int cur: keys.indexOf(currentValue)
        readonly property real cellW: (width - 6) / count
        readonly property real targetX: seg.cur >= 0 ? (seg.cur * seg.cellW) : 0
        readonly property color pillFill: Theme.glassLight ? "white" : Qt.rgba(1, 1, 1, 0.16)
        readonly property color pillRim: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.08) : Qt.rgba(1, 1, 1, 0.14)

        height: 32
        radius: 10
        color: Theme.track

        property real leadX: targetX
        property real leadVel: 0
        property real trailX: targetX
        property real trailVel: 0
        property bool moving: false
        property bool settledLayout: false
        property bool gooKeepAlive: false

        Timer {
            id: segGooIdle
            interval: 2500
            repeat: false
            onTriggered: seg.gooKeepAlive = false
        }

        HoverHandler {
            id: segOuterHover
            onHoveredChanged: {
                if (hovered) {
                    seg.gooKeepAlive = true;
                    segGooIdle.stop();
                } else if (!seg.moving) {
                    segGooIdle.restart();
                }
            }
        }

        onMovingChanged: {
            if (moving) {
                gooKeepAlive = true;
                segGooIdle.stop();
            } else if (!segOuterHover.hovered) {
                segGooIdle.restart();
            }
        }

        onTargetXChanged: {
            if (!settledLayout || width <= 12 || cur < 0) {
                leadX = targetX;
                trailX = targetX;
                moving = false;
                return;
            }
            moving = true;
        }
        onWidthChanged: {
            if (width > 12 && !settledLayout) {
                leadX = targetX;
                trailX = targetX;
                moving = false;
                settledLayout = true;
            } else if (!moving) {
                leadX = targetX;
                trailX = targetX;
            }
        }

        FrameAnimation {
            running: seg.moving
            onTriggered: {
                const dt = Math.min(0.032, Math.max(0.001, frameTime));
                const tx = seg.targetX;

                const aLead = (tx - seg.leadX) * 340.0 - seg.leadVel * 27.5;
                seg.leadVel += aLead * dt;
                seg.leadX += seg.leadVel * dt;

                const aTrail = (tx - seg.trailX) * 200.0 - seg.trailVel * 22.0;
                seg.trailVel += aTrail * dt;
                seg.trailX += seg.trailVel * dt;

                if (Math.abs(tx - seg.leadX) < 0.25 && Math.abs(seg.leadVel) < 1.0
                    && Math.abs(tx - seg.trailX) < 0.25 && Math.abs(seg.trailVel) < 1.0) {
                    seg.leadX = tx;
                    seg.trailX = tx;
                    seg.leadVel = 0;
                    seg.trailVel = 0;
                    seg.moving = false;
                }
            }
        }

        Rectangle {
            visible: seg.cur >= 0 && !seg.moving
            x: 3 + seg.targetX
            y: 3
            width: seg.cellW
            height: seg.height - 6
            radius: 8
            color: seg.pillFill
            border.width: 1
            border.color: seg.pillRim
        }

        Loader {
            id: segGooLoader
            x: -5
            y: -5
            width: seg.width + 10
            height: seg.height + 10
            active: seg.settledLayout && seg.width > 12 && seg.cellW > 6
                && (seg.moving || segOuterHover.hovered || seg.gooKeepAlive)

            sourceComponent: Item {
                id: segGooItem
                width: segGooLoader.width
                height: segGooLoader.height
                visible: seg.cur >= 0 && seg.moving

                Item {
                    id: rawBlobs
                    anchors.fill: parent
                    Rectangle {
                        x: 8 + seg.leadX + 1.4
                        y: 8 + 1.4
                        width: Math.max(8, seg.cellW - 2.8)
                        height: Math.max(8, seg.height - 6 - 2.8)
                        radius: 6.5
                        color: "#ffffff"
                    }
                    Rectangle {
                        readonly property real shrink: Math.min(4, Math.abs(seg.leadX - seg.trailX) * 0.08)
                        x: 8 + seg.trailX + 1.4 + shrink * 0.5
                        y: 8 + 1.4 + shrink * 0.5
                        width: Math.max(12, seg.cellW - 2.8 - shrink)
                        height: Math.max(6, seg.height - 6 - 2.8 - shrink)
                        radius: height * 0.5
                        color: "#ffffff"
                    }
                }
                ShaderEffectSource { id: rawSrc; width: segGooItem.width; height: segGooItem.height; sourceItem: rawBlobs; hideSource: true; live: segGooItem.visible; visible: false }
                GaussianBlur { id: blurGoo; anchors.fill: parent; source: rawSrc; radius: 12; samples: 21; deviation: 4.0 }
                ShaderEffectSource { id: blurSrc; width: segGooItem.width; height: segGooItem.height; sourceItem: blurGoo; hideSource: true; live: segGooItem.visible; visible: false }
                Rectangle { id: rimR; anchors.fill: parent; color: seg.pillRim }
                ShaderEffectSource { id: rimS; width: segGooItem.width; height: segGooItem.height; sourceItem: rimR; hideSource: true; live: segGooItem.visible; visible: false }
                Rectangle { id: fillR; anchors.fill: parent; color: seg.pillFill }
                ShaderEffectSource { id: fillS; width: segGooItem.width; height: segGooItem.height; sourceItem: fillR; hideSource: true; live: segGooItem.visible; visible: false }
                ThresholdMask { anchors.fill: parent; source: rimS; maskSource: blurSrc; threshold: 0.35; spread: 0.02 }
                ThresholdMask { anchors.fill: parent; source: fillS; maskSource: blurSrc; threshold: 0.40; spread: 0.02 }
            }
        }

        Row {
            x: 3
            y: 3
            Repeater {
                model: seg.keys.length
                Item {
                    id: segCell
                    required property int index
                    readonly property bool active: seg.cur === index
                    width: seg.cellW
                    height: seg.height - 6

                    Text {
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 8)
                        elide: Text.ElideRight
                        text: seg.labels[segCell.index] || seg.keys[segCell.index]
                        color: segCell.active ? Theme.text : (segHover.hovered ? Theme.text : Theme.textMuted)
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: segCell.active ? Font.DemiBold : Font.Normal
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                    HoverHandler {
                        id: segHover
                        enabled: seg.enabled
                        cursorShape: Qt.PointingHandCursor
                    }
                    TapHandler {
                        enabled: seg.enabled
                        onTapped: seg.picked(seg.keys[segCell.index])
                    }
                }
            }
        }
    }

    component Switch: Item {
        id: sw
        property bool checked: false
        width: 40
        height: 24

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: sw.checked ? Theme.accent : Theme.track
            border.width: sw.checked ? 0 : 1
            border.color: Theme.pillBorder
            Behavior on color { ColorAnimation { duration: 160 } }
        }
        Rectangle {
            width: 20
            height: 20
            radius: 10
            y: 2
            x: sw.checked ? sw.width - width - 2 : 2
            color: Theme.knob
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.12)
            Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
        }
    }

    component Slider: Item {
        id: sl
        property real from: 0
        property real to: 1
        property real value: 0
        property real step: 1
        property int decimals: 0
        signal moved(real next)
        width: 168
        height: 28

        readonly property real span: Math.max(1, width - 18)
        readonly property real frac: Math.max(0, Math.min(1, (value - from) / Math.max(0.0001, to - from)))
        readonly property real knobX: frac * span

        property real tailKnobX: knobX
        property real tailVel: 0
        property bool gooMoving: false
        property bool gooKeepAlive: false
        readonly property real lagDelta: knobX - tailKnobX
        readonly property bool showGoo: slArea.pressed || Math.abs(lagDelta) > 0.7

        Timer {
            id: knobGooIdle
            interval: 2500
            repeat: false
            onTriggered: sl.gooKeepAlive = false
        }

        onShowGooChanged: {
            if (showGoo) {
                gooKeepAlive = true;
                knobGooIdle.stop();
            } else if (!slHover.hovered) {
                knobGooIdle.restart();
            }
        }

        onKnobXChanged: {
            if (width <= 18) {
                tailKnobX = knobX;
                return;
            }
            if (Math.abs(knobX - tailKnobX) > 0.5)
                gooMoving = true;
        }
        onWidthChanged: {
            if (!slArea.pressed && !gooMoving)
                tailKnobX = knobX;
        }

        FrameAnimation {
            running: sl.gooMoving || slArea.pressed
            onTriggered: {
                const dt = Math.min(0.032, Math.max(0.001, frameTime));
                const a = (sl.knobX - sl.tailKnobX) * 200.0 - sl.tailVel * 20.5;
                sl.tailVel += a * dt;
                sl.tailKnobX += sl.tailVel * dt;
                if (!slArea.pressed && Math.abs(sl.knobX - sl.tailKnobX) < 0.25 && Math.abs(sl.tailVel) < 1.0) {
                    sl.tailKnobX = sl.knobX;
                    sl.tailVel = 0;
                    sl.gooMoving = false;
                }
            }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 2
            width: parent.width - 4
            height: 4
            radius: 2
            color: Theme.track
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: 2
            width: Math.max(4, sl.knobX + 9 - 2)
            height: 4
            radius: 2
            color: Theme.accent
        }

        // Static crisp knob when at rest
        Rectangle {
            visible: !sl.showGoo
            width: 18
            height: 18
            radius: 9
            y: (parent.height - height) / 2
            x: sl.knobX
            scale: slHover.hovered && sl.enabled ? 1.12 : 1.0
            color: Theme.knob
            border.width: 0.5
            border.color: Qt.rgba(0, 0, 0, 0.16)
            Behavior on scale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        }

        // GPU liquid-gooey Move droplet knob (pre-warmed once; 0 blink & 0 idle GPU cost)
        Loader {
            id: knobGooLoader
            x: -10
            y: -8
            width: sl.width + 20
            height: sl.height + 16
            active: sl.width > 24 && (sl.showGoo || slHover.hovered || slArea.pressed || sl.gooKeepAlive)

            sourceComponent: Item {
                id: knobGoo
                width: knobGooLoader.width
                height: knobGooLoader.height
                visible: sl.showGoo

                readonly property real stretchW: Math.min(18, Math.abs(sl.lagDelta) * 0.48)
                readonly property real leadCx: 10 + sl.knobX + 9
                readonly property real lagCx: 10 + (sl.knobX * 0.30 + sl.tailKnobX * 0.70) + 9
                readonly property real midY: height * 0.5

                Item {
                    id: rawKnobBlobs
                    anchors.fill: parent
                    Rectangle {
                        readonly property real w: 15 + knobGoo.stretchW
                        readonly property real h: slArea.pressed ? 17 : 15
                        x: knobGoo.leadCx - w * 0.5
                        y: knobGoo.midY - h * 0.5
                        width: w
                        height: h
                        radius: h * 0.5
                        color: "#ffffff"
                    }
                    Rectangle {
                        readonly property real d: Math.max(9, Math.min(14, 10 + Math.abs(sl.lagDelta) * 0.12))
                        x: knobGoo.lagCx - d * 0.5
                        y: knobGoo.midY - d * 0.5
                        width: d
                        height: d
                        radius: d * 0.5
                        color: "#ffffff"
                    }
                }
                ShaderEffectSource { id: rkSrc; width: knobGoo.width; height: knobGoo.height; sourceItem: rawKnobBlobs; hideSource: true; live: knobGoo.visible; visible: false }
                GaussianBlur { id: kBlur; anchors.fill: parent; source: rkSrc; radius: 12; samples: 21; deviation: 4.0 }
                ShaderEffectSource { id: kbSrc; width: knobGoo.width; height: knobGoo.height; sourceItem: kBlur; hideSource: true; live: knobGoo.visible; visible: false }
                Rectangle { id: kRim; anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.18) }
                ShaderEffectSource { id: krSrc; width: knobGoo.width; height: knobGoo.height; sourceItem: kRim; hideSource: true; live: knobGoo.visible; visible: false }
                Rectangle { id: kFill; anchors.fill: parent; color: Theme.knob }
                ShaderEffectSource { id: kfSrc; width: knobGoo.width; height: knobGoo.height; sourceItem: kFill; hideSource: true; live: knobGoo.visible; visible: false }
                ThresholdMask { anchors.fill: parent; source: krSrc; maskSource: kbSrc; threshold: 0.35; spread: 0.02 }
                ThresholdMask { anchors.fill: parent; source: kfSrc; maskSource: kbSrc; threshold: 0.40; spread: 0.02 }
            }
        }

        HoverHandler {
            id: slHover
            enabled: sl.enabled
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (hovered) {
                    sl.gooKeepAlive = true;
                    knobGooIdle.stop();
                } else if (!sl.showGoo) {
                    knobGooIdle.restart();
                }
            }
        }

        MouseArea {
            id: slArea
            anchors.fill: parent
            anchors.margins: -6
            enabled: sl.enabled
            preventStealing: true
            function pick(x) {
                const t = Math.max(0, Math.min(1, (x - 6 - 9) / sl.span));
                let next = sl.from + t * (sl.to - sl.from);
                if (sl.step > 0)
                    next = Math.round(next / sl.step) * sl.step;
                next = Math.max(sl.from, Math.min(sl.to, next));
                const p = Math.pow(10, sl.decimals);
                next = Math.round(next * p) / p;
                if (next !== sl.value)
                    sl.moved(next);
            }
            onPressed: mouse => pick(mouse.x)
            onPositionChanged: mouse => { if (pressed) pick(mouse.x); }
        }
    }

    component ShapeOutline: Shape {
        id: so
        property color fillColor: "transparent"
        property string path: ""
        preferredRendererType: Shape.CurveRenderer
        antialiasing: true
        ShapePath {
            strokeColor: "transparent"
            fillColor: so.fillColor
            PathSvg { path: so.path || "M0 0" }
        }
    }
}
