import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../theme"
import "../services"
import "../components"

Item {
    id: vdRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    property string searchQuery: ""
    property int selectedWinIndex: 0

    readonly property real preferredWidth: Math.min(
        (vdRoot.screen ? vdRoot.screen.width : 1280) - ThemeState.sc(96),
        ThemeState.sc(604)
    )
    readonly property real preferredHeight: Math.min(
        (vdRoot.screen ? vdRoot.screen.height : 800) - ThemeState.sc(72),
        Math.max(ThemeState.sc(268), mainCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(32)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    function activateFocus() {
        searchInput.forceActiveFocus();
    }

    readonly property var desktopNameMap: {
        const list = SystemServices.virtualDesktops || [];
        const m = ({});
        for (let i = 0; i < list.length; i++)
            m[list[i].id] = list[i].name;
        return m;
    }

    readonly property var filteredWindows: {
        SystemServices.tasksRevision;
        const all = SystemServices.windowList || [];
        const q = vdRoot.searchQuery.trim().toLowerCase();
        const curId = SystemServices.currentDesktopId;
        const names = vdRoot.desktopNameMap;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const w = all[i];
            if (!w || w.hidden)
                continue;
            if (q === "" && !SystemServices.isWindowOnDesktop(w, curId))
                continue;
            if (q !== "") {
                const hay = ((w.title || "") + " " + (w.appName || "") + " " + (w.appId || "")).toLowerCase();
                if (hay.indexOf(q) === -1)
                    continue;
            }
            let deskId = curId;
            let deskLabel = "全部桌面";
            if (!w.onAllDesktops && w.desktops && w.desktops.length > 0) {
                deskId = String(w.desktops[0]);
                deskLabel = names[deskId] || "桌面";
            } else if (!w.onAllDesktops) {
                deskLabel = SystemServices.currentDesktopName;
            }
            out.push({
                key: w.key,
                title: w.title || w.appName,
                appName: w.appName || "",
                active: w.active,
                minimized: w.minimized,
                desktopId: deskId,
                desktopLabel: deskLabel
            });
        }
        return out.slice(0, 4);
    }

    function windowsForDesktop(desktopId) {
        SystemServices.tasksRevision;
        const all = SystemServices.windowList || [];
        const scr = vdRoot.screen;
        const sw = scr ? Math.max(1, scr.width) : 1920;
        const sh = scr ? Math.max(1, scr.height) : 1080;
        const sx = scr ? scr.x : 0;
        const sy = scr ? scr.y : 0;
        const out = [];
        for (let i = 0; i < all.length; i++) {
            const w = all[i];
            if (!w || w.minimized || w.hidden || !SystemServices.isWindowOnDesktop(w, desktopId))
                continue;
            const g = w.geom || { x: 0, y: 0, w: 0, h: 0 };
            const sg = (w.screenGeom && w.screenGeom.w > 0 && w.screenGeom.h > 0)
                ? w.screenGeom
                : { x: sx, y: sy, w: sw, h: sh };
            const nx = Math.max(0.03, Math.min(0.86, (g.x - sg.x) / Math.max(1, sg.w)));
            const ny = Math.max(0.05, Math.min(0.82, (g.y - sg.y) / Math.max(1, sg.h)));
            const nw = w.maximized ? 0.90 : Math.max(0.18, Math.min(0.92 - nx, (g.w > 0 ? g.w : sg.w * 0.55) / Math.max(1, sg.w)));
            const nh = w.maximized ? 0.84 : Math.max(0.22, Math.min(0.90 - ny, (g.h > 0 ? g.h : sg.h * 0.55) / Math.max(1, sg.h)));
            out.push({
                nx: w.maximized ? 0.05 : nx,
                ny: w.maximized ? 0.08 : ny,
                nw: nw,
                nh: nh,
                active: w.active
            });
            if (out.length >= 5)
                break;
        }
        return out;
    }

    onIsOpenChanged: {
        if (isOpen) {
            searchQuery = "";
            searchInput.text = "";
            selectedWinIndex = 0;
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            searchQuery = "";
            searchInput.text = "";
            selectedWinIndex = 0;
            Qt.callLater(() => searchInput.forceActiveFocus());
        }
    }

    ColumnLayout {
        id: mainCol
        anchors.fill: parent
        anchors.margins: ThemeState.sc(14)
        spacing: ThemeState.sc(10)

                // 1. M3 Expressive Hero Header Card (R1 = 18, P1 = 8 => inner R2 = 10)
                Rectangle {
                    Layout.fillWidth: true
                    height: ThemeState.sc(52)
                    radius: ThemeState.sc(18)
                    color: ThemeState.tileBg

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: ThemeState.sc(8)
                        spacing: ThemeState.sc(8)

                        Rectangle {
                            width: ThemeState.sc(36)
                            height: ThemeState.sc(36)
                            radius: ThemeState.sc(10)
                            color: ThemeState.m3primaryContainer

                            Md3Icon {
                                anchors.centerIn: parent
                                name: "space_dashboard"
                                size: ThemeState.sc(19)
                                fill: 1.0
                                color: ThemeState.m3onPrimaryContainer
                            }
                        }

                        ColumnLayout {
                            spacing: 0
                            RowLayout {
                                spacing: ThemeState.sc(6)
                                Text {
                                    text: "虚拟桌面"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(14)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSurface
                                }
                                Rectangle {
                                    height: ThemeState.sc(18)
                                    implicitWidth: curChipTxt.implicitWidth + ThemeState.sc(12)
                                    radius: height / 2
                                    color: ThemeState.m3primary

                                    Text {
                                        id: curChipTxt
                                        anchors.centerIn: parent
                                        text: SystemServices.currentDesktopName + " · " + SystemServices.currentDesktopNumber + "/" + SystemServices.virtualDesktopCount
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(10)
                                        font.weight: Font.Bold
                                        color: ThemeState.m3onPrimary
                                    }
                                }
                            }
                            Text {
                                text: "滚轮悬停托盘图标可极速切屏 · 右键直达全屏概览"
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(10.5)
                                color: ThemeState.m3onSurfaceVariant
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Item {
                            height: ThemeState.sc(36)
                            implicitWidth: gridRow.implicitWidth + ThemeState.sc(18)

                            Rectangle {
                                anchors.fill: parent
                                radius: ThemeState.sc(10)
                                color: ThemeState.wellInCardBg
                            }

                            RowLayout {
                                id: gridRow
                                anchors.centerIn: parent
                                spacing: ThemeState.sc(4)

                                Md3Icon {
                                    name: "grid_view"
                                    size: ThemeState.sc(15)
                                    color: ThemeState.m3onSurface
                                }
                                Text {
                                    text: "网格"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3onSurface
                                }
                            }

                            Md3StateLayer {
                                radius: ThemeState.sc(10)
                                stateColor: ThemeState.m3onSurface
                                onClicked: SystemServices.openKWinGridView()
                            }
                        }

                        Item {
                            height: ThemeState.sc(36)
                            implicitWidth: ovRow.implicitWidth + ThemeState.sc(20)

                            Rectangle {
                                anchors.fill: parent
                                radius: ThemeState.sc(10)
                                color: ThemeState.m3primary
                            }

                            RowLayout {
                                id: ovRow
                                anchors.centerIn: parent
                                spacing: ThemeState.sc(5)

                                Md3Icon {
                                    name: "view_carousel"
                                    size: ThemeState.sc(16)
                                    fill: 1.0
                                    color: ThemeState.m3onPrimary
                                }
                                Text {
                                    text: "全屏概览"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3onPrimary
                                }
                            }

                            Md3StateLayer {
                                radius: ThemeState.sc(10)
                                stateColor: ThemeState.m3onPrimary
                                onClicked: SystemServices.openKWinOverview()
                            }
                        }
                    }
                }

                // 2. Concentric Virtual Desktop Showcase Card (R1 = 18, P1 = 8 => frame R2 = 10, inner clip R3 = 7)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: ThemeState.sc(114)
                    radius: ThemeState.sc(18)
                    color: ThemeState.tileBg

                    Flickable {
                        id: deskStrip
                        anchors.fill: parent
                        anchors.margins: ThemeState.sc(8)
                        contentWidth: stripRow.implicitWidth
                        contentHeight: height
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                    WheelHandler {
                        onWheel: event => {
                            const delta = (event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y);
                            if (deskStrip.contentWidth > deskStrip.width) {
                                deskStrip.contentX = Math.max(0, Math.min(deskStrip.contentWidth - deskStrip.width, deskStrip.contentX - delta * 0.6));
                            } else if (delta !== 0) {
                                SystemServices.cycleVirtualDesktop(delta < 0 ? 1 : -1);
                            }
                            event.accepted = true;
                        }
                    }

                    RowLayout {
                        id: stripRow
                        height: parent.height
                        spacing: ThemeState.sc(10)

                        Repeater {
                            model: SystemServices.virtualDesktops
                            delegate: Item {
                                id: deskDelegate
                                required property var modelData
                                readonly property bool isCurrent: !!modelData.current
                                readonly property var miniWins: vdRoot.windowsForDesktop(modelData.id)

                                Layout.alignment: Qt.AlignVCenter
                                implicitWidth: ThemeState.sc(108)
                                implicitHeight: ThemeState.sc(98)

                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: ThemeState.sc(5)

                                    // 16:10 Mini Desktop Preview Card (R2 = 10 concentric inside R1 = 18 - P1 = 8)
                                    Rectangle {
                                        id: thumbFrame
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: ThemeState.sc(68)
                                        radius: ThemeState.sc(10)
                                        color: deskDelegate.isCurrent ? ThemeState.m3primary : ThemeState.wellInCardBg

                                        Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                                        HoverHandler { id: deskHover }

                                        ClippingRectangle {
                                            anchors.fill: parent
                                            anchors.margins: deskDelegate.isCurrent ? ThemeState.sc(3) : 1.5
                                            radius: deskDelegate.isCurrent ? ThemeState.sc(7) : ThemeState.sc(8.5)
                                            color: ThemeState.wpBase

                                            // Live Wallpaper Thumbnail
                                            Image {
                                                anchors.fill: parent
                                                visible: ThemeState.wallpaperMode === "kde" && ThemeState.kdeWallpaperPath !== ""
                                                source: (ThemeState.wallpaperMode === "kde" && ThemeState.kdeWallpaperPath)
                                                    ? ("file://" + ThemeState.kdeWallpaperPath)
                                                    : ""
                                                sourceSize: Qt.size(220, 140)
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: true
                                                smooth: true
                                            }

                                            // MD3 Tonal Wallpaper Fallback
                                            Rectangle {
                                                anchors.fill: parent
                                                visible: ThemeState.wallpaperMode !== "kde" || ThemeState.kdeWallpaperPath === ""
                                                gradient: Gradient {
                                                    GradientStop { position: 0.0; color: ThemeState.m3primaryContainer }
                                                    GradientStop { position: 1.0; color: ThemeState.m3surfaceHigh }
                                                }
                                            }

                                            // Subtle legibility scrim
                                            Rectangle {
                                                anchors.fill: parent
                                                color: Qt.rgba(0, 0, 0, deskDelegate.isCurrent ? 0.04 : 0.14)
                                                Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }
                                            }

                                            // Live Proportional Mini Window Previews
                                            Repeater {
                                                model: deskDelegate.miniWins
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    x: Math.round(parent.width * modelData.nx)
                                                    y: Math.round(parent.height * modelData.ny)
                                                    width: Math.max(ThemeState.sc(14), Math.round(parent.width * modelData.nw))
                                                    height: Math.max(ThemeState.sc(10), Math.round(parent.height * modelData.nh))
                                                    radius: ThemeState.sc(3)
                                                    color: modelData.active
                                                        ? Qt.rgba(ThemeState.m3surface.r, ThemeState.m3surface.g, ThemeState.m3surface.b, 0.96)
                                                        : Qt.rgba(ThemeState.m3surfaceHigh.r, ThemeState.m3surfaceHigh.g, ThemeState.m3surfaceHigh.b, 0.86)
                                                    border.width: 1
                                                    border.color: modelData.active ? ThemeState.m3primary : Qt.rgba(1, 1, 1, 0.45)

                                                    Rectangle {
                                                        anchors.top: parent.top
                                                        anchors.left: parent.left
                                                        anchors.right: parent.right
                                                        height: Math.min(parent.height * 0.28, ThemeState.sc(4))
                                                        radius: ThemeState.sc(2)
                                                        color: modelData.active ? ThemeState.m3primary : ThemeState.m3outlineVariant
                                                        opacity: 0.72
                                                    }
                                                }
                                            }
                                        }

                                        Md3StateLayer {
                                            radius: thumbFrame.radius
                                            stateColor: ThemeState.m3primary
                                            onClicked: SystemServices.switchVirtualDesktop(deskDelegate.modelData.id)
                                        }

                                        // Top-Right Delete Desktop Pill (visible on hover when > 1 desktop)
                                        Rectangle {
                                            visible: SystemServices.virtualDesktopCount > 1 && (deskHover.hovered || delHover.hovered)
                                            z: 3
                                            width: ThemeState.sc(20)
                                            height: ThemeState.sc(20)
                                            radius: width / 2
                                            anchors.top: parent.top
                                            anchors.right: parent.right
                                            anchors.topMargin: ThemeState.sc(4)
                                            anchors.rightMargin: ThemeState.sc(4)
                                            color: delHover.hovered ? ThemeState.m3errorContainer : Qt.rgba(ThemeState.m3surface.r, ThemeState.m3surface.g, ThemeState.m3surface.b, 0.90)
                                            border.width: 1
                                            border.color: ThemeState.m3outlineVariant

                                            HoverHandler { id: delHover }

                                            Md3Icon {
                                                anchors.centerIn: parent
                                                name: "close"
                                                size: ThemeState.sc(12)
                                                color: delHover.hovered ? ThemeState.m3onErrorContainer : ThemeState.m3onSurface
                                            }

                                            Md3StateLayer {
                                                radius: width / 2
                                                stateColor: ThemeState.m3error
                                                onClicked: SystemServices.removeVirtualDesktop(deskDelegate.modelData.id)
                                            }
                                        }
                                    }

                                    // Desktop Label Pill ("桌面 1", "桌面 2", ...)
                                    Rectangle {
                                        Layout.alignment: Qt.AlignHCenter
                                        height: ThemeState.sc(21)
                                        implicitWidth: Math.min(deskDelegate.width, deskNameTxt.implicitWidth + ThemeState.sc(14))
                                        radius: height / 2
                                        color: deskDelegate.isCurrent ? ThemeState.m3primaryContainer : "transparent"

                                        Text {
                                            id: deskNameTxt
                                            anchors.centerIn: parent
                                            width: Math.min(implicitWidth, deskDelegate.width - ThemeState.sc(12))
                                            text: deskDelegate.modelData.name
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: deskDelegate.isCurrent ? Font.DemiBold : Font.Medium
                                            color: deskDelegate.isCurrent ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                            elide: Text.ElideRight
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                    }
                                }
                            }
                        }

                        // [ + ] Add New Virtual Desktop Card
                        Item {
                            Layout.alignment: Qt.AlignVCenter
                            implicitWidth: ThemeState.sc(74)
                            implicitHeight: ThemeState.sc(98)

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: ThemeState.sc(5)

                                Rectangle {
                                    id: addCard
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: ThemeState.sc(68)
                                    radius: ThemeState.sc(10)
                                    color: ThemeState.wellInCardBg

                                    Md3Icon {
                                        anchors.centerIn: parent
                                        name: "add"
                                        size: ThemeState.sc(24)
                                        color: addStateLayer.containsMouse ? ThemeState.m3onSecondaryContainer : ThemeState.m3primary
                                    }

                                    Md3StateLayer {
                                        id: addStateLayer
                                        radius: addCard.radius
                                        stateColor: ThemeState.m3primary
                                        onClicked: SystemServices.createVirtualDesktop()
                                    }
                                }

                                Item {
                                    Layout.alignment: Qt.AlignHCenter
                                    height: ThemeState.sc(21)
                                    implicitWidth: addLbl.implicitWidth

                                    Text {
                                        id: addLbl
                                        anchors.centerIn: parent
                                        text: "新建桌面"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurfaceVariant
                                    }
                                }
                            }
                        }
                    }
                    }
                }

                // 3. M3 Expressive Search Bar (concentric R1 = 18)
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: ThemeState.sc(42)
                    radius: ThemeState.sc(18)
                    color: ThemeState.tileBg
                    border.width: searchInput.activeFocus ? 2 : 0
                    border.color: ThemeState.m3primary

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: ThemeState.sc(14)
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
                                anchors.verticalCenter: parent.verticalCenter
                                visible: searchInput.text === ""
                                text: "搜索跨桌面窗口（←/→ 切换虚拟桌面）..."
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(12)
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
                                    vdRoot.searchQuery = text;
                                    vdRoot.selectedWinIndex = 0;
                                }

                                Keys.onEscapePressed: event => {
                                    if (searchInput.text !== "") {
                                        searchInput.text = "";
                                    } else {
                                        ThemeState.closePopups();
                                    }
                                    event.accepted = true;
                                }
                                Keys.onLeftPressed: event => {
                                    if (searchInput.text === "") {
                                        SystemServices.cycleVirtualDesktop(-1);
                                        event.accepted = true;
                                    }
                                }
                                Keys.onRightPressed: event => {
                                    if (searchInput.text === "") {
                                        SystemServices.cycleVirtualDesktop(1);
                                        event.accepted = true;
                                    }
                                }
                                Keys.onDownPressed: event => {
                                    const n = vdRoot.filteredWindows.length;
                                    if (n > 0)
                                        vdRoot.selectedWinIndex = (vdRoot.selectedWinIndex + 1) % n;
                                    event.accepted = true;
                                }
                                Keys.onUpPressed: event => {
                                    const n = vdRoot.filteredWindows.length;
                                    if (n > 0)
                                        vdRoot.selectedWinIndex = (vdRoot.selectedWinIndex - 1 + n) % n;
                                    event.accepted = true;
                                }
                                Keys.onReturnPressed: event => {
                                    const wins = vdRoot.filteredWindows;
                                    if (wins.length > 0) {
                                        const idx = Math.max(0, Math.min(wins.length - 1, vdRoot.selectedWinIndex));
                                        SystemServices.activateWindowByKey(wins[idx].key, wins[idx].desktopId);
                                    }
                                    event.accepted = true;
                                }
                                Keys.onEnterPressed: event => {
                                    const wins = vdRoot.filteredWindows;
                                    if (wins.length > 0) {
                                        const idx = Math.max(0, Math.min(wins.length - 1, vdRoot.selectedWinIndex));
                                        SystemServices.activateWindowByKey(wins[idx].key, wins[idx].desktopId);
                                    }
                                    event.accepted = true;
                                }
                            }
                        }

                        Item {
                            visible: searchInput.text !== ""
                            width: ThemeState.sc(22)
                            height: ThemeState.sc(22)

                            Md3Icon {
                                anchors.centerIn: parent
                                name: "close"
                                size: ThemeState.sc(14)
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

                // 4. M3 Grouped Window Jump Stack (Outer caps = 18 concentric, inner stack joints = 6)
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: ThemeState.sc(3)
                    visible: vdRoot.filteredWindows.length > 0 || vdRoot.searchQuery.trim() !== ""

                    Text {
                        visible: vdRoot.filteredWindows.length === 0 && vdRoot.searchQuery.trim() !== ""
                        Layout.fillWidth: true
                        Layout.topMargin: ThemeState.sc(4)
                        Layout.bottomMargin: ThemeState.sc(4)
                        horizontalAlignment: Text.AlignHCenter
                        text: "未找到匹配的打开窗口"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        color: ThemeState.m3onSurfaceVariant
                    }

                    Repeater {
                        id: winRepeater
                        model: vdRoot.filteredWindows.slice(0, 4)
                        delegate: Rectangle {
                            id: winRow
                            required property var modelData
                            required property int index
                            readonly property bool isSel: index === vdRoot.selectedWinIndex && vdRoot.searchQuery.trim() !== ""
                            readonly property bool isFirst: index === 0
                            readonly property bool isLast: index === winRepeater.count - 1
                            readonly property real outerR: ThemeState.sc(18)
                            readonly property real jointR: ThemeState.sc(6)

                            Layout.fillWidth: true
                            implicitHeight: ThemeState.sc(38)
                            topLeftRadius: isFirst ? outerR : jointR
                            topRightRadius: isFirst ? outerR : jointR
                            bottomLeftRadius: isLast ? outerR : jointR
                            bottomRightRadius: isLast ? outerR : jointR
                            color: isSel ? ThemeState.m3secondaryContainer : ThemeState.tileBg

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: ThemeState.sc(12)
                                anchors.rightMargin: ThemeState.sc(10)
                                spacing: ThemeState.sc(8)

                                Md3Icon {
                                    name: winRow.modelData.minimized ? "minimize" : "web_asset"
                                    size: ThemeState.sc(15)
                                    color: winRow.modelData.active ? ThemeState.m3primary : ThemeState.m3onSurfaceVariant
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: winRow.modelData.title
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: winRow.modelData.active ? Font.DemiBold : Font.Normal
                                    color: winRow.isSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    height: ThemeState.sc(20)
                                    implicitWidth: dBadgeTxt.implicitWidth + ThemeState.sc(12)
                                    radius: ThemeState.sc(7)
                                    color: winRow.modelData.active ? ThemeState.m3primaryContainer : ThemeState.wellInCardBg

                                    Text {
                                        id: dBadgeTxt
                                        anchors.centerIn: parent
                                        text: winRow.modelData.desktopLabel
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(10)
                                        font.weight: Font.DemiBold
                                        color: winRow.modelData.active ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                    }
                                }
                            }

                            Md3StateLayer {
                                topLeftRadius: winRow.topLeftRadius
                                topRightRadius: winRow.topRightRadius
                                bottomLeftRadius: winRow.bottomLeftRadius
                                bottomRightRadius: winRow.bottomRightRadius
                                stateColor: winRow.isSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3primary
                                onClicked: SystemServices.activateWindowByKey(winRow.modelData.key, winRow.modelData.desktopId)
                            }
                        }
                    }
                }
            }
        }
